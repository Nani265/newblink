import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/aps_stats.dart';
import '../../domain/repositories/aps_stats_repository.dart';

// States
abstract class ApsStatsState extends Equatable {
  const ApsStatsState();

  @override
  List<Object?> get props => [];
}

class ApsStatsInitial extends ApsStatsState {}

class ApsStatsLoading extends ApsStatsState {}

class ApsStatsLoaded extends ApsStatsState {
  final ApsStats stats;
  final String dateFilter;
  final int? vehicleId;
  final String? searchQuery;
  
  // Per-chart data with their own filters
  final ApsStats? alertsData;
  final String alertsFilter;
  final ApsStats? riskData;
  final String riskFilter;
  final ApsStats? criticalEventsData;
  final String criticalEventsFilter;
  final ApsStats? speedData;
  final String speedFilter;

  const ApsStatsLoaded({
    required this.stats,
    required this.dateFilter,
    this.vehicleId,
    this.searchQuery,
    this.alertsData,
    this.alertsFilter = 'today',
    this.riskData,
    this.riskFilter = 'today',
    this.criticalEventsData,
    this.criticalEventsFilter = 'today',
    this.speedData,
    this.speedFilter = 'today',
  });

  ApsStatsLoaded copyWith({
    ApsStats? stats,
    String? dateFilter,
    int? vehicleId,
    String? searchQuery,
    ApsStats? alertsData,
    String? alertsFilter,
    ApsStats? riskData,
    String? riskFilter,
    ApsStats? criticalEventsData,
    String? criticalEventsFilter,
    ApsStats? speedData,
    String? speedFilter,
  }) {
    return ApsStatsLoaded(
      stats: stats ?? this.stats,
      dateFilter: dateFilter ?? this.dateFilter,
      vehicleId: vehicleId ?? this.vehicleId,
      searchQuery: searchQuery ?? this.searchQuery,
      alertsData: alertsData ?? this.alertsData,
      alertsFilter: alertsFilter ?? this.alertsFilter,
      riskData: riskData ?? this.riskData,
      riskFilter: riskFilter ?? this.riskFilter,
      criticalEventsData: criticalEventsData ?? this.criticalEventsData,
      criticalEventsFilter: criticalEventsFilter ?? this.criticalEventsFilter,
      speedData: speedData ?? this.speedData,
      speedFilter: speedFilter ?? this.speedFilter,
    );
  }

  @override
  List<Object?> get props => [
    stats, dateFilter, vehicleId, searchQuery,
    alertsData, alertsFilter, riskData, riskFilter,
    criticalEventsData, criticalEventsFilter, speedData, speedFilter,
  ];
}

class ApsStatsError extends ApsStatsState {
  final String message;

  const ApsStatsError(this.message);

  @override
  List<Object?> get props => [message];
}

// Cubit
class ApsStatsCubit extends Cubit<ApsStatsState> {
  final ApsStatsRepository repository;
  String _currentDateFilter = 'today';
  int? _currentVehicleId;
  String? _currentSearchQuery;

  ApsStatsCubit({required this.repository}) : super(ApsStatsInitial());

  Future<void> loadApsStats({
    String dateFilter = 'today',
    String? startDate,
    String? endDate,
    int? vehicleId,
  }) async {
    _currentDateFilter = dateFilter;
    _currentVehicleId = vehicleId;
    emit(ApsStatsLoading());

    final result = await repository.getApsStats(
      dateFilter: dateFilter,
      startDate: startDate,
      endDate: endDate,
      vehicleId: vehicleId,
    );

    result.fold(
      (failure) => emit(ApsStatsError(failure.message)),
      (stats) => emit(ApsStatsLoaded(
        stats: stats,
        dateFilter: dateFilter,
        vehicleId: vehicleId,
        searchQuery: _currentSearchQuery,
        alertsData: stats,
        alertsFilter: dateFilter,
        riskData: stats,
        riskFilter: dateFilter,
        criticalEventsData: stats,
        criticalEventsFilter: dateFilter,
        speedData: stats,
        speedFilter: dateFilter,
      )),
    );
  }

  void changeDateFilter(String dateFilter) {
    loadApsStats(dateFilter: dateFilter, vehicleId: _currentVehicleId);
  }

  void changeDateRange(String startDate, String endDate) {
    loadApsStats(startDate: startDate, endDate: endDate, vehicleId: _currentVehicleId);
  }

  void searchVehicle(String? query, {int? vehicleId}) {
    _currentSearchQuery = query;
    _currentVehicleId = vehicleId;
    loadApsStats(dateFilter: _currentDateFilter, vehicleId: vehicleId);
  }

  void clearVehicleFilter() {
    _currentSearchQuery = null;
    _currentVehicleId = null;
    loadApsStats(dateFilter: _currentDateFilter);
  }

  // Per-chart filter methods
  Future<void> changeAlertsFilter(String filter) async {
    final currentState = state;
    if (currentState is! ApsStatsLoaded) return;

    final result = await repository.getApsStats(
      dateFilter: filter,
      vehicleId: _currentVehicleId,
    );

    result.fold(
      (failure) => null, // Keep current data on error
      (stats) => emit(currentState.copyWith(
        alertsData: stats,
        alertsFilter: filter,
      )),
    );
  }

  Future<void> changeRiskFilter(String filter) async {
    final currentState = state;
    if (currentState is! ApsStatsLoaded) return;

    final result = await repository.getApsStats(
      dateFilter: filter,
      vehicleId: _currentVehicleId,
    );

    result.fold(
      (failure) => null,
      (stats) => emit(currentState.copyWith(
        riskData: stats,
        riskFilter: filter,
      )),
    );
  }

  Future<void> changeCriticalEventsFilter(String filter) async {
    final currentState = state;
    if (currentState is! ApsStatsLoaded) return;

    final result = await repository.getApsStats(
      dateFilter: filter,
      vehicleId: _currentVehicleId,
    );

    result.fold(
      (failure) => null,
      (stats) => emit(currentState.copyWith(
        criticalEventsData: stats,
        criticalEventsFilter: filter,
      )),
    );
  }

  Future<void> changeSpeedFilter(String filter) async {
    final currentState = state;
    if (currentState is! ApsStatsLoaded) return;

    final result = await repository.getApsStats(
      dateFilter: filter,
      vehicleId: _currentVehicleId,
    );

    result.fold(
      (failure) => null,
      (stats) => emit(currentState.copyWith(
        speedData: stats,
        speedFilter: filter,
      )),
    );
  }
}
