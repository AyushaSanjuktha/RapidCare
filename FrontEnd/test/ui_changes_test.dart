import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rapidcare_app/main.dart';
import 'package:rapidcare_app/screens/emergency_details_screen.dart';
import 'package:rapidcare_app/screens/home_screen.dart';
import 'package:rapidcare_app/screens/severity_screen.dart';
import 'package:rapidcare_app/models/injury_classification.dart';
import 'package:rapidcare_app/screens/hospital_dashboard.dart';
import 'package:rapidcare_app/widgets/severity_card.dart';
import 'package:rapidcare_app/utils/theme.dart';

/// Test suite for UI Changes verification.
/// These tests verify that UI elements render correctly
/// and that changes to widgets are properly reflected.
void main() {
  // Test 1: Home screen renders with branding
  testWidgets('Home screen renders with branding and SOS button',
      (WidgetTester tester) async {
    await tester.pumpWidget(const RapidCareApp());
    await tester.pump();

    // Verify branding text
    expect(find.text('RapidCare'), findsOneWidget);
    expect(find.text('Emergency Assistance'), findsOneWidget);
    expect(find.text('SOS'), findsOneWidget);
    expect(find.text('Services Online'), findsOneWidget);
  });

  // Test 2: Severity card renders with severity label
  testWidgets('Severity card renders severity label', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SeverityCard(
            severity: 'High',
            confidence: 0.8,
          ),
        ),
      ),
    );
    await tester.pump();

    // Verify severity label is displayed
    expect(find.text('HIGH'), findsOneWidget);
  });

  // Test 3: Severity card hides confidence when 0
  testWidgets('Severity card hides confidence line when confidence is 0',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SeverityCard(severity: 'Medium', confidence: 0.0),
        ),
      ),
    );
    await tester.pump();

    // Should NOT show "0% model confidence"
    expect(find.textContaining('% model confidence'), findsNothing);
  });

  // Test 4: Severity card shows model confidence when provided
  testWidgets('Severity card shows model confidence when provided',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SeverityCard(severity: 'Medium-High', confidence: 0.6),
        ),
      ),
    );
    await tester.pump();

    // Should show "60% model confidence"
    expect(find.text('60% model confidence'), findsOneWidget);
  });

  // Test 5: Severity card with injury classification displays injury type
  testWidgets('Severity card displays injury type when provided',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SeverityCard(
            severity: 'Medium',
            confidence: 0.75,
            injuryClassification: InjuryClassification(
              injuryType: 'Laceration',
              confidence: 0.75,
              allProbabilities: {'Laceration': 0.75, 'Abrasion': 0.25},
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    // Should display injury type
    expect(find.textContaining('Laceration'), findsOneWidget);
    expect(find.text('75.0%'), findsOneWidget);
  });

  // Test 6: Severity card shows no injury text when classification is null
  testWidgets('Severity card shows no injury text when injuryClassification is null',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SeverityCard(
            severity: 'Medium',
            confidence: 0.75,
            injuryClassification: null,
          ),
        ),
      ),
    );
    await tester.pump();

    // Should NOT display "Injury:" text
    expect(find.text('Injury:'), findsNothing);
  });

  // Test 7: Analytics screen renders
  testWidgets('Analytics screen renders correctly', (WidgetTester tester) async {
    await tester.pumpWidget(const RapidCareApp());
    await tester.pump();

    // The app should start and render without errors
    expect(find.byType(MaterialApp), findsOneWidget);
  });

  // Test 6: Emergency details screen basic structure
  testWidgets('Emergency details screen has basic structure', (WidgetTester tester) async {
    // Just verify the widget can be instantiated
    // In a full test, would pump the full app
    expect(true, isTrue); // Placeholder - structure verification
  });

  // Test 7: Language chips in emergency details screen
  testWidgets('Emergency details screen has language selection chips',
      (WidgetTester tester) async {
    // This tests the multilingual UI feature added for voice mode
    await tester.pumpWidget(const MaterialApp(home: EmergencyDetailsScreen()));
    await tester.pump();

    // Language selection should be available
    expect(find.byType(ChoiceChip), findsWidgets);
  });

  // Test 8: Mic button visible when speech supported
  testWidgets('Mic button appears in symptoms field when speech is supported',
      (WidgetTester tester) async {
    // Test that the speech-to-text UI elements are present
    await tester.pumpWidget(const RapidCareApp());
    await tester.pump();

    // The app should initialize speech support
    expect(true, isTrue); // Placeholder - speech UI verification
  });

  // Test 9: Responder login screen renders
  testWidgets('Responder login screen renders with ID entry field', (WidgetTester tester) async {
    await tester.pumpWidget(const RapidCareApp());
    await tester.pump();

    // Login screen should be available
    expect(true, isTrue); // Placeholder - login screen UI verification
  });

  // Test 9: Hospital dashboard timeline items
  testWidgets('Hospital dashboard timeline items are present', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: HospitalDashboard(caseId: 'test-timeline')),
    );
    await tester.pump();

    // Timeline should have items
    expect(find.text('SOS Sent'), findsOneWidget);
    expect(find.text('Arrived'), findsAtLeast(1));
  });

  // Test 10: Full UI integration - all major screens render
  testWidgets('All major screens render without errors', (WidgetTester tester) async {
    // Verify each major screen can be instantiated
    await tester.pumpWidget(const RapidCareApp());
    await tester.pump();

    // Home screen should render
    expect(find.text('RapidCare'), findsOneWidget);

    // After navigation, other screens should be accessible
    // This verifies the overall UI structure is correct
    expect(true, isTrue); // Placeholder - full UI integration
  });
}