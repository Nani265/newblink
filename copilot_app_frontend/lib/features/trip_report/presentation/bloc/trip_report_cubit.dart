import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/trip_report.dart';
import '../../domain/repositories/trip_report_repository.dart';

// States
abstract class TripReportState extends Equatable {
  const TripReportState();

  @override
  List<Object?> get props => [];
}

class TripReportInitial extends TripReportState {}

class TripReportLoading extends TripReportState {}

class TripReportLoaded extends TripReportState {
  final TripReport report;
  final int vehicleId;
  final String selectedDate;

  const TripReportLoaded({
    required this.report,
    required this.vehicleId,
    required this.selectedDate,
  });

  TripReportLoaded copyWith({
    TripReport? report,
    int? vehicleId,
    String? selectedDate,
  }) {
    return TripReportLoaded(
      report: report ?? this.report,
      vehicleId: vehicleId ?? this.vehicleId,
      selectedDate: selectedDate ?? this.selectedDate,
    );
  }

  @override
  List<Object?> get props => [report, vehicleId, selectedDate];
}

class TripReportError extends TripReportState {
  final String message;

  const TripReportError(this.message);

  @override
  List<Object?> get props => [message];
}

// Cubit
class TripReportCubit extends Cubit<TripReportState> {
  final TripReportRepository repository;
  int? _currentVehicleId;
  String _currentDate = '';

  TripReportCubit({required this.repository}) : super(TripReportInitial());

  Future<void> loadTripReport({
    required int vehicleId,
    String? date,
  }) async {
    _currentVehicleId = vehicleId;
    _currentDate = date ?? _formatDate(DateTime.now());
    
    emit(TripReportLoading());

    final result = await repository.getTripReport(
      vehicleId: vehicleId,
      date: date,
    );

    result.fold(
      (failure) => emit(TripReportError(failure.message)),
      (report) => emit(TripReportLoaded(
        report: report,
        vehicleId: vehicleId,
        selectedDate: _currentDate,
      )),
    );
  }

  Future<void> changeDate(String date) async {
    if (_currentVehicleId == null) return;
    
    _currentDate = date;
    emit(TripReportLoading());

    final result = await repository.getTripReportByDate(
      vehicleId: _currentVehicleId!,
      date: date,
    );

    result.fold(
      (failure) => emit(TripReportError(failure.message)),
      (report) => emit(TripReportLoaded(
        report: report,
        vehicleId: _currentVehicleId!,
        selectedDate: date,
      )),
    );
  }

  void refresh() {
    if (_currentVehicleId != null) {
      loadTripReport(vehicleId: _currentVehicleId!, date: _currentDate);
    }
  }

  String _formatDate(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }
}
