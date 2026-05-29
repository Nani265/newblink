import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sapience_dashboard/core/error/failures.dart';
import 'package:sapience_dashboard/core/services/websocket_service.dart';
import 'package:sapience_dashboard/features/installation/installed_vehicles/domain/entities/installed_vehicle.dart';
import 'package:sapience_dashboard/features/installation/installed_vehicles/domain/repositories/installed_vehicles_repository.dart';
import 'package:sapience_dashboard/features/installation/installed_vehicles/presentation/bloc/installed_vehicles_cubit.dart';
import 'package:sapience_dashboard/features/installation/installed_vehicles/presentation/bloc/installed_vehicles_state.dart';

// ---------------------------------------------------------------------------
// Fakes
// ---------------------------------------------------------------------------

class _FakeRepo implements InstalledVehiclesRepository {
  Either<Failure, InstalledVehiclesPage>? next;
  int callCount = 0;
  String? lastSearch;
  int? lastPage;
  int? lastLimit;

  @override
  Future<Either<Failure, InstalledVehiclesPage>> getInstalledVehicles({
    int page = 1,
    int limit = 20,
    String? search,
  }) async {
    callCount++;
    lastSearch = search;
    lastPage = page;
    lastLimit = limit;
    return next ??
        Right(const InstalledVehiclesPage(items: [], page: 1, limit: 20, total: 0));
  }
}

/// Minimal fake that implements WebSocketService's interface needed by the cubit.
/// Uses noSuchMethod to stub unused members. Does NOT open any network connection.
class _FakeWs implements WebSocketService {
  final _controller = StreamController<VehicleUpdate>.broadcast();
  final _connController = StreamController<bool>.broadcast();

  @override
  Stream<VehicleUpdate> get updates => _controller.stream;

  @override
  Stream<bool> get connectionStatus => _connController.stream;

  void emit(VehicleUpdate update) => _controller.add(update);
  void emitConnection(bool connected) => _connController.add(connected);

  void dispose() {
    _controller.close();
    _connController.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

InstalledVehicle _vehicle(int id) => InstalledVehicle(
      vehicleId: id,
      vehicleCode: 'V$id',
      plateNumber: 'KA-$id',
      deviceId: 'D$id',
      telemetryStatus: TelemetryStatus.running,
      dataVerified: false,
      installedAt: DateTime(2026, 5, 1),
      lastDataReceivedAt: DateTime(2026, 5, 4),
    );

VehicleUpdate _makeVehicleUpdate({
  required String type,
  String? event,
  required int vehicleId,
  bool dataVerified = false,
}) =>
    VehicleUpdate(
      type: type,
      vehicleId: vehicleId,
      ownerId: 1,
      deviceId: 'D$vehicleId',
      plateNumber: 'KA-$vehicleId',
      vehicleName: 'Vehicle $vehicleId',
      latitude: 0.0,
      longitude: 0.0,
      speed: 0.0,
      acceleration: 0.0,
      driverStatus: 'Active',
      dataVerified: dataVerified,
      event: event,
      timestamp: DateTime(2026, 5, 4),
    );

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  group('InstalledVehiclesCubit', () {
    // -----------------------------------------------------------------------
    // Original 5 tests (updated to pass a fake WebSocketService)
    // -----------------------------------------------------------------------

    test('emits loading then loaded on success', () async {
      final repo = _FakeRepo()
        ..next = Right(InstalledVehiclesPage(
          items: [_vehicle(1), _vehicle(2)],
          page: 1,
          limit: 20,
          total: 2,
        ));
      final ws = _FakeWs();
      final cubit = InstalledVehiclesCubit(repo, ws);
      final emitted = <InstalledVehiclesState>[];
      final sub = cubit.stream.listen(emitted.add);

      await cubit.load();
      await Future<void>.delayed(Duration.zero);

      expect(emitted.map((s) => s.status), [
        InstalledVehiclesStatus.loading,
        InstalledVehiclesStatus.loaded,
      ]);
      expect(emitted.last.items.length, 2);
      expect(emitted.last.total, 2);

      await sub.cancel();
      await cubit.close();
      ws.dispose();
    });

    test('emits loading then error on failure', () async {
      final repo = _FakeRepo()..next = const Left(ServerFailure('boom'));
      final ws = _FakeWs();
      final cubit = InstalledVehiclesCubit(repo, ws);
      final emitted = <InstalledVehiclesState>[];
      final sub = cubit.stream.listen(emitted.add);

      await cubit.load();
      await Future<void>.delayed(Duration.zero);

      expect(emitted.last.status, InstalledVehiclesStatus.error);
      expect(emitted.last.errorMessage, 'boom');

      await sub.cancel();
      await cubit.close();
      ws.dispose();
    });

    test('searchChanged passes query to repo and resets page to 1', () async {
      final repo = _FakeRepo();
      final ws = _FakeWs();
      final cubit = InstalledVehiclesCubit(repo, ws);

      await cubit.load(page: 3);
      expect(repo.lastPage, 3);

      await cubit.searchChanged('abc');
      expect(repo.lastSearch, 'abc');
      expect(repo.lastPage, 1);

      await cubit.close();
      ws.dispose();
    });

    test('goToPage navigates without changing search', () async {
      final repo = _FakeRepo();
      final ws = _FakeWs();
      final cubit = InstalledVehiclesCubit(repo, ws);
      await cubit.load(search: 'KA');
      expect(repo.lastSearch, 'KA');

      await cubit.goToPage(5);
      expect(repo.lastSearch, 'KA');
      expect(repo.lastPage, 5);

      await cubit.close();
      ws.dispose();
    });

    test('totalPages computes correctly', () {
      const s1 = InstalledVehiclesState(total: 0, limit: 20);
      const s2 = InstalledVehiclesState(total: 1, limit: 20);
      const s3 = InstalledVehiclesState(total: 20, limit: 20);
      const s4 = InstalledVehiclesState(total: 21, limit: 20);
      const s5 = InstalledVehiclesState(total: 100, limit: 20);

      expect(s1.totalPages, 1);
      expect(s2.totalPages, 1);
      expect(s3.totalPages, 1);
      expect(s4.totalPages, 2);
      expect(s5.totalPages, 5);
    });

    // -----------------------------------------------------------------------
    // New WebSocket reaction tests
    // -----------------------------------------------------------------------

    test(
        'patches dataVerified to true on installation_updated:verified for visible vehicle',
        () async {
      final repo = _FakeRepo()
        ..next = Right(InstalledVehiclesPage(
          items: [_vehicle(1).copyWith(dataVerified: false)],
          page: 1,
          limit: 20,
          total: 1,
        ));
      final ws = _FakeWs();
      final cubit = InstalledVehiclesCubit(repo, ws);
      await cubit.load();

      // Sanity check: starts unverified
      expect(cubit.state.items.first.dataVerified, isFalse);

      ws.emit(_makeVehicleUpdate(
        type: 'installation_updated',
        event: 'verified',
        vehicleId: 1,
        dataVerified: true,
      ));
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.items.first.dataVerified, isTrue);
      await cubit.close();
      ws.dispose();
    });

    test(
        'does NOT mutate when verified event arrives for a vehicle not in the current page',
        () async {
      final repo = _FakeRepo()
        ..next = Right(InstalledVehiclesPage(
          items: [_vehicle(1)],
          page: 1,
          limit: 20,
          total: 1,
        ));
      final ws = _FakeWs();
      final cubit = InstalledVehiclesCubit(repo, ws);
      await cubit.load();
      final stateBefore = cubit.state;

      ws.emit(_makeVehicleUpdate(
        type: 'installation_updated',
        event: 'verified',
        vehicleId: 999, // not in current page
        dataVerified: true,
      ));
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state, equals(stateBefore));
      await cubit.close();
      ws.dispose();
    });

    test(
        'soft-refreshes when completed event arrives for a vehicle not in the current page',
        () async {
      final repo = _FakeRepo()
        ..next = Right(InstalledVehiclesPage(
          items: [_vehicle(1)],
          page: 1,
          limit: 20,
          total: 1,
        ));
      final ws = _FakeWs();
      final cubit = InstalledVehiclesCubit(repo, ws);
      await cubit.load();
      final initialCallCount = repo.callCount;

      ws.emit(_makeVehicleUpdate(
        type: 'installation_updated',
        event: 'completed',
        vehicleId: 999,
        dataVerified: false,
      ));
      await Future<void>.delayed(Duration.zero);

      expect(repo.callCount, greaterThan(initialCallCount),
          reason: 'load() should have re-fired');
      await cubit.close();
      ws.dispose();
    });

    test('ignores updates while not in loaded state', () async {
      final repo = _FakeRepo();
      final ws = _FakeWs();
      final cubit = InstalledVehiclesCubit(repo, ws);
      // Cubit is in initial state, no load() called

      ws.emit(_makeVehicleUpdate(
        type: 'installation_updated',
        event: 'verified',
        vehicleId: 1,
        dataVerified: true,
      ));
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.status, InstalledVehiclesStatus.initial);
      await cubit.close();
      ws.dispose();
    });

