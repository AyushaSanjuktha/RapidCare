import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../utils/theme.dart';
import '../utils/constants.dart';
import '../services/api_service.dart';

class HospitalDashboard extends StatefulWidget {
  final String caseId;
  const HospitalDashboard({super.key, required this.caseId});

  @override
  State<HospitalDashboard> createState() => _HospitalDashboardState();
}

class _HospitalDashboardState extends State<HospitalDashboard> {
  static const _statuses = ['active', 'assigned', 'en_route', 'arrived', 'completed', 'cancelled'];

  String _currentStatus = 'active';
  String _currentHospital = '';
  double _distanceKm = 0;
  String? _etaMinutes;
  bool _isLoading = true;
  Timer? _refreshTimer;
  WebSocket? _socket;

  @override
  void initState() {
    super.initState();
    _initializeDashboard();
    // Poll every 5 seconds for real-time status updates
    _refreshTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      _fetchHospitalStatus();
    });
    // Attempt WebSocket connection for real-time updates
    _connectWebSocket();
  }

  Future<void> _initializeDashboard() async {
    try {
      await _fetchHospitalStatus();
      setState(() => _isLoading = false);
    } catch (e) {
      print('Dashboard init error: $e');
    }
  }

  Future<void> _connectWebSocket() async {
    try {
      final wsUrl = AppConstants.baseUrl.replaceFirst('http', 'ws') + '/ws/hospital/${widget.caseId}';
      _socket = await WebSocket.connect(wsUrl);
      _socket!.listen(
        (data) {
          try {
            final json = jsonDecode(data as String) as Map<String, dynamic>;
            if (json['type'] == 'hospital_assigned') {
              setState(() {
                _currentHospital = json['hospital_name'] ?? _currentHospital;
                _distanceKm = (json['distance_km'] ?? _distanceKm).toDouble();
                _etaMinutes = json['eta_minutes']?.toString() ?? _etaMinutes;
                _currentStatus = 'assigned';
              });
            } else if (json['type'] == 'status_update') {
              setState(() {
                _currentStatus = json['status'] ?? _currentStatus;
              });
            }
          } catch (e) {
            print('WebSocket parse error: $e');
          }
        },
        onError: (e) => print('WebSocket error: $e'),
        onDone: () => print('WebSocket closed'),
      );
    } catch (e) {
      print('WebSocket connect error: $e');
    }
  }

  Future<void> _fetchHospitalStatus() async {
    try {
      final response = await http.get(
        Uri.parse('${AppConstants.baseUrl}/hospital-prebrief/${widget.caseId}'),
        headers: {'Content-Type': 'application/json'},
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>?;
        final caseData = data?['case'] as Map<String, dynamic>?;
        final hospital = data?['hospital'] as Map<String, dynamic>?;
        final transport = data?['transport'] as Map<String, dynamic>?;
        if (caseData != null) {
          setState(() {
            _currentStatus = caseData['status'] ?? 'active';
          });
        }
        if (hospital != null) {
          setState(() {
            _currentHospital = hospital['name'] ?? 'Hospital';
            _distanceKm = (hospital['distance_km'] ?? 0).toDouble();
          });
        }
        if (transport != null) {
          setState(() {
            _etaMinutes = transport['eta_minutes']?.toString();
          });
        }
      }
    } catch (e) {
      print('Error: $e');
    }
  }

  Color _statusColor(String s) {
    if (s == 'active') return AppColors.sevMedium;
    if (s == 'assigned') return AppColors.sevHigh;
    if (s == 'en_route') return AppColors.emergencyRed;
    if (s == 'arrived') return AppColors.sevLow;
    if (s == 'completed') return AppColors.sevLow;
    return AppColors.textMuted;
  }

  String _getStatusLabel(String s) {
    if (s == 'active') return 'Emergency Declared';
    if (s == 'assigned') return 'Responder Assigned';
    if (s == 'en_route') return 'En Route to Hospital';
    if (s == 'arrived') return 'Arrived at Hospital';
    if (s == 'completed') return 'Case Completed';
    return s;
  }

  Widget _buildProgressBar() {
    final statusIndex = _statuses.indexWhere((x) => x == _currentStatus);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Case Progress',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
        ),
        SizedBox(height: 8),
        LinearProgressIndicator(
          value: statusIndex >= 0 ? (statusIndex + 1) / _statuses.length : 0,
          minHeight: 8,
          borderRadius: BorderRadius.circular(4),
          backgroundColor: AppColors.navy.withOpacity(0.1),
        ),
        SizedBox(height: 4),
        Wrap(children: _buildChips()),
      ],
    );
  }

  List<Widget> _buildChips() {
    final labels = ['Active', 'Assigned', 'En Route', 'Arrived'];
    final currentIdx = _statuses.indexWhere((x) => x == _currentStatus);
    final List<Widget> chips = [];
    for (int i = 0; i < labels.length; i++) {
      final label = labels[i];
      final status = ['active', 'assigned', 'en_route', 'arrived', 'completed'][i];
      final isCurrent = i == currentIdx;
      final isBefore = i < currentIdx + 1;
      final Color bg = isCurrent ? _statusColor(status) : isBefore ? AppColors.navy.withOpacity(0.2) : AppColors.cardWhite;
      chips.add(
        Container(
          padding: EdgeInsets.all(4),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
          child: Text(
            label,
            style: TextStyle(
                color: isCurrent ? Colors.white : AppColors.textMuted,
                fontSize: 11,
                fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal),
          ),
        ),
      );
    }
    return chips;
  }

  Widget _buildTimeline() {
    final List<Widget> tiles = [];
    tiles.add(_timelineItem('SOS Sent', _currentStatus == 'active', Icons.send));
    tiles.add(_timelineItem('Responder Assigned', _currentStatus == 'assigned', Icons.person));
    tiles.add(_timelineItem('En Route', _currentStatus == 'en_route', Icons.directions));
    tiles.add(_timelineItem('Arrived', _currentStatus == 'arrived', Icons.check_circle));
    tiles.add(_timelineItem('Completed', _currentStatus == 'completed', Icons.done));
    return Column(children: tiles);
  }

  Widget _timelineItem(String label, bool completed, IconData icon) {
    final Color dotColor = completed ? AppColors.sevLow : AppColors.navy;
    final TextStyle labelStyle =
        TextStyle(color: completed ? AppColors.sevLow : AppColors.textMuted, fontSize: 12, fontWeight: completed ? FontWeight.bold : FontWeight.normal);
    final Widget checkIcon = Icon(completed ? Icons.check_circle : Icons.remove, size: 14, color: completed ? AppColors.sevLow : AppColors.textMuted);
    return Padding(
      padding: EdgeInsets.all(4),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
                color: completed ? AppColors.sevLow : Colors.transparent,
                shape: BoxShape.circle),
            child: Icon(icon, size: 12, color: dotColor),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Row(
              children: [
                Text(label, style: labelStyle),
                Spacer(),
                checkIcon,
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _cancelEmergency() async {
    try {
      await ApiService.updateCaseStatus(widget.caseId, 'cancelled');
      await _fetchHospitalStatus();
    } catch (e) {
      print('Cancel error: $e');
    }
  }

  Future<void> _updateCaseStatus() async {
    // Advance to the next valid status allowed by the backend
    String? next;
    if (_currentStatus == 'en_route') next = 'arrived';
    else if (_currentStatus == 'arrived') next = 'completed';
    if (next == null) return;
    try {
      await ApiService.updateCaseStatus(widget.caseId, next);
      await _fetchHospitalStatus();
    } catch (e) {
      print('Update status error: $e');
    }
  }

  Widget _buildActionButtons() {
    return Column(
      children: [
        Text(
          'Actions',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
        ),
        SizedBox(height: 12),
        ElevatedButton.icon(
          onPressed: _cancelEmergency,
          icon: Icon(Icons.cancel_outlined),
          label: Text('Cancel Emergency'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.emergencyRed,
            foregroundColor: Colors.white,
            padding: EdgeInsets.all(24),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        SizedBox(height: 12),
        ElevatedButton.icon(
          onPressed: _updateCaseStatus,
          icon: Icon(Icons.update_outlined),
          label: Text('Update Case Status'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.navy,
            foregroundColor: Colors.white,
            padding: EdgeInsets.all(24),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        SizedBox(height: 12),
        ElevatedButton.icon(
          onPressed: _fetchHospitalStatus,
          icon: Icon(Icons.refresh),
          label: Text('Refresh Status'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.navy,
            foregroundColor: Colors.white,
            padding: EdgeInsets.all(24),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ],
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, color: AppColors.textMuted, size: 20),
        SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(color: AppColors.textMuted, fontSize: 12),
              ),
              SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w500, color: AppColors.textPrimary),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _socket?.close();
    super.dispose();
  }

  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Hospital Dashboard'),
        actions: [
          Container(
              padding: EdgeInsets.all(6),
              decoration: BoxDecoration(
                  color: _statusColor(_currentStatus).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20)),
              child: Text(
                _getStatusLabel(_currentStatus),
                style: TextStyle(
                    color: _statusColor(_currentStatus),
                    fontWeight: FontWeight.bold,
                    fontSize: 12))),
        ],
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Card(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                  width: 60,
                                  height: 60,
                                  decoration: BoxDecoration(
                                      color: AppColors.navy.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(12)),
                                  child: Icon(Icons.local_hospital, color: AppColors.navy, size: 32)),
                              SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Case ID: ${widget.caseId}',
                                      style: TextStyle(
                                          fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                                    ),
                                    SizedBox(height: 4),
                                    Text(
                                      _currentHospital.isNotEmpty
                                          ? _currentHospital
                                          : 'Select Hospital',
                                      style: TextStyle(
                                          fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                                    ),
                                    SizedBox(height: 4),
                                    Text(
                                      _currentStatus == 'active'
                                          ? 'SOS sent - finding nearest hospital'
                                          : 'Nearest emergency hospital selected',
                                      style: TextStyle(
                                          color: AppColors.textMuted, fontSize: 13),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 16),
                          _buildInfoRow(
                              Icons.map_outlined,
                              'Distance',
                              _currentStatus != 'active'
                                  ? '${_distanceKm.toStringAsFixed(1)} km'
                                  : '0.0 km'),
                          SizedBox(height: 8),
                          _buildInfoRow(
                              Icons.access_time_outlined,
                              'ETA to Hospital',
                              _etaMinutes ?? '-- min'),
                          SizedBox(height: 8),
                          _buildInfoRow(
                              Icons.phone_outlined,
                              'Responder',
                              _currentStatus != 'active' ? 'Assigned' : 'Not yet assigned'),
                          SizedBox(height: 24),
                          _buildProgressBar(),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: 24),
                  _buildTimeline(),
                  SizedBox(height: 32),
                  _buildActionButtons(),
                ],
              ),
            ),
    );
  }
}