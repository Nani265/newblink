import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/device_model.dart';
import '../../domain/repositories/device_repository.dart';
import 'device_state.dart';

class DeviceCubit extends Cubit<DeviceState> {
  final DeviceRepository _repository;

  DeviceCubit(this._repository) : super(const DeviceState());

  Future<void> loadDevices() async {
    emit(state.copyWith(status: DeviceStatus.loading));

    final result = await _repository.getDevices();

    result.fold(
      (failure) => emit(state.copyWith(
        status: DeviceStatus.failure,
        errorMessage: failure.message,
      )),
      (devices) => emit(state.copyWith(
        status: DeviceStatus.success,
        devices: devices,
      )),
    );
  }

  Future<void> createDevice({
    required String deviceType,
    required int ownerId,
  }) async {
    emit(state.copyWith(isCreating: true));

    final result = await _repository.createDevice(
      deviceType: deviceType,
      ownerId: ownerId,
    );

    result.fold(
      (failure) => emit(state.copyWith(
        isCreating: false,
        errorMessage: failure.message,
      )),
      (device) {
        final updatedDevices = [device, ...state.devices];
        emit(state.copyWith(
          isCreating: false,
          devices: updatedDevices,
        ));
      },
    );
  }

  Future<void> searchDevices(String query) async {
    if (query.isEmpty) {
      await loadDevices();
      return;
    }

    emit(state.copyWith(status: DeviceStatus.loading));

    final result = await _repository.searchDevices(query: query);

    result.fold(
      (failure) => emit(state.copyWith(
        status: DeviceStatus.failure,
        errorMessage: failure.message,
      )),
      (devices) => emit(state.copyWith(
        status: DeviceStatus.success,
        devices: devices,
      )),
    );
  }

  Future<void> assignDevice({
    required int deviceId,
    required int userId,
  }) async {
    emit(state.copyWith(isAssigning: true));

    final result = await _repository.assignDevice(
      deviceId: deviceId,
      userId: userId,
    );

    result.fold(
      (failure) => emit(state.copyWith(
        isAssigning: false,
        errorMessage: failure.message,
      )),
      (_) {
        emit(state.copyWith(isAssigning: false));
        loadDevices(); // Refresh list
      },
    );
  }

  Future<void> unassignDevice(int id) async {
    final result = await _repository.unassignDevice(id: id);

    result.fold(
      (failure) => emit(state.copyWith(errorMessage: failure.message)),
      (_) => loadDevices(), // Refresh list
    );
  }

  Future<UnassignDeviceInfo?> getUnassignDeviceInfo(int id) async {
    final result = await _repository.getUnassignDeviceInfo(id: id);

    return result.fold(
      (failure) {
        emit(state.copyWith(errorMessage: failure.message));
        return null;
      },
      (info) => info,
    );
  }

  Future<void> deleteDevice(int id) async {
    final result = await _repository.deleteDevice(id: id);

    result.fold(
      (failure) => emit(state.copyWith(errorMessage: failure.message)),
      (_) => loadDevices(), // Refresh list
    );
  }

  Future<void> searchUsers(String query) async {
    emit(state.copyWith(isSearchingUsers: true));

    final result = await _repository.searchUsers(query: query);

    result.fold(
      (failure) => emit(state.copyWith(
        isSearchingUsers: false,
        errorMessage: failure.message,
      )),
      (users) => emit(state.copyWith(
        isSearchingUsers: false,
        searchedUsers: users,
      )),
    );
  }

  Future<void> loadFleetOwners() async {
    emit(state.copyWith(isLoadingFleetOwners: true));

    final result = await _repository.getFleetOwners();

    result.fold(
      (failure) => emit(state.copyWith(
        isLoadingFleetOwners: false,
        errorMessage: failure.message,
      )),
      (users) => emit(state.copyWith(
        isLoadingFleetOwners: false,
        fleetOwners: users,
      )),
    );
  }

  void clearSearchedUsers() {
    emit(state.copyWith(searchedUsers: []));
  }
}
