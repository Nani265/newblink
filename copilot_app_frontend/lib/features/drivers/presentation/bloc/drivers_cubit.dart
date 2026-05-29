import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/driver_model.dart';
import '../../domain/repositories/driver_repository.dart';
import 'drivers_state.dart';

class DriversCubit extends Cubit<DriversState> {
  final DriverRepository _driverRepository;
  Timer? _statusRefreshTimer;

  DriversCubit(this._driverRepository) : super(const DriversState());

  @override
  Future<void> close() {
    _statusRefreshTimer?.cancel();
    return super.close();
  }

  Future<void> loadDrivers() async {
    emit(state.copyWith(status: DriversStatus.loading));

    final result = await _driverRepository.getDrivers(page: 1, limit: 100);

    result.fold(
      (failure) => emit(state.copyWith(
        status: DriversStatus.error,
        errorMessage: failure.message,
      )),
      (drivers) async {
        final totalPages = (drivers.length / state.itemsPerPage).ceil();
        emit(state.copyWith(
          status: DriversStatus.loaded,
          drivers: drivers,
          filteredDrivers: drivers,
          totalPages: totalPages > 0 ? totalPages : 1,
        ));

        // Fetch real-time status for all drivers
        await _fetchBatchStatus(drivers.map((d) => d.id).toList());

        // Start periodic refresh (every 30 seconds)
        _startStatusRefresh();
      },
    );
  }

  void _startStatusRefresh() {
    _statusRefreshTimer?.cancel();
    _statusRefreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (state.drivers.isNotEmpty) {
        _fetchBatchStatus(state.drivers.map((d) => d.id).toList());
      }
    });
  }

  Future<void> _fetchBatchStatus(List<int> driverIds) async {
    if (driverIds.isEmpty) return;

    final result = await _driverRepository.getBatchDriverStatus(driverIds);
    result.fold(
      (failure) => null, // Silently fail, keep existing status
      (statusMap) {
        emit(state.copyWith(driverStatuses: statusMap));
      },
    );
  }

  void search(String query) {
    final filtered = state.drivers.where((driver) {
      final searchLower = query.toLowerCase();
      return driver.name.toLowerCase().contains(searchLower) ||
          driver.phone.toLowerCase().contains(searchLower);
    }).toList();

    final totalPages = (filtered.length / state.itemsPerPage).ceil();

    emit(state.copyWith(
      searchQuery: query,
      filteredDrivers: filtered,
      currentPage: 1,
      totalPages: totalPages > 0 ? totalPages : 1,
    ));
  }

  void setFilter(String? filter) {
    List<DriverModel> filtered;

    if (filter == null || filter.isEmpty) {
      filtered = state.drivers;
    } else {
      final isRunning = filter.toLowerCase() == 'running';
      filtered = state.drivers.where((d) => d.isActive == isRunning).toList();
    }

    if (state.searchQuery.isNotEmpty) {
      final searchLower = state.searchQuery.toLowerCase();
      filtered = filtered.where((driver) {
        return driver.name.toLowerCase().contains(searchLower) ||
            driver.phone.toLowerCase().contains(searchLower);
      }).toList();
    }

    final totalPages = (filtered.length / state.itemsPerPage).ceil();

    emit(state.copyWith(
      filterBy: filter,
      filteredDrivers: filtered,
      currentPage: 1,
      totalPages: totalPages > 0 ? totalPages : 1,
    ));
  }

  Future<void> createDriver(Map<String, dynamic> data) async {
    emit(state.copyWith(status: DriversStatus.loading));

    final result = await _driverRepository.createDriver(data);

    result.fold(
      (failure) => emit(state.copyWith(
        status: DriversStatus.error,
        errorMessage: failure.message,
      )),
      (driver) {
        final newDrivers = [driver, ...state.drivers];
        final totalPages = (newDrivers.length / state.itemsPerPage).ceil();
        emit(state.copyWith(
          status: DriversStatus.createSuccess,
          drivers: newDrivers,
          filteredDrivers: newDrivers,
          totalPages: totalPages,
        ));
      },
    );
  }

  Future<void> updateDriver(int id, Map<String, dynamic> data) async {
    emit(state.copyWith(status: DriversStatus.loading));

    final result = await _driverRepository.updateDriver(id, data);

    result.fold(
      (failure) => emit(state.copyWith(
        status: DriversStatus.error,
        errorMessage: failure.message,
      )),
      (driver) {
        final updatedDrivers = state.drivers.map((d) {
          if (d.id == driver.id) return driver;
          return d;
        }).toList();

        final updatedFiltered = state.filteredDrivers.map((d) {
          if (d.id == driver.id) return driver;
          return d;
        }).toList();

        emit(state.copyWith(
          status: DriversStatus.updateSuccess,
          drivers: updatedDrivers,
          filteredDrivers: updatedFiltered,
        ));
      },
    );
  }

  Future<void> deleteDriver(int driverId) async {
    emit(state.copyWith(status: DriversStatus.loading));

    final result = await _driverRepository.deleteDriver(driverId);

    result.fold(
      (failure) => emit(state.copyWith(
        status: DriversStatus.error,
        errorMessage: failure.message,
      )),
      (_) {
        final updatedDrivers = state.drivers.where((d) => d.id != driverId).toList();
        final updatedFiltered = state.filteredDrivers.where((d) => d.id != driverId).toList();
        final totalPages = (updatedFiltered.length / state.itemsPerPage).ceil();

        emit(state.copyWith(
          status: DriversStatus.deleteSuccess,
          drivers: updatedDrivers,
          filteredDrivers: updatedFiltered,
          totalPages: totalPages > 0 ? totalPages : 1,
        ));
      },
    );
  }

  Future<void> transferDriver(int driverId, int newOwnerId) async {
    emit(state.copyWith(status: DriversStatus.loading));

    final result = await _driverRepository.transferDriver(driverId, newOwnerId);

    result.fold(
      (failure) => emit(state.copyWith(
        status: DriversStatus.error,
        errorMessage: failure.message,
      )),
      (driver) {
        // Remove driver from current list (since it now belongs to another fleet)
        final updatedDrivers = state.drivers.where((d) => d.id != driverId).toList();
        final updatedFiltered = state.filteredDrivers.where((d) => d.id != driverId).toList();
        final totalPages = (updatedFiltered.length / state.itemsPerPage).ceil();

        emit(state.copyWith(
          status: DriversStatus.transferSuccess,
          drivers: updatedDrivers,
          filteredDrivers: updatedFiltered,
          totalPages: totalPages > 0 ? totalPages : 1,
        ));
      },
    );
  }

  void resetStatus() {
    emit(state.copyWith(status: DriversStatus.loaded));
  }

  void goToPage(int page) {
    if (page >= 1 && page <= state.totalPages) {
      emit(state.copyWith(currentPage: page));
    }
  }

  void nextPage() {
    if (state.currentPage < state.totalPages) {
      emit(state.copyWith(currentPage: state.currentPage + 1));
    }
  }

  void previousPage() {
    if (state.currentPage > 1) {
      emit(state.copyWith(currentPage: state.currentPage - 1));
    }
  }
}
