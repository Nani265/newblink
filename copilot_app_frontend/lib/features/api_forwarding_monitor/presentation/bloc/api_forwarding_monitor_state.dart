import 'package:equatable/equatable.dart';

import '../../domain/entities/forwarding_metrics.dart';

enum ApiForwardingMonitorStatus { initial, loading, loaded, error }

class ApiForwardingMonitorState extends Equatable {
  final ApiForwardingMonitorStatus status;
  final ForwardingMetrics? metrics;
  final ForwardingMetrics? previousMetrics;
  final List<FleetOwnerForwardingConfig> fleetOwners;
  final String? errorMessage;
  final DateTime? lastUpdated;

  const ApiForwardingMonitorState({
    this.status = ApiForwardingMonitorStatus.initial,
    this.metrics,
    this.previousMetrics,
    this.fleetOwners = const [],
    this.errorMessage,
    this.lastUpdated,
  });

  ApiForwardingMonitorState copyWith({
    ApiForwardingMonitorStatus? status,
    ForwardingMetrics? metrics,
    ForwardingMetrics? previousMetrics,
    List<FleetOwnerForwardingConfig>? fleetOwners,
    String? errorMessage,
    DateTime? lastUpdated,
  }) {
    return ApiForwardingMonitorState(
      status: status ?? this.status,
      metrics: metrics ?? this.metrics,
      previousMetrics: previousMetrics ?? this.previousMetrics,
      fleetOwners: fleetOwners ?? this.fleetOwners,
      errorMessage: errorMessage ?? this.errorMessage,
      lastUpdated: lastUpdated ?? this.lastUpdated,
    );
  }

  @override
  List<Object?> get props =>
      [status, metrics, previousMetrics, fleetOwners, errorMessage, lastUpdated];
}
