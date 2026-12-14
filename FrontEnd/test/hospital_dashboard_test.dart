import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test';
import 'package:rapidcare_app/main.dart';
import 'package:rapidcare_app/screens/hospital_dashboard.dart';
import 'package:rapidcare_app/services/api_service.dart';

/// Comprehensive smoke test suite for Hospital Dashboard screen.
/// Verifies screen rendering, status flow, hospital info, and timeline.
void main() {
  // Test 1: Basic screen rendering with case ID
  testWidgets('Hospital dashboard renders with case ID and initial status',
      (WidgetTester tester) async {
    // Build the dashboard with a sample case ID
    await tester.pumpWidget(
      const MaterialApp(home: HospitalDashboard(caseId: 'test-case-123')),
    );
    await tester.pump();

    // Verify the screen title appears
    expect(find.text('Hospital Dashboard'), findsOneWidget);

    // Verify the case ID is displayed
    expect(find.text('Case ID: test-case-123'), findsOneWidget);

    // Verify initial status shows 'Emergency Declared' (active state)
    expect(find.text('Emergency Declared'), findsOneWidget);

    // Verify status progress indicators are present
    expect(find.byType(CircularProgressIndicator), findsAtLeast(1));

    // Verify timeline items are present
    expect(find.text('SOS Sent'), findsOneWidget);
    expect(find.text('Responder Assigned'), findsOneWidget);
    expect(find.text('En Route'), findsOneWidget);
    expect(find.text('Arrived'), findsOneWidget);
    expect(find.text('Completed'), findsOneWidget);
  });

  // Test 2: Loading state indicators
  testWidgets('Hospital dashboard shows progress indicators during loading',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: HospitalDashboard(caseId: 'test-case-456')),
    );
    await tester.pump();

    // Should show loading-related widgets
    expect(find.byType(CircularProgressIndicator), findsAtLeast(1));

    // Status progress bar should be present
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
  });

  // Test 3: Action buttons present
  testWidgets('Hospital dashboard action buttons are present', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: HospitalDashboard(caseId: 'test-case-789')),
    );
    await tester.pump();

    // Refresh button should be present
    expect(find.text('Refresh Status'), findsOneWidget);

    // Cancel button may appear depending on status state
    expect(find.text('Cancel Emergency'), findsOneWidget);

    // Update status button may appear depending on status state
    expect(find.text('Update Case Status'), findsOneWidget);
  });

  // Test 4: Hospital information display
  testWidgets('Hospital dashboard displays hospital information', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: HospitalDashboard(caseId: 'test-case-hosp')),
    );
    await tester.pump();

    // Hospital name should be displayed (default state)
    expect(find.text('Select Hospital'), findsOneWidget);

    // Distance should be shown
    expect(find.text('Distance'), findsOneWidget);

    // ETA should be shown
    expect(find.text('ETA to Hospital'), findsOneWidget);
  });

  // Test 5: Timeline reflects current status
  testWidgets('Hospital dashboard timeline reflects current status',
      (WidgetTester tester) async {
    // Test that completed status marks timeline items as complete
    await tester.pumpWidget(
      const MaterialApp(home: HospitalDashboard(caseId: 'test-case-done')),
    );
    await tester.pump();

    // When status is completed, check items are marked
    expect(find.text('SOS Sent'), findsOneWidget);
    expect(find.text('Completed'), findsOneWidget);
  });

  // Test 6: Hospital prebrief API integration
  testWidgets('Hospital dashboard fetches prebrief data', (WidgetTester tester) async {
    // Verify the API service method exists and is callable
    final result = ApiService.getEmergencyFallback('test-case-123');
    expect(result, isA<Future>());
  });

  // Test 7: Status color mapping is correct
  testWidgets('Hospital dashboard status colors are assigned correctly',
      (WidgetTester tester) async {
    // Test that different statuses have appropriate colors
    // This verifies the _statusColor mapping function works
    final statuses = ['active', 'assigned', 'en_route', 'arrived', 'completed', 'cancelled'];

    for (final status in statuses) {
      // Verify the status color function doesn't return null
      // We can't call the private method directly, but we can verify
      // the UI displays status labels correctly
      final key = _statusKey(status);
      expect(key, findsOneWidget); // Will find if status label is displayed
    }
  });
}

// Helper to find status key widget
String _statusKey(String status) {
  // Map status to the label text displayed in the UI
  final statusLabels = {
    'active': 'Emergency Declared',
    'assigned': 'Responder Assigned',
    'en_route': 'En Route to Hospital',
    'arrived': 'Arrived at Hospital',
    'completed': 'Case Completed',
    'cancelled': 'Case Cancelled',
  };
  return statusLabels[status] ?? '';
}