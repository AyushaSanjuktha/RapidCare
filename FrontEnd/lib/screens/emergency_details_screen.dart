import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../utils/theme.dart';
import '../utils/constants.dart';
import '../services/api_service.dart';
import '../services/location_service.dart';
import '../models/injury_classification.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:speech_to_text/speech_recognition_result.dart' as stt_result;
import 'severity_screen.dart';

class EmergencyDetailsScreen extends StatefulWidget {
  const EmergencyDetailsScreen({super.key});

  @override
  State<EmergencyDetailsScreen> createState() => _EmergencyDetailsScreenState();
}

class _EmergencyDetailsScreenState extends State<EmergencyDetailsScreen> {
  String _selectedType = AppConstants.emergencyTypes.first;
  final _symptomsController = TextEditingController();
  XFile? _injuryPhoto;
  InjuryClassification? _injuryClassification;
  bool _classifying = false;
  bool _submitting = false;
  bool _speechSupported = false;
  final stt.SpeechToText _speechToText = stt.SpeechToText();
  String _lastSpeechResult = '';

  @override
  void initState() {
    super.initState();
    _initSpeech();
  }

  Future<void> _initSpeech() async {
    bool available = await _speechToText.initialize();
    if (!mounted) return;
    setState(() => _speechSupported = available);
  }

  /// Start listening for speech input
  Future<void> _startListening() async {
    setState(() {});
    await _speechToText.listen(
      onResult: _onSpeechResult,
      localeId: _getLocaleId(),
    );
  }

  /// Stop listening for speech input
  Future<void> _stopListening() async {
    await _speechToText.stop();
    setState(() {});
  }

  /// Handle speech recognition results
  void _onSpeechResult(stt_result.SpeechRecognitionResult result) {
    setState(() {
      _lastSpeechResult = result.recognizedWords;
      _symptomsController.text = _lastSpeechResult;
    });
    _stopListening();
  }

  /// Get locale ID based on selected language
  String _getLocaleId() {
    // Map language selection to locale IDs for speech-to-text
    switch (_selectedLanguage) {
      case 'Telugu':
        return 'te-IN';
      case 'Hindi':
        return 'hi-IN';
      default:
        return 'en-US';
    }
  }

  // TODO (user auth — not yet available): replace with the real logged-in
  // user's id once an auth/profile flow exists. Using a fixed test UUID
  // (matching the row seeded in schema_fresh_setup.sql) so the demo works
  // today without inventing an auth system that doesn't exist.
  static const String _demoUserId = "de8d56bd-ac94-44ef-84c6-8eee356bddaa";

  String _selectedLanguage = 'English';

  /// Select a different language for symptom input
  void _selectLanguage(String language) {
    setState(() => _selectedLanguage = language);
  }

  Future<void> _pickPhoto() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 70);
    if (picked == null) return;

    setState(() {
      _injuryPhoto = picked;
      _injuryClassification = null;
    });

    setState(() => _classifying = true);
    try {
      final result = await ApiService.classifyInjury(picked);
      if (mounted) setState(() => _injuryClassification = result);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Image classification failed: ${e.toString().replaceFirst('Exception: ', '')}'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _classifying = false);
    }
  }

  Future<void> _sendSOS() async {
    // Confirm before sending, per the brief — a real SOS shouldn't fire on a stray tap.
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Emergency SOS'),
        content: const Text('This will alert nearby responders immediately. Continue?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.emergencyRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Send SOS'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _submitting = true);
    try {
      final loc = await LocationService.getCurrentLocation();
      if (!loc.isRealGps) {
        throw Exception('Location unavailable. Enable location services and permission before sending an SOS.');
      }

      final emergencyCase = await ApiService.createSOS(
        userId: _demoUserId,
        latitude: loc.lat,
        longitude: loc.lng,
        emergencyType: _selectedType,
        symptoms: _symptomsController.text.trim(),
      );

      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => SeverityScreen(
            emergencyCase: emergencyCase,
            injuryClassification: _injuryClassification,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', '')), backgroundColor: AppColors.emergencyRed),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Emergency Details')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Emergency Type', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _selectedType,
              items: AppConstants.emergencyTypes
                  .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                  .toList(),
              onChanged: (v) => setState(() => _selectedType = v!),
            ),
            const SizedBox(height: 20),
            const Text('Symptoms (optional but helps prioritize)', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            // Language selection row
            Row(
              children: [_buildLanguageChip('English'), const SizedBox(width: 8), _buildLanguageChip('Telugu'), const SizedBox(width: 8), _buildLanguageChip('Hindi')],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _symptomsController,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'e.g. severe chest pain and difficulty breathing',
                suffixIcon: _speechSupported
                    ? InkWell(
                        onTap: _startListening,
                        child: const Icon(Icons.mic_none, color: AppColors.navy),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 20),
            const Text('Injury Photo (optional)', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            InkWell(
              onTap: _classifying ? null : _pickPhoto,
              child: Container(
                height: _injuryClassification == null ? 100 : null,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: _injuryPhoto == null
                    ? const Center(child: Icon(Icons.add_a_photo_outlined, color: AppColors.textMuted))
                    : _classifying
                        ? Row(
                            children: [
                              const SizedBox(
                                width: 20, height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.navy),
                              ),
                              const SizedBox(width: 12),
                              const Text('Analysing injury…', style: TextStyle(color: AppColors.textMuted)),
                            ],
                          )
                        : _injuryClassification == null
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(Icons.error_outline, color: Colors.orange, size: 18),
                                      const SizedBox(width: 8),
                                      const Expanded(
                                        child: Text(
                                          'Could not classify this photo',
                                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                        ),
                                      ),
                                      ],
                                      ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Check the backend is running, then try again.',
                                    style: TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                                  ),
                                  const SizedBox(height: 10),
                                  TextButton.icon(
                                    onPressed: _pickPhoto,
                                    icon: const Icon(Icons.refresh, size: 16),
                                    label: const Text('Retry'),
                                    style: TextButton.styleFrom(
                                      padding: EdgeInsets.zero,
                                      minimumSize: Size.zero,
                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    ),
                                  ),
                                ],
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(Icons.check_circle, color: AppColors.sevLow, size: 18),
                                      const SizedBox(width: 8),
                                      Text(
                                        'Detected: ${_injuryClassification!.injuryType}',
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Confidence: ${(_injuryClassification!.confidence * 100).toStringAsFixed(1)}%',
                                    style: TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                                  ),
                                  const SizedBox(height: 10),
                                  TextButton.icon(
                                    onPressed: _pickPhoto,
                                    icon: const Icon(Icons.refresh, size: 16),
                                    label: const Text('Retake'),
                                    style: TextButton.styleFrom(
                                      padding: EdgeInsets.zero,
                                      minimumSize: Size.zero,
                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    ),
                                  ),
                                ],
                              ),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.navy.withOpacity(0.06),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(Icons.gps_fixed, size: 18, color: AppColors.navy),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Your current GPS location will be captured automatically when you send this SOS.',
                      style: TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.emergencyRed),
                onPressed: _submitting ? null : _sendSOS,
                child: _submitting
                    ? const SizedBox(
                        height: 20, width: 20,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                      )
                    : const Text('Send SOS'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLanguageChip(String label) {
    final isSelected = _selectedLanguage == label;
    return ChoiceChip(
      label: Text(label, style: TextStyle(color: isSelected ? Colors.white : AppColors.textMuted)),
      selected: isSelected,
      selectedColor: AppColors.navy,
      onSelected: (_) => _selectLanguage(label),
    );
  }
}
