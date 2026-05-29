import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/services/websocket_service.dart';
import '../../domain/entities/dashboard_stats.dart';
import '../../domain/repositories/dashboard_repository.dart';
import 'dashboard_state.dart';

class DashboardCubit extends Cubit<DashboardState> {
  final DashboardRepository repository;
  final WebSocketService webSocketService;
  StreamSubscription<VehicleUpdate>? _wsSubscription;
  Timer? _refreshTimer;
  bool _isFleetOwner = false;
  int? _ownerId;
  String _topVehicleDateFilter = 'month'; // 'week' or 'month'
  String _topDriverDateFilter = 'month'; // 'week' or 'month'
  String _fleetDetailsDateFilter = 'month'; // 'month', 'week', 'today'
  
  // Track last update time for each vehicle (for 2-minute rule)
  final Map<String, DateTime> _vehicleLastUpdate = {};
  
  String get fleetDetailsDateFilter => _fleetDetailsDateFilter;

  DashboardCubit({
    required this.repository,
    required this.webSocketService,
  }) : super(const DashboardState()) {
    _subscribeToWebSocket();
  }

  void _subscribeToWebSocket() {
    _wsSubscription = webSocketService.updates.listen(_onVehicleUpdate);
  }

  void _startPeriodicRefresh() {
    _refreshTimer?.cancel();
    // Refresh stats every 30 seconds to update running/idle counts based on 2-minute rule
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _refreshStats();
    });
  }

  void _refreshStats() {
    // Recalculate running/idle based on last update times
    final now = DateTime.now();
    final updatedLocations = state.vehicleLocations.map((loc) {
      final lastUpdate = _vehicleLastUpdate[loc.vehicleId];
      // Vehicle is running if we received data within last 2 minutes
      final isRunning = lastUpdate != null && 
          now.difference(lastUpdate).inMinutes < 2;
      
      return VehicleLocation(
        vehicleId: loc.vehicleId,
        vehicleName: loc.vehicleName,
        plateNumber: loc.plateNumber,
        latitude: loc.latitude,
        longitude: loc.longitude,
        speed: isRunning ? loc.speed : 0,
        isRunning: isRunning,
      );
    }).toList();

    final runningCount = updatedLocations.where((loc) => loc.isRunning).length;
    final idleCount = updatedLocations.length - runningCount;

    emit(state.copyWith(
      vehicleLocations: updatedLocations,
      stats: state.stats != null
          ? DashboardStats(
              totalVehicles: state.stats!.totalVehicles,
              runningVehicles: runningCount,
              idleVehicles: idleCount,
              totalKilometers: state.stats!.totalKilometers,
              averageSpeed: state.stats!.averageSpeed,
            )
          : null,
    ));
  }

  void _onVehicleUpdate(VehicleUpdate update) {
    if (state.status != DashboardStatus.loaded) return;

    // Only update location for "location" type updates with valid coordinates
    // Alert updates have (0,0) coordinates and should not overwrite valid locations
    final hasValidCoordinates = !(update.latitude == 0 && update.longitude == 0);
    final isLocationUpdate = update.type == 'location' && hasValidCoordinates;

    if (!isLocationUpdate) {
      // For image/alert updates, don't change running status or coordinates
      // Only location updates should affect running/idle status
      return;
    }

    // Filter by owner ID when viewing a specific fleet owner's dashboard
    // This prevents admin users from seeing vehicles from other fleet owners
    // when viewing a specific fleet owner's dashboard
    if (_ownerId != null && update.ownerId != _ownerId) {
      return;
    }

    // Track last update time for this vehicle
    _vehicleLastUpdate[update.vehicleId.toString()] = DateTime.now();

    // Update vehicle location in the list
    // Vehicle is running because we just received data from it
    final updatedLocations = state.vehicleLocations.map((loc) {
      if (loc.vehicleId == update.vehicleId.toString()) {
        return VehicleLocation(
          vehicleId: loc.vehicleId,
          vehicleName: update.vehicleName.isNotEmpty ? update.vehicleName : loc.vehicleName,
          plateNumber: update.plateNumber.isNotEmpty ? update.plateNumber : loc.plateNumber,
          latitude: update.latitude,
          longitude: update.longitude,
          speed: update.speed,
          isRunning: true, // Receiving data = vehicle is running
        );
      }
      return loc;
    }).toList();

    // Check if vehicle exists, if not add it
    final vehicleExists = updatedLocations.any(
      (loc) => loc.vehicleId == update.vehicleId.toString(),
    );

    if (!vehicleExists) {
      updatedLocations.add(VehicleLocation(
        vehicleId: update.vehicleId.toString(),
        vehicleName: update.vehicleName,
        plateNumber: update.plateNumber,
        latitude: update.latitude,
        longitude: update.longitude,
        speed: update.speed,
        isRunning: true, // Receiving data = vehicle is running
      ));
    }

    // Update running/idle counts
    final runningCount = updatedLocations.where((loc) => loc.isRunning).length;
    final idleCount = updatedLocations.length - runningCount;

    emit(state.copyWith(
      vehicleLocations: updatedLocations,
      stats: state.stats != null
          ? DashboardStats(
              totalVehicles: state.stats!.totalVehicles,
              runningVehicles: runningCount,
              idleVehicles: idleCount,
              totalKilometers: state.stats!.totalKilometers,
              averageSpeed: state.stats!.averageSpeed,
            )
          : null,
    ));
  }

  @override
  Future<void> close() {
    _wsSubscription?.cancel();
    _refreshTimer?.cancel();
    return super.close();
  }

  Future<void> loadDashboardData() async {
    _isFleetOwner = false;
    _ownerId = null;
    emit(state.copyWith(status: DashboardStatus.loading));

    final result = await repository.getAdminDashboard(dateFilter: _topVehicleDateFilter);

    result.fold(
      (failure) => emit(state.copyWith(
        status: DashboardStatus.error,
        errorMessage: failure.message,
      )),
      (data) {
        // Initialize last update times for vehicles that are running
        _initializeVehicleUpdateTimes(data.vehicleLocations);
        
        emit(state.copyWith(
          status: DashboardStatus.loaded,
          stats: data.stats,
          apsAlerts: data.apsAlerts,
          topVehicle: data.topVehicle,
          topDriver: data.topDriver,
          vehicleLocations: data.vehicleLocations,
        ));
        
        // Start periodic refresh for running/idle status
        _startPeriodicRefresh();
      },
    );
  }

  Future<void> loadFleetDashboardData() async {
    _isFleetOwner = true;
    _ownerId = null;
    emit(state.copyWith(status: DashboardStatus.loading));

    final result = await repository.getFleetDashboard(dateFilter: _topVehicleDateFilter);

    result.fold(
      (failure) => emit(state.copyWith(
        status: DashboardStatus.error,
        errorMessage: failure.message,
      )),
      (data) {
        // Initialize last update times for vehicles that are running
        _initializeVehicleUpdateTimes(data.vehicleLocations);
        
        emit(state.copyWith(
          status: DashboardStatus.loaded,
          stats: data.stats,
          apsAlerts: data.apsAlerts,
          topVehicle: data.topVehicle,
          topDriver: data.topDriver,
          vehicleLocations: data.vehicleLocations,
        ));
        
        // Start periodic refresh for running/idle status
        _startPeriodicRefresh();
      },
    );
  }

  /// Load dashboard data for a specific fleet owner (admin viewing fleet detail)
  Future<void> loadFleetOwnerDashboard(int ownerId) async {
    _isFleetOwner = false;
    _ownerId = ownerId;
    emit(state.copyWith(status: DashboardStatus.loading));

    final result = await repository.getAdminDashboard(ownerId: ownerId, dateFilter: _topVehicleDateFilter);

    result.fold(
      (failure) => emit(state.copyWith(
        status: DashboardStatus.error,
        errorMessage: failure.message,
      )),
      (data) {
        // Initialize last update times for vehicles that are running
        _initializeVehicleUpdateTimes(data.vehicleLocations);
        
        emit(state.copyWith(
          status: DashboardStatus.loaded,
          stats: data.stats,
          apsAlerts: data.apsAlerts,
          topVehicle: data.topVehicle,
          topDriver: data.topDriver,
          vehicleLocations: data.vehicleLocations,
        ));
        
        // Start periodic refresh for running/idle status
        _startPeriodicRefresh();
      },
    );
  }

  /// Change the date filter for top vehicle and update only top vehicle data
  Future<void> changeTopVehicleDateFilter(String dateFilter) async {
    if (_topVehicleDateFilter == dateFilter) return;
    _topVehicleDateFilter = dateFilter;
    
    // Show loading state for top vehicle
    emit(state.copyWith(
      isTopVehicleLoading: true,
      topVehicleDateFilter: dateFilter,
    ));
    
    // Fetch new top vehicle only
    final result = _isFleetOwner
        ? await repository.getFleetDashboard(dateFilter: dateFilter)
        : await repository.getAdminDashboard(ownerId: _ownerId, dateFilter: dateFilter);

    result.fold(
      (failure) {
        emit(state.copyWith(isTopVehicleLoading: false));
      },
      (data) {
        emit(state.copyWith(
          topVehicle: data.topVehicle,
          isTopVehicleLoading: false,
        ));
      },
    );
  }

  /// Change the date filter for top driver and update only top driver data
  Future<void> changeTopDriverDateFilter(String dateFilter) async {
    if (_topDriverDateFilter == dateFilter) return;
    _topDriverDateFilter = dateFilter;
    
    // Show loading state for top driver
    emit(state.copyWith(
      isTopDriverLoading: true,
      topDriverDateFilter: dateFilter,
    ));
    
    // Fetch new top driver only
    final result = _isFleetOwner
        ? await repository.getFleetDashboard(dateFilter: dateFilter)
        : await repository.getAdminDashboard(ownerId: _ownerId, dateFilter: dateFilter);

    result.fold(
      (failure) {
        emit(state.copyWith(isTopDriverLoading: false));
      },
      (data) {
        emit(state.copyWith(
          topDriver: data.topDriver,
          isTopDriverLoading: false,
        ));
      },
    );
  }

  /// Change the date filter for fleet details stats and update only stats
  Future<void> changeFleetDetailsDateFilter(String dateFilter) async {
    // Convert UI filter to API filter
    String apiFilter;
    switch (dateFilter) {
      case 'This Month':
        apiFilter = 'month';
        break;
      case 'This Week':
        apiFilter = 'week';
        break;
      case 'Today':
        apiFilter = 'today';
        break;
      default:
        apiFilter = 'month';
    }
    
    if (_fleetDetailsDateFilter == apiFilter) return;
    _fleetDetailsDateFilter = apiFilter;
    
    // Fetch new stats only without reloading entire dashboard
    final result = _isFleetOwner
        ? await repository.getFleetDashboard(dateFilter: apiFilter)
        : await repository.getAdminDashboard(ownerId: _ownerId, dateFilter: apiFilter);

    result.fold(
      (failure) {
        // Silently fail - don't show error for stats refresh
      },
      (data) {
        // Only update stats, keep everything else the same
        emit(state.copyWith(
          stats: data.stats,
        ));
      },
    );
  }

  /// Initialize last update times for vehicles based on their running status from API
  void _initializeVehicleUpdateTimes(List<VehicleLocation> locations) {
    _vehicleLastUpdate.clear();
    final now = DateTime.now();
    for (final loc in locations) {
      if (loc.isRunning) {
        // If vehicle is running according to API, assume it was updated recently
        _vehicleLastUpdate[loc.vehicleId] = now;
      }
    }
  }
}
