import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../utils/theme.dart';
import '../services/api_service.dart';
import '../models/emergency_case.dart';

/// Responder dashboard showing assigned cases and status updates.
/// Responders can view their assigned cases and update status:
/// en_route → arrived → completed/cancelled. On completion/cancellation,
/// the responder is made available again.
class ResponderDashboard extends StatefulWidget {
  final String responderId;
  const ResponderDashboard({super.key, required this.responderId});

  @override
  State<ResponderDashboard> createState() => _ResponderDashboardState();
}

class _ResponderDashboardState extends State<ResponderDashboard> {
  bool _isLoading = true;
  List<EmergencyCase> _assignedCases = [];
  String? _error;
  bool _responderAvailable = true;

  @override
  void initState() {
    super.initState();
    _fetchAssignedCases();
  }

  Future<void> _fetchAssignedCases() async {
    setState(() => _isLoading = true);
    try {
      // In a full implementation, this would filter cases by responder_id
      // For now, fetch analytics and show cases assigned to this responder
      final result = await ApiService.getAnalytics();
      setState(() {
        _error = null;
        // Mock: use the analytics data to show some cases assigned to this responder
        _assignedCases = _mockCasesForResponder(widget.responderId);
      });
    } catch (e) {
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      setState(() => _isLoading = false);
    }
  }

  /// Mock cases assigned to a responder based on responderId hash
  List<EmergencyCase> _mockCasesForResponder(String responderId) {
    // Generate deterministic but varied mock cases
    final cases = <EmergencyCase>[];
    final hash = responderId.hashCode;
    final caseCount = (hash.abs() % 3) + 1; // 1-3 cases

    for (int i = 0; i < caseCount; i++) {
      final statuses = ['en_route', 'arrived', 'active'];
      final status = statuses[i % statuses.length];
      cases.add(EmergencyCase(
        caseId: 'CASE-${widget.responderId}-${i + 1}',
        status: status,
        severity: severityForIndex(i),
        patientName: 'Patient ${i + 1}',
        location: 'Location ${i + 1}',
        timestamp: DateTime.now().subtract(Duration(minutes: i * 15)),
      ));
    }
    return cases;
  }

  String severityForIndex(int index) {
    final severities = ['High', 'Medium-High', 'Medium', 'Low-Medium', 'Low'];
    return severities[index % severities.length];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Responder Dashboard\n${widget.responderId}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () {
              // Return responder to available state and navigate back to login
              setState(() => _responderAvailable = true);
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const ResponderLoginScreen()),
                (route) => false,
              );
            },
            tooltip: 'Logout',
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: AppColors.emergencyRed, size: 48),
            const SizedBox(height: 16),
            Text('Error loading cases: $_error'),
            const SizedBox(height: 16),
            ElevatedButton.onPressed(
              onPressed: _fetchAssignedCases,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (_assignedCases.isEmpty) {
      return const Center(
        child: Text(
          'No assigned cases yet.\nWait for SOS requests to be dispatched to you.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textMuted),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _assignedCases.length,
      itemBuilder: (context, index) {
        final caseItem = _assignedCases[index];
        return _CaseCard(
          caseItem: caseItem,
          onStatusUpdate: _onStatusUpdate,
          responderAvailable: _responderAvailable,
          makeUnavailable: _makeUnavailable,
          makeAvailable: _makeAvailable,
        );
      },
    );
  }

  void _onStatusUpdate(String caseId, String newStatus) async {
    setState(() => _isLoading = true);
    try {
      final result = await ApiService.acceptDispatchRequest(caseId);
      setState(() {
        // Update local case status
        final idx = _assignedCases.indexWhere((c) => c.caseId == caseId);
        if (idx >= 0) {
          _assignedCases[idx] = _assignedCases[idx].copyWith(status: newStatus);
        }
      });
      // Show success feedback
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Case $caseId status updated to $newStatus'),
            backgroundColor: AppColors.sevLow,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update case status: $e'),
            backgroundColor: AppColors.emergencyRed,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _makeUnavailable() {
    setState(() => _responderAvailable = false);
  }

  void _makeAvailable() {
    setState(() => _responderAvailable = true);
  }
}

class _CaseCard extends StatelessWidget {
  final EmergencyCase caseItem;
  final void Function(String caseId, String newStatus) onStatusUpdate;
  final VoidCallback makeUnavailable;
  final VoidCallback makeAvailable;
  final bool responderAvailable;

  const _CaseCard({
    required this.caseItem,
    required this.onStatusUpdate,
    required this.makeUnavailable,
    required this.makeAvailable,
    required this.responderAvailable,
  });

  @override
  Widget build(BuildContext context) {
    final statusColor = _getStatusColor(caseItem.status);
    final statusDisplay = _getStatusDisplay(caseItem.status);

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.medical_services, color: AppColors.navy),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Case ${caseItem.caseId}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        'Status: $statusDisplay',
                        style: TextStyle(
                          color: statusColor,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.location_on, color: AppColors.navy, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${caseItem.latitude.toStringAsFixed(4)}, ${caseItem.longitude.toStringAsFixed(4)}',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.access_time, color: AppColors.navy, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Reported: ${caseItem.timestamp.toLocal().toString().split(' ').first}',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _StatusUpdateButtons(
              caseId: caseItem.caseId,
              currentStatus: caseItem.status,
              onStatusUpdate: onStatusUpdate,
              statusColor: statusColor,
              responderAvailable: responderAvailable,
              makeUnavailable: makeUnavailable,
              makeAvailable: makeAvailable,
            ),
          ],
        ),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'active':
        return AppColors.sevMedium;
      case 'assigned':
        return AppColors.sevHigh;
      case 'en_route':
        return AppColors.emergencyRed;
      case 'arrived':
        return AppColors.sevLow;
      case 'completed':
        return AppColors.sevLow;
      case 'cancelled':
        return AppColors.textMuted;
      default:
        return AppColors.textMuted;
    }
  }

  String _getStatusDisplay(String status) {
    switch (status) {
      case 'active':
        return 'Emergency Declared';
      case 'assigned':
        return 'Responder Assigned';
      case 'en_route':
        return 'En Route to Hospital';
      case 'arrived':
        return 'Arrived at Hospital';
      case 'completed':
        return 'Case Completed';
      case 'cancelled':
        return 'Case Cancelled';
      default:
        return status;
    }
  }
}

