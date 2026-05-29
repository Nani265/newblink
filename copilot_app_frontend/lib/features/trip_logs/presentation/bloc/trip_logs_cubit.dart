import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/trip_log.dart';
import '../../domain/repositories/trip_logs_repository.dart';

// States
abstract class TripLogsState extends Equatable {
  const TripLogsState();

  @override
  List<Object?> get props => [];
}

class TripLogsInitial extends TripLogsState {}

class TripLogsLoading extends TripLogsState {}

class TripLogsLoaded extends TripLogsState {
  final List<TripLog> trips;
  final List<TripLog> filteredTrips;
  final String dateFilter;
  final String searchQuery;
  final String sortBy;
  final String sortOrder;

  const TripLogsLoaded({
    required this.trips,
    required this.filteredTrips,
    required this.dateFilter,
    this.searchQuery = '',
    this.sortBy = 'start_time',
    this.sortOrder = 'desc',
  });

  TripLogsLoaded copyWith({
    List<TripLog>? trips,
    List<TripLog>? filteredTrips,
    String? dateFilter,
    String? searchQuery,
    String? sortBy,
    String? sortOrder,
  }) {
    return TripLogsLoaded(
      trips: trips ?? this.trips,
      filteredTrips: filteredTrips ?? this.filteredTrips,
      dateFilter: dateFilter ?? this.dateFilter,
      searchQuery: searchQuery ?? this.searchQuery,
      sortBy: sortBy ?? this.sortBy,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  @override
  List<Object?> get props =>
      [trips, filteredTrips, dateFilter, searchQuery, sortBy, sortOrder];
}

class TripLogsError extends TripLogsState {
  final String message;

  const TripLogsError(this.message);

  @override
  List<Object?> get props => [message];
}

// Cubit
class TripLogsCubit extends Cubit<TripLogsState> {
  final TripLogsRepository repository;

  TripLogsCubit({required this.repository}) : super(TripLogsInitial());

  String _currentDateFilter = 'week';
  String _currentSearchQuery = '';
  String? _currentStartDate;
  String? _currentEndDate;
  String _currentSortBy = 'start_time';
  String _currentSortOrder = 'desc';

  Future<void> loadTrips({
    String dateFilter = 'week',
    String? startDate,
    String? endDate,
  }) async {
    _currentDateFilter = dateFilter;
    _currentStartDate = startDate;
    _currentEndDate = endDate;
    emit(TripLogsLoading());

    final result = await repository.getTrips(
      dateFilter: dateFilter,
      startDate: startDate,
      endDate: endDate,
      limit: 100,
      search: _currentSearchQuery.isNotEmpty ? _currentSearchQuery : null,
      sortBy: _currentSortBy,
      sortOrder: _currentSortOrder,
    );

    result.fold(
      (failure) => emit(TripLogsError(failure.message)),
      (trips) => emit(TripLogsLoaded(
        trips: trips,
        filteredTrips: trips,
        dateFilter: dateFilter,
        searchQuery: _currentSearchQuery,
        sortBy: _currentSortBy,
        sortOrder: _currentSortOrder,
      )),
    );
  }

  void changeDateFilter(String dateFilter) {
    _currentStartDate = null;
    _currentEndDate = null;
    loadTrips(dateFilter: dateFilter);
  }

  void changeDateRange(String startDate, String endDate) {
    loadTrips(startDate: startDate, endDate: endDate);
  }

  void search(String query) {
    _currentSearchQuery = query.trim();
    final current = state;
    if (current is! TripLogsLoaded) return;

    // For empty queries, just clear filter locally
    if (_currentSearchQuery.isEmpty) {
      emit(current.copyWith(filteredTrips: current.trips, searchQuery: ''));
      return;
    }

    // Client-side filter for instant feedback
    final q = _currentSearchQuery.toLowerCase();
    final filtered = current.trips.where((trip) {
      return trip.vehicleName.toLowerCase().contains(q) ||
          trip.plateNumber.toLowerCase().contains(q) ||
          trip.tripUid.toLowerCase().contains(q) ||
          trip.id.toString().contains(q);
    }).toList();

    emit(current.copyWith(filteredTrips: filtered, searchQuery: query));
  }

  void changeSort(String sortBy) {
    if (_currentSortBy == sortBy) {
      // Toggle order if same field
      _currentSortOrder = _currentSortOrder == 'desc' ? 'asc' : 'desc';
    } else {
      _currentSortBy = sortBy;
      _currentSortOrder = 'desc';
    }
    _reloadWithCurrentParams();
  }

  void toggleSortOrder() {
    _currentSortOrder = _currentSortOrder == 'desc' ? 'asc' : 'desc';
    _reloadWithCurrentParams();
  }

  void _reloadWithCurrentParams() {
    if (_currentStartDate != null && _currentEndDate != null) {
      loadTrips(startDate: _currentStartDate, endDate: _currentEndDate);
    } else {
      loadTrips(dateFilter: _currentDateFilter);
    }
  }

  void refresh() {
    _reloadWithCurrentParams();
  }
}
