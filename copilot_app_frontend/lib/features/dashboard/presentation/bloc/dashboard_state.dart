import 'package:equatable/equatable.dart';

import '../../domain/entities/dashboard_stats.dart';

enum DashboardStatus { initial, loading, loaded, error }

class DashboardState extends Equatable {
  final DashboardStatus status;
  final DashboardStats? stats;
  final ApsAlerts? apsAlerts;
  final TopPerformingVehicle? topVehicle;
  final TopPerformingDriver? topDriver;
  final List<VehicleLocation> vehicleLocations;
  final String? errorMessage;
  final String topVehicleDateFilter;
  final String topDriverDateFilter;
  final bool isTopVehicleLoading;
  final bool isTopDriverLoading;

  const DashboardState({
    this.status = DashboardStatus.initial,
    this.stats,
    this.apsAlerts,
    this.topVehicle,
    this.topDriver,
    this.vehicleLocations = const [],
    this.errorMessage,
    this.topVehicleDateFilter = 'month',
    this.topDriverDateFilter = 'month',
    this.isTopVehicleLoading = false,
    this.isTopDriverLoading = false,
  });

  DashboardState copyWith({
    DashboardStatus? status,
    DashboardStats? stats,
    ApsAlerts? apsAlerts,
    TopPerformingVehicle? topVehicle,
    TopPerformingDriver? topDriver,
    List<VehicleLocation>? vehicleLocations,
    String? errorMessage,
    String? topVehicleDateFilter,
    String? topDriverDateFilter,
    bool? isTopVehicleLoading,
    bool? isTopDriverLoading,
  }) {
    return DashboardState(
      status: status ?? this.status,
      stats: stats ?? this.stats,
      apsAlerts: apsAlerts ?? this.apsAlerts,
      topVehicle: topVehicle ?? this.topVehicle,
      topDriver: topDriver ?? this.topDriver,
      vehicleLocations: vehicleLocations ?? this.vehicleLocations,
      errorMessage: errorMessage ?? this.errorMessage,
      topVehicleDateFilter: topVehicleDateFilter ?? this.topVehicleDateFilter,
      topDriverDateFilter: topDriverDateFilter ?? this.topDriverDateFilter,
      isTopVehicleLoading: isTopVehicleLoading ?? this.isTopVehicleLoading,
      isTopDriverLoading: isTopDriverLoading ?? this.isTopDriverLoading,
    );
  }

  @override
  List<Object?> get props => [
        status,
        stats,
        apsAlerts,
        topVehicle,
        topDriver,
        vehicleLocations,
        errorMessage,
        topVehicleDateFilter,
        topDriverDateFilter,
        isTopVehicleLoading,
        isTopDriverLoading,
      ];
}
