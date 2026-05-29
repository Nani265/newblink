import 'package:equatable/equatable.dart';

import '../../data/models/driver_model.dart';

enum DriversStatus { 
  initial, 
  loading, 
  loaded, 
  error,
  createSuccess,
  updateSuccess,
  deleteSuccess,
  transferSuccess,
}

class DriversState extends Equatable {
  final DriversStatus status;
  final List<DriverModel> drivers;
  final List<DriverModel> filteredDrivers;
  final String searchQuery;
  final String? filterBy;
  final int currentPage;
  final int totalPages;
  final int itemsPerPage;
  final String? errorMessage;
  final Map<int, String> driverStatuses; // Real-time status map (driverId -> status)

  const DriversState({
    this.status = DriversStatus.initial,
    this.drivers = const [],
    this.filteredDrivers = const [],
    this.searchQuery = '',
    this.filterBy,
    this.currentPage = 1,
    this.totalPages = 1,
    this.itemsPerPage = 8,
    this.errorMessage,
    this.driverStatuses = const {},
  });

  int get totalDrivers => filteredDrivers.length;

  List<DriverModel> get paginatedDrivers {
    final startIndex = (currentPage - 1) * itemsPerPage;
    final endIndex = startIndex + itemsPerPage;
    if (startIndex >= filteredDrivers.length) return [];
    return filteredDrivers.sublist(
      startIndex,
      endIndex > filteredDrivers.length ? filteredDrivers.length : endIndex,
    );
  }

  DriversState copyWith({
    DriversStatus? status,
    List<DriverModel>? drivers,
    List<DriverModel>? filteredDrivers,
    String? searchQuery,
    String? filterBy,
    int? currentPage,
    int? totalPages,
    int? itemsPerPage,
    String? errorMessage,
    Map<int, String>? driverStatuses,
  }) {
    return DriversState(
      status: status ?? this.status,
      drivers: drivers ?? this.drivers,
      filteredDrivers: filteredDrivers ?? this.filteredDrivers,
      searchQuery: searchQuery ?? this.searchQuery,
      filterBy: filterBy ?? this.filterBy,
      currentPage: currentPage ?? this.currentPage,
      totalPages: totalPages ?? this.totalPages,
      itemsPerPage: itemsPerPage ?? this.itemsPerPage,
      errorMessage: errorMessage ?? this.errorMessage,
      driverStatuses: driverStatuses ?? this.driverStatuses,
    );
  }

  @override
  List<Object?> get props => [
        status,
        drivers,
        filteredDrivers,
        searchQuery,
        filterBy,
        currentPage,
        totalPages,
        itemsPerPage,
        errorMessage,
        driverStatuses,
      ];
}
