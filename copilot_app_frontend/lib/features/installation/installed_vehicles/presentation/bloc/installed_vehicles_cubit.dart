import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/services/websocket_service.dart';
import '../../domain/repositories/installed_vehicles_repository.dart';
import 'installed_vehicles_state.dart';

class InstalledVehiclesCubit extends Cubit<InstalledVehiclesState> {
  final InstalledVehiclesRepository _repository;
  final WebSocketService _ws;
  StreamSubscription<VehicleUpdate>? _wsSub;
  StreamSubscription<bool>? _connectionSub;
  Timer? _refreshTimer;

  InstalledVehiclesCubit(this._repository, this._ws)
      : super(const InstalledVehiclesState()) {
    _wsSub = _ws.updates.listen(_onWsUpdate);
    _connectionSub = _ws.connectionStatus.listen((connected) {
      if (!connected) return;
      // Reconnected after a drop. If we're in a loaded state, re-fetch the
      // current page to catch missed events.
      if (state.status == InstalledVehiclesStatus.loaded) {
        load();
      }
    });
    _refreshTimer = Timer.periodic(const Duration(seconds: 60), (_) {
      if (state.status == InstalledVehiclesStatus.loaded) {
        load();
      }
    });
  }

  Future<void> load({int? page, String? search}) async {
    final nextPage = page ?? state.page;
    final nextSearch = search ?? state.search;

    emit(state.copyWith(
      status: InstalledVehiclesStatus.loading,
      page: nextPage,
      search: nextSearch,
      clearError: true,
    ));

    final result = await _repository.getInstalledVehicles(
      page: nextPage,
      limit: state.limit,
      search: nextSearch,
    );

    result.fold(
      (failure) => emit(state.copyWith(
        status: InstalledVehiclesStatus.error,
        errorMessage: failure.message,
      )),
      (paged) => emit(state.copyWith(
        status: InstalledVehiclesStatus.loaded,
        items: paged.items,
        page: paged.page,
        limit: paged.limit,
        total: paged.total,
      )),
    );
  }

  Future<void> searchChanged(String query) => load(page: 1, search: query);
  Future<void> goToPage(int page) => load(page: page);

  void _onWsUpdate(VehicleUpdate update) {
    if (state.status != InstalledVehiclesStatus.loaded) return;

    if (update.type == 'installation_updated') {
      if (update.event == 'completed') {
        _onCompleted(update);
      } else if (update.event == 'verified') {
        _patchVerified(update.vehicleId);
      }
      return;
    }
    // Other types (device_state) reach the cubit but we don't act on them here —
    // a 60s periodic refresh (Task 17) handles telemetry recompute.
  }

  void _onCompleted(VehicleUpdate update) {
    // If the new vehicle isn't in the currently visible page, soft-refresh.
    final isInCurrentPage =
        state.items.any((v) => v.vehicleId == update.vehicleId);
    if (!isInCurrentPage) {
      load(); // carries forward current page + search
    }
    // If it IS already visible (rare — install just completed for a vehicle on
    // this page), no-op: the existing row's data is already correct.
  }

  void _patchVerified(int vehicleId) {
    var changed = false;
    final next = state.items.map((v) {
      if (v.vehicleId != vehicleId) return v;
      if (v.dataVerified) return v; // already verified
      changed = true;
      return v.copyWith(dataVerified: true);
    }).toList();
    if (changed) emit(state.copyWith(items: next));
  }

  @override
  Future<void> close() {
    _refreshTimer?.cancel();
    _connectionSub?.cancel();
    _wsSub?.cancel();
    return super.close();
  }
}