    test('ignores device_state updates (Task 17 timer handles telemetry refresh)', () async {
      final repo = _FakeRepo()
        ..next = Right(InstalledVehiclesPage(
          items: [_vehicle(1)],
          page: 1, limit: 20, total: 1,
        ));
      final ws = _FakeWs();
      final cubit = InstalledVehiclesCubit(repo, ws);
      await cubit.load();
      final stateBefore = cubit.state;

      ws.emit(_makeVehicleUpdate(
        type: 'device_state',
        vehicleId: 1,
      ));
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state, equals(stateBefore));
      await cubit.close();
      ws.dispose();
    });

    // -----------------------------------------------------------------------
    // Reconnect re-fetch tests (Fix I1)
    // -----------------------------------------------------------------------

    test('re-fetches on connectionStatus true after a loaded state', () async {
      final repo = _FakeRepo()
        ..next = Right(InstalledVehiclesPage(
          items: [_vehicle(1)],
          page: 1,
          limit: 20,
          total: 1,
        ));
      final ws = _FakeWs();
      final cubit = InstalledVehiclesCubit(repo, ws);
      await cubit.load();
      final initialCallCount = repo.callCount;

      ws.emitConnection(true);
      await Future<void>.delayed(Duration.zero);

      expect(repo.callCount, greaterThan(initialCallCount));
      await cubit.close();
      ws.dispose();
    });

    test('does not re-fetch on connectionStatus false', () async {
      final repo = _FakeRepo()
        ..next = Right(InstalledVehiclesPage(
          items: [_vehicle(1)],
          page: 1,
          limit: 20,
          total: 1,
        ));
      final ws = _FakeWs();
      final cubit = InstalledVehiclesCubit(repo, ws);
      await cubit.load();
      final initialCallCount = repo.callCount;

      ws.emitConnection(false);
      await Future<void>.delayed(Duration.zero);

      expect(repo.callCount, equals(initialCallCount));
      await cubit.close();
      ws.dispose();
    });
  });
}
