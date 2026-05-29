import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sapience_dashboard/features/installation/installed_vehicles/domain/entities/installed_vehicle.dart';
import 'package:sapience_dashboard/features/installation/installed_vehicles/presentation/widgets/installed_vehicles_table.dart';

InstalledVehicle _v(
  int id, {
  bool verified = true,
  TelemetryStatus s = TelemetryStatus.running,
}) =>
    InstalledVehicle(
      vehicleId: id,
      vehicleCode: 'VC-$id',
      plateNumber: 'KA-$id',
      deviceId: 'DEV-$id',
      telemetryStatus: s,
      dataVerified: verified,
      installedAt: DateTime(2026, 5, 1),
      lastDataReceivedAt: DateTime(2026, 5, 4),
    );

InstalledVehicle _vNoTimestamps(int id) => InstalledVehicle(
      vehicleId: id,
      vehicleCode: 'VC-$id',
      plateNumber: 'KA-$id',
      deviceId: 'DEV-$id',
      telemetryStatus: TelemetryStatus.running,
      dataVerified: true,
      installedAt: null,
      lastDataReceivedAt: null,
    );

Widget _wrap(Widget child) => MaterialApp(
      home: Scaffold(
        body: SizedBox(height: 600, child: child),
      ),
    );

void main() {
  testWidgets('renders empty state when no vehicles', (tester) async {
    await tester.pumpWidget(_wrap(const InstalledVehiclesTable(vehicles: [])));
    expect(find.text('No installed vehicles yet.'), findsOneWidget);
  });

  testWidgets('renders rows with vehicle code and device id', (tester) async {
    await tester
        .pumpWidget(_wrap(InstalledVehiclesTable(vehicles: [_v(1), _v(2)])));
    expect(find.text('VC-1'), findsOneWidget);
    expect(find.text('VC-2'), findsOneWidget);
    expect(find.text('DEV-1'), findsOneWidget);
    expect(find.text('DEV-2'), findsOneWidget);
  });

  testWidgets('shows Verified chip when dataVerified is true', (tester) async {
    await tester.pumpWidget(
        _wrap(InstalledVehiclesTable(vehicles: [_v(1, verified: true)])));
    expect(find.text('Verified'), findsOneWidget);
    expect(find.text('Pending verification'), findsNothing);
  });

  testWidgets('shows Pending verification chip when dataVerified is false',
      (tester) async {
    await tester.pumpWidget(
        _wrap(InstalledVehiclesTable(vehicles: [_v(1, verified: false)])));
    expect(find.text('Pending verification'), findsOneWidget);
    expect(find.text('Verified'), findsNothing);
  });

  testWidgets('shows correct status chip for telemetry states',
      (tester) async {
    await tester.pumpWidget(_wrap(InstalledVehiclesTable(vehicles: [
      _v(1, s: TelemetryStatus.running),
      _v(2, s: TelemetryStatus.idle),
      _v(3, s: TelemetryStatus.noData),
    ])));
    expect(find.text('Running'), findsOneWidget);
    expect(find.text('Idle'), findsOneWidget);
    expect(find.text('No data'), findsOneWidget);
  });

  testWidgets('S.No starts at 1 when startIndex is 0', (tester) async {
    await tester.pumpWidget(
        _wrap(InstalledVehiclesTable(vehicles: [_v(1), _v(2)])));
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
  });

  testWidgets('S.No respects startIndex for paginated pages', (tester) async {
    await tester.pumpWidget(_wrap(InstalledVehiclesTable(
      vehicles: [_v(1), _v(2)],
      startIndex: 20, // page 2 with 20 per page → S.No should be 21, 22
    )));
    expect(find.text('21'), findsOneWidget);
    expect(find.text('22'), findsOneWidget);
  });

  testWidgets('renders em-dash when timestamps are null', (tester) async {
    await tester.pumpWidget(_wrap(InstalledVehiclesTable(vehicles: [
      _vNoTimestamps(1),
    ])));
    // The em-dash should appear at least twice: once for installed_at, once for last_data_received_at.
    expect(find.text('—'), findsNWidgets(2));
  });
}
