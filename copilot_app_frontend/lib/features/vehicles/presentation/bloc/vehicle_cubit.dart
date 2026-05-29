import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/vehicle_model.dart';
import '../../domain/repositories/vehicle_repository.dart';
import 'vehicle_state.dart';

class VehicleCubit extends Cubit<VehicleState> {
  final VehicleRepository _vehicleRepository;
  
  List<VehicleModel> _allVehicles = [];

  VehicleCubit(this._vehicleRepository) : super(VehicleInitial());

  Future<void> loadVehicles({bool refresh = false}) async {
    if (refresh) {
      _allVehicles = [];
    }
    
    emit(VehicleLoading());

    final result = await _vehicleRepository.getVehicles(page: 1, limit: 50);

    result.fold(
      (failure) => emit(VehicleError(failure.message)),
      (vehicles) {
        _allVehicles = vehicles;
        emit(VehicleLoaded(
          vehicles: vehicles,
          currentPage: 1,
          hasMore: vehicles.length >= 50,
        ));
      },
    );
  }

  Future<void> loadMoreVehicles() async {
    final currentState = state;
    if (currentState is! VehicleLoaded || !currentState.hasMore) return;

    final nextPage = currentState.currentPage + 1;
    final result = await _vehicleRepository.getVehicles(page: nextPage, limit: 50);

    result.fold(
      (failure) => emit(VehicleError(failure.message)),
      (vehicles) {
        _allVehicles.addAll(vehicles);
        emit(currentState.copyWith(
          vehicles: List.from(_allVehicles),
          currentPage: nextPage,
          hasMore: vehicles.length >= 50,
        ));
      },
    );
  }

  Future<void> getVehicleDetail(int id) async {
    emit(VehicleLoading());

    final result = await _vehicleRepository.getVehicle(id);

    result.fold(
      (failure) => emit(VehicleError(failure.message)),
      (vehicle) => emit(VehicleDetailLoaded(vehicle)),
    );
  }

  Future<void> createVehicle(Map<String, dynamic> data) async {
    emit(VehicleLoading());

    final result = await _vehicleRepository.createVehicle(data);

    result.fold(
      (failure) => emit(VehicleError(failure.message)),
      (vehicle) {
        _allVehicles.insert(0, vehicle);
        emit(const VehicleActionSuccess('Vehicle created successfully'));
      },
    );
  }

  Future<void> updateVehicle(int id, Map<String, dynamic> data) async {
    emit(VehicleLoading());

    final result = await _vehicleRepository.updateVehicle(id, data);

    result.fold(
      (failure) => emit(VehicleError(failure.message)),
      (vehicle) {
        final index = _allVehicles.indexWhere((v) => v.id == id);
        if (index != -1) {
          _allVehicles[index] = vehicle;
        }
        emit(const VehicleActionSuccess('Vehicle updated successfully'));
      },
    );
  }

  Future<void> deleteVehicle(int id) async {
    emit(VehicleLoading());

    final result = await _vehicleRepository.deleteVehicle(id);

    result.fold(
      (failure) => emit(VehicleError(failure.message)),
      (_) {
        _allVehicles.removeWhere((v) => v.id == id);
        emit(const VehicleActionSuccess('Vehicle deleted successfully'));
      },
    );
  }

  void restoreVehicleList() {
    emit(VehicleLoaded(vehicles: _allVehicles));
  }
}
