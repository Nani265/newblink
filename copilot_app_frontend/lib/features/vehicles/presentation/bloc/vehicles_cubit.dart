import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/vehicle_model.dart';
import '../../domain/repositories/vehicle_repository.dart';
import 'vehicles_state.dart';

class VehiclesCubit extends Cubit<VehiclesState> {
  final VehicleRepository _vehicleRepository;
  Timer? _statusRefreshTimer;

  VehiclesCubit(this._vehicleRepository) : super(const VehiclesState());

  @override
  Future<void> close() {
    _statusRefreshTimer?.cancel();
    return super.close();
  }

  Future<void> loadVehicles() async {
    emit(state.copyWith(status: VehiclesStatus.loading));

    final result = await _vehicleRepository.getVehicles(page: 1, limit: 100);

    result.fold(
      (failure) => emit(state.copyWith(
        status: VehiclesStatus.error,
        errorMessage: failure.message,
      )),
      (vehicles) async {
        final totalPages = (vehicles.length / state.itemsPerPage).ceil();
        emit(state.copyWith(
          status: VehiclesStatus.loaded,
          vehicles: vehicles,
          filteredVehicles: vehicles,
          totalPages: totalPages > 0 ? totalPages : 1,
        ));
        
        // Fetch real-time status for all vehicles
        await _fetchBatchStatus(vehicles.map((v) => v.id).toList());
        
        // Start periodic refresh (every 30 seconds)
        _startStatusRefresh();
      },
    );
  }

