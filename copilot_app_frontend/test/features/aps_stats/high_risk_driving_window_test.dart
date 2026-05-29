import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sapience_dashboard/features/aps_stats/domain/entities/aps_stats.dart';
import 'package:sapience_dashboard/features/aps_stats/presentation/widgets/high_risk_driving_window_row.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(
        home: Scaffold(
          body: SizedBox(width: 800, child: child),
        ),
      );

  testWidgets('renders High Risk badge and red-family fill for high level', (tester) async {
    const row = HighRiskDrivingWindowRow(
      data: RiskTimeframe(
        timeframe: '22:00-02:00 AM',
        value: 4200,
        percentage: 60,
        riskLevel: RiskLevel.high,
      ),
      highColor: Color(0xFFD32F2F),
      lowColor: Color(0xFF2E7D32),
      trackColor: Color(0xFFE0E0E0),
    );
    await tester.pumpWidget(wrap(row));

    expect(find.text('High Risk'), findsOneWidget);
    expect(find.text('4,200 events'), findsOneWidget);
    expect(find.text('60%'), findsOneWidget);
    expect(find.text('22:00-02:00 AM'), findsOneWidget);
  });

  testWidgets('renders Low Risk badge for low level', (tester) async {
    const row = HighRiskDrivingWindowRow(
      data: RiskTimeframe(
        timeframe: '10:00-14:00 PM',
        value: 400,
        percentage: 15,
        riskLevel: RiskLevel.low,
      ),
      highColor: Color(0xFFD32F2F),
      lowColor: Color(0xFF2E7D32),
      trackColor: Color(0xFFE0E0E0),
    );
    await tester.pumpWidget(wrap(row));

    expect(find.text('Low Risk'), findsOneWidget);
    expect(find.text('400 events'), findsOneWidget);
    expect(find.text('15%'), findsOneWidget);
  });

  test('assetForTimeframe returns night svg for 22:00-02:00 AM', () {
    expect(HighRiskDrivingWindowRow.assetForTimeframe('22:00-02:00 AM'),
        'assets/icons/night.svg');
  });

  test('assetForTimeframe returns sun-rise svg for 02:00-06:00 AM', () {
    expect(HighRiskDrivingWindowRow.assetForTimeframe('02:00-06:00 AM'),
        'assets/icons/sun-rise.svg');
  });

  test('assetForTimeframe returns day svg for remaining windows', () {
    expect(HighRiskDrivingWindowRow.assetForTimeframe('06:00-10:00 AM'),
        'assets/icons/day.svg');
    expect(HighRiskDrivingWindowRow.assetForTimeframe('10:00-14:00 PM'),
        'assets/icons/day.svg');
    expect(HighRiskDrivingWindowRow.assetForTimeframe('14:00-18:00 PM'),
        'assets/icons/day.svg');
    expect(HighRiskDrivingWindowRow.assetForTimeframe('18:00-22:00 PM'),
        'assets/icons/day.svg');
  });

  test('assetForTimeframe falls back to day svg for unknown label', () {
    expect(HighRiskDrivingWindowRow.assetForTimeframe('unknown'),
        'assets/icons/day.svg');
  });
}
