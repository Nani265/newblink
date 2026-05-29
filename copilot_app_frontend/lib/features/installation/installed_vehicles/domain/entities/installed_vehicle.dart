import 'package:equatable/equatable.dart';

enum TelemetryStatus { running, idle, noData }

TelemetryStatus telemetryStatusFromString(String? raw) {
  switch (raw) {
    case 'running':
      return TelemetryStatus.running;
    case 'idle':
      return TelemetryStatus.idle;
    case 'no_data':
    default:
      return TelemetryStatus.noData;
  }
}

class InstalledVehicle extends Equatable {
  final int vehicleId;
  final String vehicleCode;
  final String plateNumber;
  final String deviceId;
  final TelemetryStatus telemetryStatus;
  final bool dataVerified;
  final DateTime? installedAt;
  final DateTime? lastDataReceivedAt;

  const InstalledVehicle({
    required this.vehicleId,
    required this.vehicleCode,
    required this.plateNumber,
    required this.deviceId,
    required this.telemetryStatus,
    required this.dataVerified,
    required this.installedAt,
    required this.lastDataReceivedAt,
  });

  InstalledVehicle copyWith({
    TelemetryStatus? telemetryStatus,
    bool? dataVerified,
    DateTime? lastDataReceivedAt,
  }) =>
      InstalledVehicle(
        vehicleId: vehicleId,
        vehicleCode: vehicleCode,
        plateNumber: plateNumber,
        deviceId: deviceId,
        telemetryStatus: telemetryStatus ?? this.telemetryStatus,
        dataVerified: dataVerified ?? this.dataVerified,
        installedAt: installedAt,
        lastDataReceivedAt: lastDataReceivedAt ?? this.lastDataReceivedAt,
      );

  @override
  List<Object?> get props => [
        vehicleId,
        vehicleCode,
        plateNumber,
        deviceId,
        telemetryStatus,
        dataVerified,
        installedAt,
        lastDataReceivedAt,
      ];
}

class InstalledVehiclesPage extends Equatable {
  final List<InstalledVehicle> items;
  final int page;
  final int limit;
  final int total;

  const InstalledVehiclesPage({
    required this.items,
    required this.page,
    required this.limit,
    required this.total,
  });

  @override
  List<Object?> get props => [items, page, limit, total];
}