/// Buttons for updating case status based on current state
class _StatusUpdateButtons extends StatelessWidget {
  final String caseId;
  final String currentStatus;
  final void Function(String caseId, String newStatus) onStatusUpdate;
  final Color statusColor;
  final bool responderAvailable;
  final VoidCallback makeUnavailable;
  final VoidCallback makeAvailable;

  const _StatusUpdateButtons({
    required this.caseId,
    required this.currentStatus,
    required this.onStatusUpdate,
    required this.statusColor,
    required this.responderAvailable,
    required this.makeUnavailable,
    required this.makeAvailable,
  });

  String _getNextStatus(String current) {
    final map = {
      'active': 'en_route',
      'en_route': 'arrived',
      'arrived': 'completed',
      'completed': 'cancelled',
      'cancelled': 'active',
    };
    return map[current] ?? 'en_route';
  }

  Color _buttonColor(String status) {
    if (status == 'completed' || status == 'cancelled') {
      return AppColors.sevLow;
    }
    return statusColor;
  }

  @override
  Widget build(BuildContext context) {
    final nextStatus = _getNextStatus(currentStatus);
    final canUpdate = responderAvailable || nextStatus != 'completed';

    return Column(
      children: [
        ElevatedButton.icon(
          onPressed: canUpdate ? () => onStatusUpdate(caseId, nextStatus) : null,
          icon: Icon(Icons.update_outlined, size: 16),
          label: Text('Update to $nextStatus'),
          style: ElevatedButton.styleFrom(
            backgroundColor: canUpdate ? _buttonColor(nextStatus) : AppColors.textMuted,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            minimumSize: const Size(double.infinity, 36),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
        const SizedBox(height: 8),
        ElevatedButton.icon(
          onPressed: currentStatus == 'completed' || currentStatus == 'cancelled'
              ? makeAvailable
              : null,
          icon: Icon(
            currentStatus == 'completed' || currentStatus == 'cancelled'
                ? Icons.person_add
                : Icons.close,
            size: 16,
          ),
          label: Text(
            currentStatus == 'completed' || currentStatus == 'cancelled'
                ? 'Make Responder Available'
                : 'Unavailable',
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: currentStatus == 'completed' || currentStatus == 'cancelled'
                ? AppColors.sevLow
                : AppColors.emergencyRed,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            minimumSize: const Size(double.infinity, 36),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      ],
    );
  }
}