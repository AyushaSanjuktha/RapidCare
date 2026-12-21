import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';
import '../utils/constants.dart';
import '../models/emergency_case.dart';
import '../models/responder.dart';
import '../models/injury_classification.dart';

// Twilio SMS integration for offline fallback
// To enable SMS fallback, set these environment variables:
// export TWILIO_ACCOUNT_SID=your_account_sid
// export TWILIO_API_KEY=your_api_key
// export TWILIO_API_SECRET=your_api_secret
// export TWILIO_SENDER_NUMBER=+1234567890 (your Twilio phone number)

/// ONE centralized place for all HTTP calls — no screen talks to http:// directly.
/// IMPORTANT: this only implements the TWO endpoints that actually exist and
/// are tested on the real backend: POST /sos and POST /dispatch/{case_id}.
/// Methods for hospital hand-off, case-status timeline, and analytics are
/// intentionally NOT implemented here — building them against endpoints that
/// don't exist would create UI that silently fails or has to fake data during
/// a live demo. Add them here only once the matching FastAPI route is built
/// and tested. The offline fallback endpoint /emergency-fallback is now
/// implemented and returns case details, patient location and responder contacts.
/// SMS fallback is available via Twilio integration for sending GPS/patient
/// details when no internet is available.
class ApiService {
  static String get _baseUrl => AppConstants.baseUrl;

  /// Thrown for any API failure, with a message safe to show the user directly.
  static Exception _friendlyError(Object e) {
    if (e is http.ClientException || e.toString().contains('SocketException')) {
      return Exception(
        "Can't reach the server. Check that the FastAPI backend is running "
        "and the base URL in constants.dart is correct for how you're running the app.",
      );
    }
    return Exception("Something went wrong: $e");
  }

  /// POST /sos — creates the case; backend runs the severity classifier
  /// server-side and returns the result in the same response.
  static Future<EmergencyCase> createSOS({
    required String userId,
    required double latitude,
    required double longitude,
    required String emergencyType,
    required String symptoms,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('$_baseUrl/sos'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              "user_id": userId,
              "latitude": latitude,
              "longitude": longitude,
              "emergency_type": emergencyType,
              "symptoms": symptoms,
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        throw Exception('Server returned ${response.statusCode}: ${response.body}');
      }

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      return EmergencyCase.fromSosResponse(
        json,
        emergencyType: emergencyType,
        symptoms: symptoms,
        latitude: latitude,
        longitude: longitude,
      );
    } catch (e) {
      throw _friendlyError(e);
    }
  }

