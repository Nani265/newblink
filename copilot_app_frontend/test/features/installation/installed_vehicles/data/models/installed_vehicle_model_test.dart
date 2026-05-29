import 'package:flutter_test/flutter_test.dart';
import 'package:sapience_dashboard/features/installation/installed_vehicles/data/models/installed_vehicle_model.dart';
import 'package:sapience_dashboard/features/installation/installed_vehicles/domain/entities/installed_vehicle.dart';

void main() {
  group('InstalledVehicleModel.fromJson', () {
    test('parses a complete payload', () {
      final json = {
        'vehicle_id': 42,
        'vehicle_code': '202604-0042',
        'plate_number': 'KA-01-AB-1234',
        'device_id': 'DEV-9001',
        'telemetry_status': 'running',
        'data_verified': true,
        'installed_at': '2026-04-12T10:34:00Z',
        'last_data_received_at': '2026-05-04T09:12:33Z',
      };

      final model = InstalledVehicleModel.fromJson(json);

      expect(model.vehicleId, 42);
      expect(model.vehicleCode, '202604-0042');
      expect(model.plateNumber, 'KA-01-AB-1234');
      expect(model.deviceId, 'DEV-9001');
      expect(model.telemetryStatus, 'running');
      expect(model.dataVerified, isTrue);
      expect(model.installedAt, DateTime.parse('2026-04-12T10:34:00Z'));
      expect(model.lastDataReceivedAt, DateTime.parse('2026-05-04T09:12:33Z'));
    });

    test('absent data_verified key parses as false (omitempty contract)', () {
      // Backend uses `json:"data_verified,omitempty"` — false values are
      // transmitted as a missing JSON key. The Flutter parser must interpret
      // absent-as-false to keep the wire contract intact.
      final json = {
        'vehicle_id': 1,
        'vehicle_code': 'V1',
        'plate_number': 'KA-1',
        'device_id': 'D1',
        'telemetry_status': 'idle',
        // no data_verified
        'installed_at': '2026-04-01T00:00:00Z',
        'last_data_received_at': null,
      };

      final model = InstalledVehicleModel.fromJson(json);
      expect(model.dataVerified, isFalse);
    });

    test('null timestamps remain null', () {
      final json = {
        'vehicle_id': 1,
        'vehicle_code': 'V1',
        'plate_number': 'KA-1',
        'device_id': 'D1',
        'telemetry_status': 'no_data',
        'data_verified': false,
        'installed_at': null,
        'last_data_received_at': null,
      };

      final model = InstalledVehicleModel.fromJson(json);
      expect(model.installedAt, isNull);
      expect(model.lastDataReceivedAt, isNull);
    });

    test('missing string fields default to empty', () {
      // Defensive: the backend should never send these as missing, but the
      // parser uses `?? ''` so the UI never crashes on a partial payload.
      final json = {
        'vehicle_id': 1,
        // no vehicle_code, plate_number, device_id, telemetry_status
        'data_verified': true,
        'installed_at': null,
        'last_data_received_at': null,
      };

      final model = InstalledVehicleModel.fromJson(json);
      expect(model.vehicleCode, '');
      expect(model.plateNumber, '');
      expect(model.deviceId, '');
      expect(model.telemetryStatus, 'no_data'); // parser default
    });

    test('toEntity maps telemetry_status string to enum', () {
      final cases = {
        'running': TelemetryStatus.running,
        'idle': TelemetryStatus.idle,
        'no_data': TelemetryStatus.noData,
        'unknown_value': TelemetryStatus.noData, // unknown defaults to noData
      };

      cases.forEach((raw, expected) {
        final model = InstalledVehicleModel(
          vehicleId: 1,
          vehicleCode: 'V1',
          plateNumber: 'KA-1',
          deviceId: 'D1',
          telemetryStatus: raw,
          dataVerified: false,
          installedAt: null,
          lastDataReceivedAt: null,
        );
        expect(model.toEntity().telemetryStatus, expected, reason: 'raw="$raw"');
      });
    });
  });
}
