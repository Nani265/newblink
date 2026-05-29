import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';

import '../../data/models/driver_detail_model.dart';
import '../../domain/repositories/driver_repository.dart';

// States
abstract class DriverDetailState extends Equatable {
  const DriverDetailState();

  @override
  List<Object?> get props => [];
}

class DriverDetailInitial extends DriverDetailState {}

class DriverDetailLoading extends DriverDetailState {}

class DriverDetailLoaded extends DriverDetailState {
  final DriverDetailModel driver;
  final DriverPerformanceModel? performance;
  final DriverLiveStatus? liveStatus;

  const DriverDetailLoaded({
    required this.driver,
    this.performance,
    this.liveStatus,
  });

  @override
  List<Object?> get props => [driver, performance, liveStatus];
}

class DriverDetailError extends DriverDetailState {
  final String message;

  const DriverDetailError(this.message);

  @override
  List<Object?> get props => [message];
}

// Cubit
class DriverDetailCubit extends Cubit<DriverDetailState> {
  final DriverRepository _repository;
  Timer? _refreshTimer;
  int? _currentDriverId;

  DriverDetailCubit(this._repository) : super(DriverDetailInitial());

  @override
  Future<void> close() {
    _refreshTimer?.cancel();
    return super.close();
  }

  Future<void> loadDriverDetail(int driverId) async {
    _currentDriverId = driverId;
    emit(DriverDetailLoading());

    final detailResult = await _repository.getDriverDetail(driverId);

    await detailResult.fold(
      (failure) async {
        emit(DriverDetailError(failure.message));
      },
      (driver) async {
        // Also fetch live status
        final liveStatusResult = await _repository.getDriverLiveStatus(driverId);
        DriverLiveStatus? liveStatus;
        liveStatusResult.fold(
          (failure) => null,
          (status) => liveStatus = status,
        );

        emit(DriverDetailLoaded(
          driver: driver,
          performance: null,
          liveStatus: liveStatus,
        ));

        // Start periodic refresh for live status (every 10 seconds)
        _startLiveStatusRefresh(driverId);
      },
    );
  }

  void _startLiveStatusRefresh(int driverId) {
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      refreshLiveStatus(driverId);
    });
  }

  Future<void> refreshLiveStatus(int driverId) async {
    if (state is! DriverDetailLoaded) return;

    final currentState = state as DriverDetailLoaded;
    final liveStatusResult = await _repository.getDriverLiveStatus(driverId);

    liveStatusResult.fold(
      (failure) => null,
      (status) {
        emit(DriverDetailLoaded(
          driver: currentState.driver,
          performance: currentState.performance,
          liveStatus: status,
        ));
      },
    );
  }
}
