import 'package:equatable/equatable.dart';

import '../../data/models/vehicle_model.dart';

enum VehiclesStatus { 
  initial, 
  loading, 
  loaded, 
  error,
  createSuccess,
  updateSuccess,
  deleteSuccess,
  assignSuccess,
}

/// Vehicle status info from batch API
class VehicleStatusInfo {
  final int vehicleId;
  final String driverStatus;
  final String vehicleStatus;

  const VehicleStatusInfo({
    required this.vehicleId,
    required this.driverStatus,
    required this.vehicleStatus,
  });

  factory VehicleStatusInfo.fromJson(Map<String, dynamic> json) {
    return VehicleStatusInfo(
      vehicleId: json['vehicle_id'] ?? 0,
      driverStatus: json['driver_status'] ?? 'Idle',
      vehicleStatus: json['vehicle_status'] ?? 'Idle',
    );
  }

  bool get isRunning => vehicleStatus == 'Running';
}

class VehiclesState extends Equatable {
  final VehiclesStatus status;
  final List<VehicleModel> vehicles;
  final List<VehicleModel> filteredVehicles;
  final String searchQuery;
  final String? filterBy;
  final int currentPage;
  final int totalPages;
  final int itemsPerPage;
  final String? errorMessage;
  final Map<int, VehicleStatusInfo> vehicleStatuses; // Real-time status map

  const VehiclesState({
    this.status = VehiclesStatus.initial,
    this.vehicles = const [],
    this.filteredVehicles = const [],
    this.searchQuery = '',
    this.filterBy,
    this.currentPage = 1,
    this.totalPages = 1,
    this.itemsPerPage = 8,
    this.errorMessage,
    this.vehicleStatuses = const {},
  });

  int get totalVehicles => filteredVehicles.length;

  List<VehicleModel> get paginatedVehicles {
    final startIndex = (currentPage - 1) * itemsPerPage;
    final endIndex = startIndex + itemsPerPage;
    if (startIndex >= filteredVehicles.length) return [];
    return filteredVehicles.sublist(
      startIndex,
      endIndex > filteredVehicles.length ? filteredVehicles.length : endIndex,
    );
  }

  VehiclesState copyWith({
    VehiclesStatus? status,
    List<VehicleModel>? vehicles,
    List<VehicleModel>? filteredVehicles,
    String? searchQuery,
    String? filterBy,
    int? currentPage,
    int? totalPages,
    int? itemsPerPage,
    String? errorMessage,
    Map<int, VehicleStatusInfo>? vehicleStatuses,
  }) {
    return VehiclesState(
      status: status ?? this.status,
      vehicles: vehicles ?? this.vehicles,
      filteredVehicles: filteredVehicles ?? this.filteredVehicles,
      searchQuery: searchQuery ?? this.searchQuery,
      filterBy: filterBy ?? this.filterBy,
      currentPage: currentPage ?? this.currentPage,
      totalPages: totalPages ?? this.totalPages,
      itemsPerPage: itemsPerPage ?? this.itemsPerPage,
      errorMessage: errorMessage ?? this.errorMessage,
      vehicleStatuses: vehicleStatuses ?? this.vehicleStatuses,
    );
  }

  @override
  List<Object?> get props => [
        status,
        vehicles,
        filteredVehicles,
        searchQuery,
        filterBy,
        currentPage,
        totalPages,
        itemsPerPage,
        errorMessage,
        vehicleStatuses,
      ];
}
