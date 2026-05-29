import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;

import '../../../../core/config/app_config.dart';
import '../../../../core/services/websocket_service.dart';
import '../widgets/animated_vehicle_marker.dart';

// States
abstract class LiveMapState extends Equatable {
  const LiveMapState();

  @override
  List<Object?> get props => [];
}

class LiveMapInitial extends LiveMapState {}

class LiveMapLoading extends LiveMapState {}

class LiveMapConnected extends LiveMapState {
  final Map<String, VehicleMapData> vehicles;
  final String? selectedVehicleId;
  final bool isSimulating;
  final LiveMapStats stats;

  const LiveMapConnected({
    required this.vehicles,
    this.selectedVehicleId,
    this.isSimulating = false,
    required this.stats,
  });

  @override
  List<Object?> get props => [vehicles, selectedVehicleId, isSimulating, stats];

  LiveMapConnected copyWith({
    Map<String, VehicleMapData>? vehicles,
    String? selectedVehicleId,
    bool? clearSelection,
    bool? isSimulating,
    LiveMapStats? stats,
  }) {
    return LiveMapConnected(
      vehicles: vehicles ?? this.vehicles,
      selectedVehicleId: clearSelection == true ? null : (selectedVehicleId ?? this.selectedVehicleId),
      isSimulating: isSimulating ?? this.isSimulating,
      stats: stats ?? this.stats,
    );
  }
}

class LiveMapError extends LiveMapState {
  final String message;

  const LiveMapError(this.message);

  @override
  List<Object?> get props => [message];
}

class LiveMapStats {
  final int totalVehicles;
  final int activeVehicles;
  final int alertCount;
  final int drowsyCount;
  final int overspeedingCount;

  const LiveMapStats({
    this.totalVehicles = 0,
    this.activeVehicles = 0,
    this.alertCount = 0,
    this.drowsyCount = 0,
    this.overspeedingCount = 0,
  });

  factory LiveMapStats.fromVehicles(Map<String, VehicleMapData> vehicles) {
    int active = 0;
    int alerts = 0;
    int drowsy = 0;
    int overspeeding = 0;

    for (final v in vehicles.values) {
      if (v.driverStatus.toLowerCase() == 'active') active++;
      if (v.hasAlert) alerts++;
      if (v.driverStatus.toLowerCase().contains('drowsy') ||
          v.driverStatus.toLowerCase().contains('sleeping') ||
          v.driverStatus.toLowerCase().contains('yawning')) {
        drowsy++;
      }
      if (v.speed > 80) overspeeding++; // Threshold for overspeeding
    }

    return LiveMapStats(
      totalVehicles: vehicles.length,
      activeVehicles: active,
      alertCount: alerts,
      drowsyCount: drowsy,
      overspeedingCount: overspeeding,
    );
  }
}

// Cubit
class LiveMapCubit extends Cubit<LiveMapState> {
  final WebSocketService _webSocketService;
  StreamSubscription<VehicleUpdate>? _wsSubscription;
  Timer? _simulationTimer;
  bool _isDisposed = false;

  LiveMapCubit(this._webSocketService) : super(LiveMapInitial());

  String get _baseUrl {
    final url = AppConfig.apiBaseUrl;
    if (url.endsWith('/api')) {
      return url.substring(0, url.length - 4);
    }
    return url;
  }

  Future<void> initialize() async {
    emit(LiveMapLoading());
    await _loadInitialData();
    _subscribeToWebSocket();
  }

  Future<void> _loadInitialData() async {
    try {
      // Emit empty connected state immediately so the map is usable
      emit(LiveMapConnected(
        vehicles: const {},
        stats: const LiveMapStats(),
      ));
    } catch (e) {
      emit(LiveMapConnected(
        vehicles: const {},
        stats: const LiveMapStats(),
      ));
    }
  }

  void _subscribeToWebSocket() {
    if (_isDisposed) return;

    // Ensure WebSocket is connected
    _webSocketService.connect();

    // Listen to the shared WebSocketService stream (real MQTT data)
    _wsSubscription = _webSocketService.updates.listen(_onVehicleUpdate);
  }

