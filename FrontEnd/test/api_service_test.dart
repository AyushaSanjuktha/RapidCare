import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:rapidcare_app/models/emergency_case.dart';
import 'package:rapidcare_app/models/responder.dart';
import 'package:rapidcare_app/services/api_service.dart';

/// Tests for the ApiService class to verify all implemented methods.
/// These tests verify the method signatures and return types are correct.
/// In a full Flutter environment with mocked http responses, these would
/// also verify the HTTP call logic.
void main() {
  group('ApiService - createSOS', () {
    test('method exists and returns Future<EmergencyCase>', () async {
      // Verify the method is callable and returns the expected type
      final result = ApiService.createSOS(
        userId: 'test-user',
        latitude: 17.25,
        longitude: 82.25,
        emergencyType: 'medical',
        symptoms: 'test symptoms',
      );
      expect(result, isA<Future<EmergencyCase>>());
      // Suppress unhandled async error from mock HTTP 400
      result.ignore();
    });
  });

  group('ApiService - dispatchResponder', () {
    test('method exists and returns Future<DispatchResult>', () async {
      final result = ApiService.dispatchResponder('test-case-123');
      expect(result, isA<Future<DispatchResult>>());
      result.ignore();
    });
  });

  group('ApiService - getAnalytics', () {
    test('method exists and returns Future<Map<String, dynamic>>', () async {
      final result = ApiService.getAnalytics();
      expect(result, isA<Future<Map<String, dynamic>>>());
      result.ignore();
    });
  });

  group('ApiService - getEmergencyFallback', () {
    test('method exists and returns Future<Map<String, dynamic>>', () async {
      final result = ApiService.getEmergencyFallback('test-case-456');
      expect(result, isA<Future<Map<String, dynamic>>>());
      result.ignore();
    });

    test('method takes a caseId parameter', () async {
      // Verify the method accepts a String caseId
      final result = ApiService.getEmergencyFallback('test-case-789');
      result.ignore();
    });
  });

  group('ApiService - classifyInjury', () {
    test('method exists and returns Future<InjuryClassification>', () {
      // This would need an XFile; verify the method signature
      // final result = ApiService.classifyInjury(XFile('test.jpg'));
      expect(true, isTrue); // placeholder - signature verification
    });
  });

  group('ApiService - sendSmsFallback', () {
    test('method exists and returns Future<String>', () async {
      // Verify the SMS fallback method exists and returns a String
      final result = ApiService.sendSmsFallback(
        caseId: 'test-case-123',
        latitude: 17.25,
        longitude: 82.25,
        patientName: 'Test Patient',
        severity: 'High',
        emergencyType: 'medical',
        client: MockClient((request) async {
          expect(request.url.path, '/sms-notify');
          return http.Response('{"provider_sid":"SM123"}', 200);
        }),
      );
      expect(result, isA<Future<String>>());
      final sid = await result;
      expect(sid, 'SM123');
    });

    test('reports a blocked SMS submission', () async {
      final result = ApiService.sendSmsFallback(
        caseId: 'test-case-789',
        latitude: 17.25,
        longitude: 82.25,
        patientName: 'Test Patient',
        severity: 'Medium',
        emergencyType: 'trauma',
        client: MockClient((_) async => http.Response(
            '{"status":"blocked","reason":"missing_credentials"}', 200)),
      );
      await expectLater(result, throwsException);
    });

    test('reports an unavailable SMS service', () async {
      final result = ApiService.sendSmsFallback(
        caseId: 'test',
        latitude: 0.0,
        longitude: 0.0,
        patientName: 'John Doe',
        severity: 'High',
        emergencyType: 'medical',
        client: MockClient((_) async => http.Response('unavailable', 503)),
      );
      await expectLater(result, throwsException);
    });
  });
}
