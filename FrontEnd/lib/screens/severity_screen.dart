import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../utils/theme.dart';
import '../models/emergency_case.dart';
import '../models/injury_classification.dart';
import '../models/responder.dart';
import '../services/api_service.dart';
import '../widgets/severity_card.dart';
import '../widgets/responder_card.dart';
import '../widgets/loading_indicator.dart';

/// Shows the AI severity result immediately (from /sos), then automatically
/// triggers /dispatch/{case_id} to find a responder — this merges what the
/// original brief called "Severity Screen" + "Responder Search Screen" into
/// one real flow, since that's what your actual two-endpoint backend does
/// in sequence. Splitting it into two separate screens would just add a
/// manual "next" tap with nothing real happening in between.
class SeverityScreen extends StatefulWidget {
  final EmergencyCase emergencyCase;
  final InjuryClassification? injuryClassification;
  const SeverityScreen({super.key, required this.emergencyCase, this.injuryClassification});

  @override
  State<SeverityScreen> createState() => _SeverityScreenState();
}

class _SeverityScreenState extends State<SeverityScreen> {
  bool _dispatching = true;
  DispatchResult? _dispatchResult;
  String? _dispatchError;

  @override
  void initState() {
    super.initState();
    _runDispatch();
  }

  Future<void> _runDispatch() async {
    try {
      final result =
          await ApiService.dispatchResponder(widget.emergencyCase.caseId);
      if (!mounted) return;
      setState(() {
        _dispatchResult = result;
        _dispatching = false;
      });
      // Trigger hospital selection in the background so the hospital dashboard
      // receives real hospital data.
      ApiService.selectHospital(widget.emergencyCase.caseId).catchError((_) {});
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _dispatchError = e.toString().replaceFirst('Exception: ', '');
        _dispatching = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.emergencyCase;
    final injury = widget.injuryClassification;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Emergency Status'),
        automaticallyImplyLeading:
            false, // no back-nav mid-emergency, per brief's "active state" guidance
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SeverityCard(
              severity: c.severity,
              confidence: c.severityConfidence,
              classifierNote: c.classifierNote,
              injuryClassification: injury,
            ),
            const SizedBox(height: 24),
            if (injury != null) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Injury Classification',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.psychology_alt_outlined, size: 20, color: AppColors.navy),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Injury: ${injury.injuryType}',
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Confidence: ${(injury.confidence * 100).toStringAsFixed(1)}%',
                        style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: injury.allProbabilities.entries.map((entry) =>
                          Chip(
                            label: Text(entry.key),
                            backgroundColor: AppColors.navy.withOpacity(0.1),
                          ),
                        ).toList(growable: false),
                      ),
                    ],
                  ),
                ),
              ),
            ] else ...[
              const SizedBox(height: 8),
              Text(
                'No injury photo classified yet. Tap "Injury Photo" on the emergency screen to classify.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12,
                    fontStyle: FontStyle.italic),
              ),
            ],
            const SizedBox(height: 20),
            const Text('Responder Dispatch',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            const SizedBox(height: 12),
            if (_dispatching)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: LoadingIndicator(
                        message: 'Finding nearest available responder...'),
                  ),
                ),
              )
            else if (_dispatchError != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline,
                          color: AppColors.emergencyRed),
                      const SizedBox(width: 10),
                      Expanded(
                          child: Text(_dispatchError!,
                              style: const TextStyle(
                                  color: AppColors.emergencyRed))),
                    ],
                  ),
                ),
              )
            else if (_dispatchResult != null && _dispatchResult!.wasAssigned)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ResponderCard(
                    responderName:
                        _dispatchResult!.responderName ?? 'Available Responder',
                    distanceKm: _dispatchResult!.distanceKm ?? 0,
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Dispatch Status',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Status: ${_dispatchResult!.status ?? 'Pending'}',
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'ETA: ${_dispatchResult!.etaMinutes?.toStringAsFixed(1) ?? '--'} minutes',
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Responder ID: ${_dispatchResult!.responderId ?? '--'}',
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              )
            else
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(_dispatchResult?.message ??
                      'No responder could be assigned right now.'),
                ),
              ),
            const SizedBox(height: 16),
            
            if (_dispatchResult != null && _dispatchResult!.wasAssigned)
              OutlinedButton.icon(
                onPressed: () async {
                  final phone = _dispatchResult?.responderPhone?.trim();
                  if (phone == null || phone.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Responder phone number is unavailable.')),
                    );
                    return;
                  }
                  var launched = false;
                  try {
                    launched = await launchUrl(Uri(scheme: 'tel', path: phone));
                  } catch (_) {
                    // Show the same actionable message for unsupported platforms.
                  }
                  if (!context.mounted || launched) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Could not open the phone app.')),
                  );
                },
                icon: const Icon(Icons.call_outlined),
                label: const Text('Call Responder'),
              ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  try {
                    final sid = await ApiService.sendSmsFallback(
                      caseId: c.caseId,
                      latitude: c.latitude,
                      longitude: c.longitude,
                      patientName: 'Patient',
                      severity: c.severity,
                      emergencyType: c.emergencyType,
                    );
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('SMS submitted (SID: $sid); delivery is not confirmed.'),
                        backgroundColor: AppColors.sevLow,
                      ),
                    );
                  } catch (e) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('SMS fallback failed: $e'),
                        backgroundColor: AppColors.emergencyRed,
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.sms_outlined),
                label: const Text('Send SMS notification'),
              ),
            ),
            const SizedBox(height: 24),
            Center(
              child: TextButton(
                onPressed: () =>
                    Navigator.popUntil(context, (route) => route.isFirst),
                child: const Text('Back to Home'),
              ),
            ),
          ],
        ),
      ),
    );
  }

}