  void _onVehicleUpdate(VehicleUpdate update) {
    if (_isDisposed) return;
    if (state is! LiveMapConnected) return;

    // Skip updates without valid coordinates
    if (update.latitude == 0 && update.longitude == 0) return;
    // Only process location updates
    if (!update.isLocation) return;

    final currentState = state as LiveMapConnected;
    final updatedVehicles = Map<String, VehicleMapData>.from(currentState.vehicles);

    final deviceId = update.deviceId;
    final vehicleNo = update.plateNumber.isNotEmpty
        ? update.plateNumber
        : (update.vehicleName.isNotEmpty ? update.vehicleName : deviceId);

    // Parse driver status
    String driverStatus = update.driverStatus;
    bool hasAlert = false;
    String? alertType;

    switch (driverStatus) {
      case 'Sleeping':
        hasAlert = true;
        alertType = 'Driver Drowsy';
        break;
      case 'Yawning':
        hasAlert = true;
        alertType = 'Driver Fatigued';
        break;
      case 'OverSpeeding':
        hasAlert = true;
        alertType = 'Overspeeding';
        break;
      case 'RashDriving':
        hasAlert = true;
        alertType = 'Rash Driving';
        break;
      case 'NoFace':
        hasAlert = true;
        alertType = 'No Face';
        break;
    }

    final newVehicle = VehicleMapData(
      deviceId: deviceId,
      vehicleNo: vehicleNo,
      position: LatLng(update.latitude, update.longitude),
      speed: update.speed,
      heading: 0,
      driverStatus: driverStatus,
      hasAlert: hasAlert,
      alertType: alertType,
      timestamp: update.timestamp,
    );

    // Calculate heading if we have previous position
    final previousVehicle = updatedVehicles[deviceId];
    double heading = 0;
    if (previousVehicle != null && previousVehicle.position != newVehicle.position) {
      heading = VehicleMapData.calculateBearing(
        previousVehicle.position,
        newVehicle.position,
      );
    }

    updatedVehicles[deviceId] = newVehicle.copyWith(heading: heading);

    emit(currentState.copyWith(
      vehicles: updatedVehicles,
      stats: LiveMapStats.fromVehicles(updatedVehicles),
    ));
  }

  void selectVehicle(String? vehicleId) {
    if (state is LiveMapConnected) {
      final currentState = state as LiveMapConnected;
      emit(currentState.copyWith(
        selectedVehicleId: vehicleId,
        clearSelection: vehicleId == null,
      ));
    }
  }

  Future<void> startSimulation() async {
    if (state is LiveMapConnected) {
      final currentState = state as LiveMapConnected;
      emit(currentState.copyWith(isSimulating: true));

      // Start continuous simulation on backend
      try {
        await http.post(Uri.parse('$_baseUrl/api/live-data/simulate/start'));
      } catch (e) {
        // Fallback to manual polling if continuous endpoint not available
        _simulationTimer?.cancel();
        _simulationTimer = Timer.periodic(const Duration(seconds: 2), (_) async {
          if (!_isDisposed && state is LiveMapConnected) {
            try {
              await http.post(Uri.parse('$_baseUrl/api/live-data/simulate'));
            } catch (e) {
              // Ignore errors
            }
          }
        });
      }
    }
  }

  Future<void> stopSimulation() async {
    _simulationTimer?.cancel();
    _simulationTimer = null;

    // Stop continuous simulation on backend
    try {
      await http.post(Uri.parse('$_baseUrl/api/live-data/simulate/stop'));
    } catch (e) {
      // Ignore errors
    }

    if (state is LiveMapConnected) {
      final currentState = state as LiveMapConnected;
      emit(currentState.copyWith(isSimulating: false));
    }
  }

  Future<void> clearData() async {
    if (state is LiveMapConnected) {
      emit(LiveMapConnected(
        vehicles: const {},
        stats: const LiveMapStats(),
      ));
    }
  }

  @override
  Future<void> close() {
    _isDisposed = true;
    _wsSubscription?.cancel();
    _simulationTimer?.cancel();
    return super.close();
  }
}
