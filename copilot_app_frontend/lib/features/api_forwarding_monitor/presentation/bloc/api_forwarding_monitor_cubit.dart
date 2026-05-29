import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/repositories/api_forwarding_monitor_repository.dart';
import 'api_forwarding_monitor_state.dart';

class ApiForwardingMonitorCubit extends Cubit<ApiForwardingMonitorState> {
  final ApiForwardingMonitorRepository repository;
  Timer? _refreshTimer;

  ApiForwardingMonitorCubit({required this.repository})
      : super(const ApiForwardingMonitorState());

  Future<void> loadData() async {
    emit(state.copyWith(status: ApiForwardingMonitorStatus.loading));

    final metricsResult = await repository.getForwardingMetrics();
    final configResult = await repository.getFleetOwnersConfig();

    metricsResult.fold(
      (failure) => emit(state.copyWith(
        status: ApiForwardingMonitorStatus.error,
        errorMessage: failure.message,
      )),
      (metrics) {
        configResult.fold(
          (failure) => emit(state.copyWith(
            status: ApiForwardingMonitorStatus.error,
            errorMessage: failure.message,
          )),
          (configs) => emit(state.copyWith(
            status: ApiForwardingMonitorStatus.loaded,
            metrics: metrics,
            fleetOwners: configs,
            lastUpdated: DateTime.now(),
          )),
        );
      },
    );
  }

  Future<void> refreshMetrics() async {
    final result = await repository.getForwardingMetrics();
    result.fold(
      (_) {},
      (metrics) => emit(state.copyWith(
        previousMetrics: state.metrics,
        metrics: metrics,
        lastUpdated: DateTime.now(),
      )),
    );
  }

  void startAutoRefresh({Duration interval = const Duration(seconds: 10)}) {
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(interval, (_) => refreshMetrics());
  }

  void stopAutoRefresh() {
    _refreshTimer?.cancel();
    _refreshTimer = null;
  }

  @override
  Future<void> close() {
    _refreshTimer?.cancel();
    return super.close();
  }
}