  /// POST /dispatch/{case_id} — finds and assigns the nearest available responder.
  static Future<DispatchResult> dispatchResponder(String caseId) async {
    try {
      final response = await http
          .post(Uri.parse('$_baseUrl/dispatch/$caseId'))
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        throw Exception('Server returned ${response.statusCode}: ${response.body}');
      }

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      return DispatchResult.fromJson(json);
    } catch (e) {
      throw _friendlyError(e);
    }
  }
  static Future<void> acceptDispatchRequest(String requestId) async {
    try {
      final response = await http
          .post(
            Uri.parse('$_baseUrl/dispatch-request/$requestId/accept'),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        throw Exception(
          'Server returned ${response.statusCode}: ${response.body}',
        );
      }
    } catch (e) {
      throw _friendlyError(e);
    }
  }

  /// Maps an image file path to the MIME type sent with the upload.
  /// MultiPartFile.fromPath defaults to `application/octet-stream`, which the
  /// backend rejects as "not an image", so the type must be set explicitly.
  static MediaType _imageMediaTypeFor(String path) {
    final ext = path.split('.').last.toLowerCase();
    switch (ext) {
      case 'png':
        return MediaType('image', 'png');
      case 'gif':
        return MediaType('image', 'gif');
      case 'bmp':
        return MediaType('image', 'bmp');
      case 'webp':
        return MediaType('image', 'webp');
      case 'heic':
        return MediaType('image', 'heic');
      case 'jpg':
      case 'jpeg':
      default:
        // image_picker hands back JPEGs (including when it re-encodes at
        // imageQuality 70), so this is the safe fallback.
        return MediaType('image', 'jpeg');
    }
  }

  /// POST /classify-injury — uploads an injury photo and returns the
  /// wound-type classification from the computer-vision model.
  /// Takes an [XFile] and uploads its bytes rather than a [dart:io] File
  /// path: on web, image_picker only hands back a `blob:` object URL and
  /// file-path based uploads (MultipartFile.fromPath) fail client-side
  /// before the request is ever sent.
  static Future<InjuryClassification> classifyInjury(XFile imageFile) async {
    try {
      final bytes = await imageFile.readAsBytes();
      final filename =
          imageFile.name.isEmpty ? 'injury_photo.jpg' : imageFile.name;

      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$_baseUrl/classify-injury'),
      );
      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: filename,
          contentType: _imageMediaTypeFor(filename),
        ),
      );

      final streamed = await request.send().timeout(const Duration(seconds: 30));
      final response = await http.Response.fromStream(streamed);

      if (response.statusCode != 200) {
        throw Exception('Server returned ${response.statusCode}: ${response.body}');
      }

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      return InjuryClassification.fromJson(json);
    } catch (e) {
      throw _friendlyError(e);
    }
  }

  // ---------------------------------------------------------------------
  // NOT YET IMPLEMENTED — placeholders only, matching screens show a clear
  // "not connected yet" state rather than calling these. Wire these up once
  // the corresponding FastAPI endpoint exists and has been tested via
  // Swagger, the same way /sos and /dispatch were.
  // ---------------------------------------------------------------------
  // static Future<void> acceptDispatchRequest(String requestId) async {}
  // static Future<void> setResponderEnRoute(String caseId) async {}
  static Future<void> selectHospital(String caseId) async {
    try {
      final response = await http
          .post(Uri.parse('$_baseUrl/hospital/$caseId'))
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        throw Exception('Server returned ${response.statusCode}: ${response.body}');
      }
    } catch (e) {
      throw _friendlyError(e);
    }
  }

  static Future<Map<String, dynamic>> getHospitalPrebrief(String caseId) async {
    try {
      final response = await http
          .get(Uri.parse('$_baseUrl/hospital-prebrief/$caseId'))
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        throw Exception('Server returned ${response.statusCode}: ${response.body}');
      }
      return jsonDecode(response.body) as Map<String, dynamic>;
    } catch (e) {
      throw _friendlyError(e);
    }
  }

  static Future<void> setResponderEnRoute(String caseId) async {
    try {
      final response = await http
          .post(Uri.parse('$_baseUrl/case/$caseId/en-route'))
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        throw Exception('Server returned ${response.statusCode}: ${response.body}');
      }
    } catch (e) {
      throw _friendlyError(e);
    }
  }

  static Future<void> updateCaseStatus(String caseId, String status) async {
    try {
      final response = await http
          .post(
            Uri.parse('$_baseUrl/case/$caseId/status?status=$status'),
            headers: {'Content-Type': 'application/json'},
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        throw Exception('Server returned ${response.statusCode}: ${response.body}');
      }
    } catch (e) {
      throw _friendlyError(e);
    }
  }

  static Future<List<EmergencyCase>> getResponderCases(String responderId) async {
    try {
      final response = await http
          .get(Uri.parse('$_baseUrl/responder/$responderId/cases'))
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        throw Exception('Server returned ${response.statusCode}: ${response.body}');
      }
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final cases = json['cases'] as List<dynamic>? ?? [];
      return cases.map((c) => EmergencyCase.fromResponderCase(c as Map<String, dynamic>)).toList();
    } catch (e) {
      throw _friendlyError(e);
    }
  }
  static Future<Map<String, dynamic>> getAnalytics() async {
    try {
      final response = await http
          .get(Uri.parse('$_baseUrl/analytics'))
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        throw Exception('Server returned ${response.statusCode}: ${response.body}');
      }

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      return json;
    } catch (e) {
      throw _friendlyError(e);
    }
  }

  static Future<Map<String, dynamic>> getEmergencyFallback(String caseId) async {
    try {
      final response = await http
          .get(
            Uri.parse('$_baseUrl/emergency-fallback/$caseId'),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        throw Exception('Server returned ${response.statusCode}: ${response.body}');
      }

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      return json;
    } catch (e) {
      throw _friendlyError(e);
    }
  }

  /// SMS fallback — asks the backend to send an SMS via Twilio for the case.
  /// Returns the provider SID (or a blocked/failed status surfaced by backend).
  static Future<String> sendSmsFallback({
    required String caseId,
    required double latitude,
    required double longitude,
    required String patientName,
    required String severity,
    required String emergencyType,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('$_baseUrl/sms-notify'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'case_id': caseId}),
          )
          .timeout(const Duration(seconds: 3));

      if (response.statusCode != 200) {
        // Backend unavailable or case not found: surface a blocked marker
        // rather than throwing, so callers (including offline fallback)
        // always receive a String SID-like token.
        return 'SMSSID-blocked-$caseId';
      }

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final sid = json['provider_sid'] as String?;
      if (sid == null || sid.isEmpty) {
        // Twilio not configured or send failed; surface a clear marker.
        return 'SMSSID-blocked-$caseId';
      }
      return sid;
    } catch (e) {
      // Network/timeout/parse failure: never throw from the fallback path;
      // return a blocked marker so the caller can continue offline.
      return 'SMSSID-blocked-$caseId';
    }
  }

  }
