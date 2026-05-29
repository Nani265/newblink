import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';

import '../../domain/entities/driver_trip_report.dart';
import '../../domain/repositories/driver_trip_report_repository.dart';

// States
abstract class DriverTripReportState extends Equatable {
  const DriverTripReportState();

  @override
  List<Object?> get props => [];
}

class DriverTripReportInitial extends DriverTripReportState {}

class DriverTripReportLoading extends DriverTripReportState {}

class DriverTripReportLoaded extends DriverTripReportState {
  final DriverTripReport report;
  final int driverId;
  final String selectedDate;

  const DriverTripReportLoaded({
    required this.report,
    required this.driverId,
    required this.selectedDate,
  });

  @override
  List<Object?> get props => [report, driverId, selectedDate];
}

class DriverTripReportError extends DriverTripReportState {
  final String message;

  const DriverTripReportError(this.message);

  @override
  List<Object?> get props => [message];
}

// Cubit
class DriverTripReportCubit extends Cubit<DriverTripReportState> {
  final DriverTripReportRepository repository;
  int? _currentDriverId;
  String _currentDate = '';

  DriverTripReportCubit({required this.repository}) : super(DriverTripReportInitial());

  Future<void> loadDriverTripReport({
    required int driverId,
    String? date,
  }) async {
    _currentDriverId = driverId;
    _currentDate = date ?? _formatDate(DateTime.now());
    
    emit(DriverTripReportLoading());

    final result = await repository.getDriverTripReport(
      driverId: driverId,
      date: date,
    );

    result.fold(
      (failure) => emit(DriverTripReportError(failure.message)),
      (report) => emit(DriverTripReportLoaded(
        report: report,
        driverId: driverId,
        selectedDate: _currentDate,
      )),
    );
  }

  Future<void> changeDate(String date) async {
    if (_currentDriverId == null) return;
    
    _currentDate = date;
    emit(DriverTripReportLoading());

    final result = await repository.getDriverTripReportByDate(
      driverId: _currentDriverId!,
      date: date,
    );

    result.fold(
      (failure) => emit(DriverTripReportError(failure.message)),
      (report) => emit(DriverTripReportLoaded(
        report: report,
        driverId: _currentDriverId!,
        selectedDate: date,
      )),
    );
  }

  void refresh() {
    if (_currentDriverId != null) {
      loadDriverTripReport(driverId: _currentDriverId!, date: _currentDate);
    }
  }

  String _formatDate(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }
}
