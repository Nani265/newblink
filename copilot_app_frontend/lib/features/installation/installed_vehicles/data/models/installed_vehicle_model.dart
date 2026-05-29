import '../../domain/entities/installed_vehicle.dart';

class InstalledVehicleModel {
  final int vehicleId;
  final String vehicleCode;
  final String plateNumber;
  final String deviceId;
  final String telemetryStatus;
  final bool dataVerified;
  final DateTime? installedAt;
  final DateTime? lastDataReceivedAt;

  const InstalledVehicleModel({
    required this.vehicleId,
    required this.vehicleCode,
    required this.plateNumber,
    required this.deviceId,
    required this.telemetryStatus,
    required this.dataVerified,
    required this.installedAt,
    required this.lastDataReceivedAt,
  });

  factory InstalledVehicleModel.fromJson(Map<String, dynamic> json) =>
      InstalledVehicleModel(
        vehicleId: json['vehicle_id'] as int,
        vehicleCode: (json['vehicle_code'] ?? '') as String,
        plateNumber: (json['plate_number'] ?? '') as String,
        deviceId: (json['device_id'] ?? '') as String,
        telemetryStatus: (json['telemetry_status'] ?? 'no_data') as String,
        // data_verified uses omitempty on the backend; absent key means false.
        dataVerified: (json['data_verified'] ?? false) as bool,
        installedAt: json['installed_at'] != null
            ? DateTime.tryParse(json['installed_at'] as String)
            : null,
        lastDataReceivedAt: json['last_data_received_at'] != null
            ? DateTime.tryParse(json['last_data_received_at'] as String)
            : null,
      );

  InstalledVehicle toEntity() => InstalledVehicle(
        vehicleId: vehicleId,
        vehicleCode: vehicleCode,
        plateNumber: plateNumber,
        deviceId: deviceId,
        telemetryStatus: telemetryStatusFromString(telemetryStatus),
        dataVerified: dataVerified,
        installedAt: installedAt,
        lastDataReceivedAt: lastDataReceivedAt,
      );
}