  void _startStatusRefresh() {
    _statusRefreshTimer?.cancel();
    _statusRefreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (state.vehicles.isNotEmpty) {
        _fetchBatchStatus(state.vehicles.map((v) => v.id).toList());
      }
    });
  }

  Future<void> _fetchBatchStatus(List<int> vehicleIds) async {
    if (vehicleIds.isEmpty) return;

    final result = await _vehicleRepository.getBatchVehicleStatus(vehicleIds);
    result.fold(
      (failure) => null, // Silently fail, keep existing status
      (statusMap) {
        final Map<int, VehicleStatusInfo> statuses = {};
        for (final entry in statusMap.entries) {
          statuses[entry.key] = VehicleStatusInfo(
            vehicleId: entry.key,
            driverStatus: entry.value['driver_status'] ?? 'Idle',
            vehicleStatus: entry.value['vehicle_status'] ?? 'Idle',
          );
        }
        emit(state.copyWith(vehicleStatuses: statuses));
      },
    );
  }

  void search(String query) {
    final filtered = state.vehicles.where((vehicle) {
      final searchLower = query.toLowerCase();
      return vehicle.vehicleName.toLowerCase().contains(searchLower) ||
          vehicle.plateNumber.toLowerCase().contains(searchLower);
    }).toList();

    final totalPages = (filtered.length / state.itemsPerPage).ceil();

    emit(state.copyWith(
      searchQuery: query,
      filteredVehicles: filtered,
      currentPage: 1,
      totalPages: totalPages > 0 ? totalPages : 1,
    ));
  }

  void setFilter(String? filter) {
    List<VehicleModel> filtered;

    if (filter == null || filter.isEmpty) {
      filtered = state.vehicles;
    } else {
      final filterRunning = filter.toLowerCase() == 'running';
      // Use real-time status from vehicleStatuses map, fallback to isActive
      filtered = state.vehicles.where((v) {
        final statusInfo = state.vehicleStatuses[v.id];
        final isRunning = statusInfo?.isRunning ?? (v.isActive == 1);
        return isRunning == filterRunning;
      }).toList();
    }

    if (state.searchQuery.isNotEmpty) {
      final searchLower = state.searchQuery.toLowerCase();
      filtered = filtered.where((vehicle) {
        return vehicle.vehicleName.toLowerCase().contains(searchLower) ||
            vehicle.plateNumber.toLowerCase().contains(searchLower);
      }).toList();
    }

    final totalPages = (filtered.length / state.itemsPerPage).ceil();

    emit(state.copyWith(
      filterBy: filter,
      filteredVehicles: filtered,
      currentPage: 1,
      totalPages: totalPages > 0 ? totalPages : 1,
    ));
  }

  Future<void> createVehicle(Map<String, dynamic> data) async {
    emit(state.copyWith(status: VehiclesStatus.loading));

    final result = await _vehicleRepository.createVehicle(data);

    result.fold(
      (failure) => emit(state.copyWith(
        status: VehiclesStatus.error,
        errorMessage: failure.message,
      )),
      (vehicle) {
        final newVehicles = [vehicle, ...state.vehicles];
        final totalPages = (newVehicles.length / state.itemsPerPage).ceil();
        emit(state.copyWith(
          status: VehiclesStatus.createSuccess,
          vehicles: newVehicles,
          filteredVehicles: newVehicles,
          totalPages: totalPages,
        ));
      },
    );
  }

  Future<void> updateVehicle(int id, Map<String, dynamic> data) async {
    emit(state.copyWith(status: VehiclesStatus.loading));

    final result = await _vehicleRepository.updateVehicle(id, data);

    result.fold(
      (failure) => emit(state.copyWith(
        status: VehiclesStatus.error,
        errorMessage: failure.message,
      )),
      (vehicle) {
        final updatedVehicles = state.vehicles.map((v) {
          if (v.id == vehicle.id) return vehicle;
          return v;
        }).toList();

        final updatedFiltered = state.filteredVehicles.map((v) {
          if (v.id == vehicle.id) return vehicle;
          return v;
        }).toList();

        emit(state.copyWith(
          status: VehiclesStatus.updateSuccess,
          vehicles: updatedVehicles,
          filteredVehicles: updatedFiltered,
        ));
      },
    );
  }

  Future<void> deleteVehicle(int vehicleId) async {
    emit(state.copyWith(status: VehiclesStatus.loading));

    final result = await _vehicleRepository.deleteVehicle(vehicleId);

    result.fold(
      (failure) => emit(state.copyWith(
        status: VehiclesStatus.error,
        errorMessage: failure.message,
      )),
      (_) {
        final updatedVehicles = state.vehicles.where((v) => v.id != vehicleId).toList();
        final updatedFiltered = state.filteredVehicles.where((v) => v.id != vehicleId).toList();
        final totalPages = (updatedFiltered.length / state.itemsPerPage).ceil();

        emit(state.copyWith(
          status: VehiclesStatus.deleteSuccess,
          vehicles: updatedVehicles,
          filteredVehicles: updatedFiltered,
          totalPages: totalPages > 0 ? totalPages : 1,
        ));
      },
    );
  }

  void goToPage(int page) {
    if (page >= 1 && page <= state.totalPages) {
      emit(state.copyWith(currentPage: page, status: VehiclesStatus.loaded));
    }
  }

  void nextPage() {
    if (state.currentPage < state.totalPages) {
      emit(state.copyWith(currentPage: state.currentPage + 1, status: VehiclesStatus.loaded));
    }
  }

  void previousPage() {
    if (state.currentPage > 1) {
      emit(state.copyWith(currentPage: state.currentPage - 1, status: VehiclesStatus.loaded));
    }
  }

  /// Reset status to loaded (used after showing success dialogs)
  void resetStatus() {
    if (state.status == VehiclesStatus.createSuccess ||
        state.status == VehiclesStatus.updateSuccess ||
        state.status == VehiclesStatus.deleteSuccess ||
        state.status == VehiclesStatus.assignSuccess) {
      emit(state.copyWith(status: VehiclesStatus.loaded));
    }
  }

  /// Assign vehicle to a different fleet owner (admin only)
  Future<void> assignVehicleToFleetOwner(int vehicleId, int ownerId) async {
    emit(state.copyWith(status: VehiclesStatus.loading));

    final result = await _vehicleRepository.assignVehicleToFleetOwner(vehicleId, ownerId);

    result.fold(
      (failure) => emit(state.copyWith(
        status: VehiclesStatus.error,
        errorMessage: failure.message,
      )),
      (_) {
        // Emit success status, then reload vehicles to get updated data
        emit(state.copyWith(status: VehiclesStatus.assignSuccess));
        // Reload vehicles to reflect the change
        loadVehicles();
      },
    );
  }
}
