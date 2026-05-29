import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/datasources/pi_control_remote_datasource.dart';
import '../../domain/entities/pi_device.dart';
import '../../domain/repositories/pi_control_repository.dart';
import 'pi_control_state.dart';

class PiControlCubit extends Cubit<PiControlState> {
  final PiControlRepository _repository;
  Timer? _refreshTimer;
  Timer? _metricsTimer;

  PiControlCubit(this._repository) : super(PiControlInitial());

  /// Load devices and start auto-refresh
  Future<void> loadDevices() async {
    emit(PiControlLoading());

    final devicesResult = await _repository.getDevices();
    final mqttResult = await _repository.getMqttStatus();

    devicesResult.fold(
      (failure) => emit(PiControlError(failure.message)),
      (devices) {
        final mqttConnected = mqttResult.fold(
          (_) => false,
          (status) => status.connected,
        );
        emit(PiControlLoaded(
          devices: devices,
          mqttConnected: mqttConnected,
        ));
        _startAutoRefresh();
      },
    );
  }

  /// Refresh devices without showing loading state
  Future<void> refreshDevices() async {
    final currentState = state;
    if (currentState is! PiControlLoaded) return;

    final devicesResult = await _repository.getDevices();
    final mqttResult = await _repository.getMqttStatus();

    devicesResult.fold(
      (failure) {
        // Keep current state on refresh failure
      },
      (devices) {
        final mqttConnected = mqttResult.fold(
          (_) => currentState.mqttConnected,
          (status) => status.connected,
        );
        emit(currentState.copyWith(
          devices: devices,
          mqttConnected: mqttConnected,
        ));
      },
    );
  }

  /// Select a device for command panel
  void selectDevice(int deviceId) {
    final currentState = state;
    if (currentState is PiControlLoaded) {
      emit(currentState.copyWith(
        selectedDeviceId: deviceId,
        clearCommandMessage: true,
      ));
      // Fetch command history and metrics for selected device
      _fetchCommandHistory(deviceId);
      _fetchDeviceMetrics(deviceId);
      // Start auto-refresh for metrics
      _startMetricsRefresh(deviceId);
    }
  }

  /// Fetch command history for a device
  Future<void> _fetchCommandHistory(int deviceId) async {
    final result = await _repository.getCommandHistory(deviceId);
    final currentState = state;
    if (currentState is! PiControlLoaded) return;
    if (currentState.selectedDeviceId != deviceId) return;

    result.fold(
      (_) {},
      (history) {
        emit(currentState.copyWith(commandHistory: history));
      },
    );
  }

  /// Fetch system metrics for a device
  Future<void> _fetchDeviceMetrics(int deviceId) async {
    final result = await _repository.getDeviceMetrics(deviceId);
    final currentState = state;
    if (currentState is! PiControlLoaded) return;
    if (currentState.selectedDeviceId != deviceId) return;

    result.fold(
      (_) {},
      (metrics) {
        if (metrics != null) {
          emit(currentState.copyWith(systemMetrics: metrics));
        }
      },
    );
  }

  /// Clear device selection
  void clearSelection() {
    _stopMetricsRefresh();
    final currentState = state;
    if (currentState is PiControlLoaded) {
      emit(currentState.copyWith(clearSelection: true, clearCommandMessage: true));
    }
  }

  /// Set device filter
  void setFilter(DeviceFilter filter) {
    final currentState = state;
    if (currentState is PiControlLoaded) {
      emit(currentState.copyWith(filter: filter));
    }
  }

  /// Set search query
  void setSearchQuery(String query) {
    final currentState = state;
    if (currentState is PiControlLoaded) {
      emit(currentState.copyWith(searchQuery: query));
    }
  }

  /// Start auto-refresh for metrics
  void _startMetricsRefresh(int deviceId) {
    _metricsTimer?.cancel();
    // Refresh metrics every 30 seconds
    _metricsTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      final currentState = state;
      if (currentState is PiControlLoaded && currentState.selectedDeviceId == deviceId) {
        _fetchDeviceMetrics(deviceId);
      }
    });
  }

  /// Stop metrics auto-refresh
  void _stopMetricsRefresh() {
    _metricsTimer?.cancel();
    _metricsTimer = null;
  }

  /// Send command to selected device
  Future<void> sendCommand(PiCommand command, {Map<String, dynamic>? params}) async {
    final currentState = state;
    if (currentState is! PiControlLoaded) return;
    if (currentState.selectedDeviceId == null) return;

    emit(currentState.copyWith(sendingCommand: true, clearCommandMessage: true, clearCommandResponse: true));

    final result = await _repository.sendCommand(
      currentState.selectedDeviceId!,
      command,
      params: params,
    );

    result.fold(
      (failure) {
        emit(currentState.copyWith(
          sendingCommand: false,
          commandMessage: failure.message,
          commandSuccess: false,
        ));
      },
      (commandResult) {
        emit(currentState.copyWith(
          sendingCommand: false,
          commandMessage: commandResult.message,
          commandSuccess: commandResult.success,
        ));
        // Poll for command response after a short delay
        _pollCommandResponse(currentState.selectedDeviceId!);
      },
    );
  }

  /// Poll for command response from device
  Future<void> _pollCommandResponse(int deviceId) async {
    // Wait for Pi to process and respond
    await Future.delayed(const Duration(milliseconds: 1500));
    
    final currentState = state;
    if (currentState is! PiControlLoaded) return;
    if (currentState.selectedDeviceId != deviceId) return;

    final result = await _repository.getCommandResponse(deviceId);
    result.fold(
      (_) {}, // Ignore errors
      (response) {
        if (response != null) {
          emit(currentState.copyWith(commandResponse: response));
          // Refresh history after response
          _fetchCommandHistory(deviceId);
        }
      },
    );
  }

  /// Manually fetch command response
  Future<void> fetchCommandResponse() async {
    final currentState = state;
    if (currentState is! PiControlLoaded) return;
    if (currentState.selectedDeviceId == null) return;

    final result = await _repository.getCommandResponse(currentState.selectedDeviceId!);
    result.fold(
      (_) {},
      (response) {
        if (response != null) {
          emit(currentState.copyWith(commandResponse: response));
        }
      },
    );
  }

  void _startAutoRefresh() {
    _refreshTimer?.cancel();
    // Refresh every 30 seconds
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      refreshDevices();
    });
  }

  @override
  Future<void> close() {
    _refreshTimer?.cancel();
    _metricsTimer?.cancel();
    return super.close();
  }
}
