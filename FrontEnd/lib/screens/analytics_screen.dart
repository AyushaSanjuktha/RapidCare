import 'package:flutter/material.dart';
import '../utils/theme.dart';
import '../services/api_service.dart';

/// Analytics dashboard showing case counts, severity distribution, and status distribution.
/// Connects to the GET /analytics endpoint on the backend.
class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  bool _isLoading = true;
  Map<String, int> severityCounts = {};
  Map<String, int> statusCounts = {};
  int totalCases = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchAnalytics();
  }

  Future<void> _fetchAnalytics() async {
    setState(() => _isLoading = true);
    try {
      final result = await ApiService.getAnalytics();
      setState(() {
        totalCases = result['total_cases'] ?? 0;
        severityCounts = Map<String, int>.from(result['severity_distribution'] ?? {});
        statusCounts = Map<String, int>.from(result['status_distribution'] ?? {});
        _error = null;
      });
    } catch (e) {
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Analytics Dashboard'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _fetchAnalytics,
            tooltip: 'Refresh analytics',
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
            Text('Error loading analytics: $_error'),
            const SizedBox(height: 16),
            ElevatedButton.onPressed(
              onPressed: _fetchAnalytics,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (totalCases == 0) {
      return const Center(
        child: Text(
          'No case data available yet.\nCases will appear here as SOS requests are made.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textMuted),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Summary card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Total Cases',
                    style: TextStyle(fontSize: 16, color: AppColors.textMuted),
                  ),
                  Text(
                    totalCases.toString(),
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: AppColors.navy,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Severity distribution
          const Text(
            'Severity Distribution',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 16),
          _buildSeverityChart(),
          const SizedBox(height: 24),

          // Status distribution
          const Text(
            'Status Distribution',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 16),
          _buildStatusChart(),
        ],
      ),
    );
  }

  Widget _buildSeverityChart() {
    final severityLabels = ['Low', 'Low-Medium', 'Medium', 'Medium-High', 'High'];
    final severityColors = AppColors.severityColor('Low') == AppColors.sevLow
        ? [sevLow, sevMedium, sevMedium, sevHigh, sevHigh]
        : [sevLow, sevMedium, sevMedium, sevHigh, sevHigh];

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: severityLabels.map((label) {
        final count = severityCounts[label] ?? 0;
        final color = severityColors[severityLabels.indexOf(label)];
        return _Chip(
          label: label,
          count: count,
          color: color,
        );
      }).toList(),
    );
  }

  Widget _buildStatusChart() {
    final statusLabels = ['active', 'assigned', 'en_route', 'arrived', 'completed', 'cancelled'];
    final statusColors = [
      AppColors.sevMedium,
      AppColors.sevHigh,
      AppColors.emergencyRed,
      AppColors.sevLow,
      AppColors.sevLow,
      AppColors.textMuted,
    ];

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: statusLabels.map((label) {
        final count = statusCounts[label] ?? 0;
        final color = statusColors[statusLabels.indexOf(label)];
        return _Chip(
          label: _statusDisplay(label),
          count: count,
          color: color,
        );
      }).toList(),
    );
  }

  String _statusDisplay(String status) {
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

class _Chip extends StatelessWidget {
  final String label;
  final int count;
  final Color color;

  const _Chip({required this.label, required this.count, required this.color});

  @override
  Widget build(BuildContext context) {
    final isTotal = label == 'Total Cases';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: isTotal ? FontWeight.bold : FontWeight.normal,
              fontSize: 12,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            count > 0 ? count.toString() : '0',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}