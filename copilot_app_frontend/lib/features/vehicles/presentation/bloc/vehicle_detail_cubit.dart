import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../../core/services/websocket_service.dart';
import '../../data/models/trip_model.dart';
import '../../data/models/vehicle_detail_model.dart';
import '../../domain/repositories/vehicle_repository.dart';

// States
abstract class VehicleDetailState extends Equatable {
  const VehicleDetailState();

  @override
  List<Object?> get props => [];
}

class VehicleDetailInitial extends VehicleDetailState {}

class VehicleDetailLoading extends VehicleDetailState {}

class VehicleDetailLoaded extends VehicleDetailState {
  final VehicleDetailModel vehicle;
  final VehicleTrackModel? track;
  final VehicleGraphModel? graph;
  final VehicleLiveLocation? liveLocation;
  final List<TripLogEntry> tripLogs;

  const VehicleDetailLoaded({
    required this.vehicle,
    this.track,
    this.graph,
    this.liveLocation,
    this.tripLogs = const [],
  });

  @override
  List<Object?> get props => [vehicle, track, graph, liveLocation, tripLogs];
}

class VehicleDetailError extends VehicleDetailState {
  final String message;

  const VehicleDetailError(this.message);

  @override
  List<Object?> get props => [message];
}

// Cubit
class VehicleDetailCubit extends Cubit<VehicleDetailState> {
  final VehicleRepository _repository;
  final WebSocketService _webSocketService;
  StreamSubscription<VehicleUpdate>? _wsSubscription;
  int? _currentVehicleId;

  VehicleDetailCubit(this._repository, this._webSocketService)
      : super(VehicleDetailInitial()) {
    _subscribeToWebSocket();
  }

  void _subscribeToWebSocket() {
    _wsSubscription = _webSocketService.updates.listen(_onVehicleUpdate);
  }

  void _onVehicleUpdate(VehicleUpdate update) {
    if (state is! VehicleDetailLoaded) return;
    if (_currentVehicleId == null || update.vehicleId != _currentVehicleId) return;

    // Update location for any update type with valid coordinates
    // Both "location" and "image" updates contain real-time GPS data
    final hasValidCoordinates = !(update.latitude == 0 && update.longitude == 0);
    
    if (!hasValidCoordinates) {
      return; // Ignore updates without valid coordinates
    }

    final currentState = state as VehicleDetailLoaded;

    // Update live location with WebSocket data
    // When receiving location data, vehicle is running and driver status is real-time
    final updatedLiveLocation = VehicleLiveLocation(
      vehicleId: update.vehicleId,
      latitude: update.latitude,
      longitude: update.longitude,
      speed: update.speed,
      direction: 0, // WebSocket doesn't provide direction
      driverStatus: update.driverStatus,
      vehicleStatus: 'Running', // Receiving location data means vehicle is running
      updatedAt: update.timestamp,
    );

    emit(VehicleDetailLoaded(
      vehicle: currentState.vehicle,
      track: currentState.track,
      graph: currentState.graph,
      liveLocation: updatedLiveLocation,
      tripLogs: currentState.tripLogs,
    ));
  }

  @override
  Future<void> close() {
    _wsSubscription?.cancel();
    // Unsubscribe from specific vehicle when leaving the page
    _webSocketService.unsubscribeFromVehicle();
    return super.close();
  }

  Future<void> loadVehicleDetail(int vehicleId) async {
    _currentVehicleId = vehicleId;
    emit(VehicleDetailLoading());

    // Subscribe to this specific vehicle's WebSocket updates
    // This reduces bandwidth by filtering on the server side
    _webSocketService.subscribeToVehicle(vehicleId);

    final detailResult = await _repository.getVehicleDetail(vehicleId);

    detailResult.fold(
      (failure) {
        emit(VehicleDetailError(failure.message));
      },
      (vehicle) {
        // IMMEDIATELY emit loaded state with static vehicle data
        // Dynamic data will be loaded asynchronously in the background
        emit(VehicleDetailLoaded(
          vehicle: vehicle,
          track: null,
          graph: null,
          liveLocation: null,
          tripLogs: const [],
        ));

        // Load dynamic data asynchronously in the background
        _loadDynamicData(vehicleId, vehicle);
      },
    );
  }

  /// Load dynamic data (track, graph, live location, trip logs) asynchronously
  /// This runs in the background after static vehicle data is displayed
  Future<void> _loadDynamicData(int vehicleId, VehicleDetailModel vehicle) async {
    if (state is! VehicleDetailLoaded) return;

    // Load all dynamic data in parallel for faster loading
    final results = await Future.wait([
      _repository.getVehicleTrack(vehicleId),
      _repository.getVehicleGraph(vehicleId),
      _repository.getVehicleLiveLocation(vehicleId),
      _repository.getTripLogs(vehicleId, limit: 20),
    ]);

    // Check if we're still on the same vehicle (user might have navigated away)
    if (_currentVehicleId != vehicleId || state is! VehicleDetailLoaded) return;

    VehicleTrackModel? track;
    VehicleGraphModel? graph;
    VehicleLiveLocation? liveLocation;
    List<TripLogEntry> tripLogs = [];

    results[0].fold(
      (failure) => null,
      (data) => track = data as VehicleTrackModel?,
    );

    results[1].fold(
      (failure) => null,
      (data) => graph = data as VehicleGraphModel?,
    );

    results[2].fold(
      (failure) => null,
      (data) => liveLocation = data as VehicleLiveLocation?,
    );

    results[3].fold(
      (failure) => null,
      (data) => tripLogs = data as List<TripLogEntry>,
    );

    // Emit updated state with all dynamic data
    emit(VehicleDetailLoaded(
      vehicle: vehicle,
      track: track,
      graph: graph,
      liveLocation: liveLocation,
      tripLogs: tripLogs,
    ));
  }

  Future<void> refreshLiveLocation(int vehicleId) async {
    if (state is VehicleDetailLoaded) {
      final currentState = state as VehicleDetailLoaded;
      final liveLocationResult = await _repository.getVehicleLiveLocation(vehicleId);

      liveLocationResult.fold(
        (failure) => null,
        (data) {
          emit(VehicleDetailLoaded(
            vehicle: currentState.vehicle,
            track: currentState.track,
            graph: currentState.graph,
            liveLocation: data,
            tripLogs: currentState.tripLogs,
          ));
        },
      );
    }
  }

  Future<void> refreshTripLogs(int vehicleId) async {
    if (state is VehicleDetailLoaded) {
      final currentState = state as VehicleDetailLoaded;
      final tripLogsResult = await _repository.getTripLogs(vehicleId, limit: 20);

      tripLogsResult.fold(
        (failure) => null,
        (data) {
          emit(VehicleDetailLoaded(
            vehicle: currentState.vehicle,
            track: currentState.track,
            graph: currentState.graph,
            liveLocation: currentState.liveLocation,
            tripLogs: data,
          ));
        },
      );
    }
  }
}
