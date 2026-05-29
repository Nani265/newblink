import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sapience_dashboard/core/services/websocket_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  VehicleUpdate makeUpdate({
    required int ownerId,
    int vehicleId = 42,
    String type = 'location',
  }) {
    return VehicleUpdate(
      type: type,
      vehicleId: vehicleId,
      ownerId: ownerId,
      deviceId: 'dev',
      plateNumber: 'PL 1',
      vehicleName: 'V',
      latitude: 0,
      longitude: 0,
      speed: 0,
      acceleration: 0,
      driverStatus: 'Sleeping',
      timestamp: DateTime.utc(2026, 1, 1),
    );
  }

  Future<WebSocketService> newServiceWithUser({
    required int userId,
    required String role,
  }) async {
    SharedPreferences.setMockInitialValues({
      'cached_user': jsonEncode({'id': userId, 'role': role}),
      'access_token': 'test-token',
    });
    final prefs = await SharedPreferences.getInstance();
    final svc = WebSocketService(prefs);
    svc.loadSessionIdentityForTest(); // test seam added in Task 8
    return svc;
  }

  group('_isAuthorizedForUpdate', () {
    test('fleet owner accepts own-vehicle update', () async {
      final svc = await newServiceWithUser(userId: 35, role: 'fleet_owner');
      expect(svc.isAuthorizedForUpdate(makeUpdate(ownerId: 35)), isTrue);
    });

    test('fleet owner drops cross-owner update', () async {
      final svc = await newServiceWithUser(userId: 35, role: 'fleet_owner');
      expect(svc.isAuthorizedForUpdate(makeUpdate(ownerId: 30)), isFalse);
    });

    test('fleet owner drops unattributed update (ownerId=0)', () async {
      final svc = await newServiceWithUser(userId: 35, role: 'fleet_owner');
      expect(svc.isAuthorizedForUpdate(makeUpdate(ownerId: 0)), isFalse);
    });

    test('admin accepts unattributed update', () async {
      final svc = await newServiceWithUser(userId: 1, role: 'admin');
      expect(svc.isAuthorizedForUpdate(makeUpdate(ownerId: 0)), isTrue);
    });

    test('admin accepts cross-owner update', () async {
      final svc = await newServiceWithUser(userId: 1, role: 'admin');
      expect(svc.isAuthorizedForUpdate(makeUpdate(ownerId: 35)), isTrue);
    });

    test('installation user accepts installation_updated update', () async {
      final svc = await newServiceWithUser(userId: 99, role: 'installation');
      expect(
        svc.isAuthorizedForUpdate(
          makeUpdate(ownerId: 5, type: 'installation_updated'),
        ),
        isTrue,
      );
    });

    test('installation user accepts device_state update', () async {
      final svc = await newServiceWithUser(userId: 99, role: 'installation');
      expect(
        svc.isAuthorizedForUpdate(
          makeUpdate(ownerId: 5, type: 'device_state'),
        ),
        isTrue,
      );
    });

    test('installation user rejects location update', () async {
      final svc = await newServiceWithUser(userId: 99, role: 'installation');
      expect(
        svc.isAuthorizedForUpdate(
          makeUpdate(ownerId: 5, type: 'location'),
        ),
        isFalse,
      );
    });

    test('installation user rejects image update', () async {
      final svc = await newServiceWithUser(userId: 99, role: 'installation');
      expect(
        svc.isAuthorizedForUpdate(
          makeUpdate(ownerId: 5, type: 'image'),
        ),
        isFalse,
      );
    });

    test('installation user rejects alert update', () async {
      final svc = await newServiceWithUser(userId: 99, role: 'installation');
      expect(
        svc.isAuthorizedForUpdate(
          makeUpdate(ownerId: 5, type: 'alert'),
        ),
        isFalse,
      );
    });
  });

  group('_onMessage integration', () {
    test('drops cross-owner JSON frame — no streams emit', () async {
      final svc = await newServiceWithUser(userId: 35, role: 'fleet_owner');

      var updatesEmitted = 0;
      var alertsEmitted = 0;
      svc.updates.listen((_) => updatesEmitted++);
      svc.alerts.listen((_) => alertsEmitted++);

      final frame = jsonEncode({
        'type': 'alert',
        'vehicle_id': 200,
        'owner_id': 30,
        'device_id': 'dev',
        'plate_number': 'KA 30 A 6232',
        'vehicle_name': 'Varadlines 003',
        'driver_status': 'Sleeping',
        'alert_message': 'Driver sleeping',
        'timestamp': DateTime.utc(2026, 4, 21).toIso8601String(),
      });

      svc.handleMessageForTest(frame); // test seam added in Task 8

      // Allow microtasks to flush.
      await Future<void>.delayed(Duration.zero);

      expect(updatesEmitted, 0, reason: 'cross-owner update must not be forwarded');
      expect(alertsEmitted, 0, reason: 'cross-owner alert must not be forwarded');
    });

    test('forwards own-owner JSON frame to both streams', () async {
      final svc = await newServiceWithUser(userId: 35, role: 'fleet_owner');

      var updatesEmitted = 0;
      var alertsEmitted = 0;
      svc.updates.listen((_) => updatesEmitted++);
      svc.alerts.listen((_) => alertsEmitted++);

      final frame = jsonEncode({
        'type': 'alert',
        'vehicle_id': 127,
        'owner_id': 35,
        'device_id': 'dev',
        'plate_number': '1136',
        'vehicle_name': '1136',
        'driver_status': 'Sleeping',
        'alert_message': 'Driver sleeping',
        'timestamp': DateTime.utc(2026, 4, 21).toIso8601String(),
      });

      svc.handleMessageForTest(frame);

      await Future<void>.delayed(Duration.zero);

      expect(updatesEmitted, 1);
      expect(alertsEmitted, 1);
    });
  });
}
