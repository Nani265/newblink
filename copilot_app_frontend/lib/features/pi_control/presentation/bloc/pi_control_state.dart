import 'package:equatable/equatable.dart';

import '../../data/datasources/pi_control_remote_datasource.dart';
import '../../domain/entities/pi_device.dart';

/// Filter options for device list
enum DeviceFilter { all, online, offline, alerts }

abstract class PiControlState extends Equatable {
  const PiControlState();

  @override
  List<Object?> get props => [];
}

class PiControlInitial extends PiControlState {}

class PiControlLoading extends PiControlState {}

class PiControlLoaded extends PiControlState {
  final List<PiDevice> devices;
  final bool mqttConnected;
  final int? selectedDeviceId;
  final bool sendingCommand;
  final String? commandMessage;
  final bool commandSuccess;
  final CommandResponseModel? commandResponse;
  final List<CommandHistoryEntry> commandHistory;
  final SystemMetricsModel? systemMetrics;
  final DeviceFilter filter;
  final String searchQuery;

  const PiControlLoaded({
    required this.devices,
    required this.mqttConnected,
    this.selectedDeviceId,
    this.sendingCommand = false,
    this.commandMessage,
    this.commandSuccess = false,
    this.commandResponse,
    this.commandHistory = const [],
    this.systemMetrics,
    this.filter = DeviceFilter.all,
    this.searchQuery = '',
  });

  /// Get filtered and sorted devices
  List<PiDevice> get filteredDevices {
    var result = devices.where((d) {
      // Apply search filter
      if (searchQuery.isNotEmpty) {
        if (!d.deviceId.toLowerCase().contains(searchQuery.toLowerCase())) {
          return false;
        }
      }
      // Apply status filter
      switch (filter) {
        case DeviceFilter.all:
          return true;
        case DeviceFilter.online:
          return d.isOnline;
        case DeviceFilter.offline:
          return !d.isOnline;
        case DeviceFilter.alerts:
          return d.hasAlert;
      }
    }).toList();

    // Sort: critical first, then warning, then online, then offline
    result.sort((a, b) {
      if (a.isCritical && !b.isCritical) return -1;
      if (!a.isCritical && b.isCritical) return 1;
      if (a.isWarning && !b.isWarning) return -1;
      if (!a.isWarning && b.isWarning) return 1;
      if (a.isOnline && !b.isOnline) return -1;
      if (!a.isOnline && b.isOnline) return 1;
      return a.deviceId.compareTo(b.deviceId);
    });

    return result;
  }

  /// Get counts for filter badges
  int get onlineCount => devices.where((d) => d.isOnline).length;
  int get offlineCount => devices.where((d) => !d.isOnline).length;
  int get alertCount => devices.where((d) => d.hasAlert).length;

  PiControlLoaded copyWith({
    List<PiDevice>? devices,
    bool? mqttConnected,
    int? selectedDeviceId,
    bool? sendingCommand,
    String? commandMessage,
    bool? commandSuccess,
    CommandResponseModel? commandResponse,
    List<CommandHistoryEntry>? commandHistory,
    SystemMetricsModel? systemMetrics,
    DeviceFilter? filter,
    String? searchQuery,
    bool clearSelection = false,
    bool clearCommandMessage = false,
    bool clearCommandResponse = false,
  }) {
    return PiControlLoaded(
      devices: devices ?? this.devices,
      mqttConnected: mqttConnected ?? this.mqttConnected,
      selectedDeviceId: clearSelection ? null : (selectedDeviceId ?? this.selectedDeviceId),
      sendingCommand: sendingCommand ?? this.sendingCommand,
      commandMessage: clearCommandMessage ? null : (commandMessage ?? this.commandMessage),
      commandSuccess: commandSuccess ?? this.commandSuccess,
      commandResponse: clearCommandResponse ? null : (commandResponse ?? this.commandResponse),
      commandHistory: clearSelection ? const [] : (commandHistory ?? this.commandHistory),
      systemMetrics: clearSelection ? null : (systemMetrics ?? this.systemMetrics),
      filter: filter ?? this.filter,
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }

  PiDevice? get selectedDevice {
    if (selectedDeviceId == null) return null;
    try {
      return devices.firstWhere((d) => d.id == selectedDeviceId);
    } catch (_) {
      return null;
    }
  }

  @override
  List<Object?> get props => [
        devices,
        mqttConnected,
        selectedDeviceId,
        sendingCommand,
        commandMessage,
        commandSuccess,
        commandResponse,
        commandHistory,
        systemMetrics,
        filter,
        searchQuery,
      ];
}

class PiControlError extends PiControlState {
  final String message;

  const PiControlError(this.message);

  @override
  List<Object?> get props => [message];
}
