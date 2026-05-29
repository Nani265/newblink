import 'package:equatable/equatable.dart';

class DashboardStats extends Equatable {
  final int totalVehicles;
  final int runningVehicles;
  final int idleVehicles;
  final int totalKilometers;
  final int averageSpeed;

  const DashboardStats({
    required this.totalVehicles,
    required this.runningVehicles,
    required this.idleVehicles,
    required this.totalKilometers,
    required this.averageSpeed,
  });

  @override
  List<Object?> get props => [
        totalVehicles,
        runningVehicles,
        idleVehicles,
        totalKilometers,
        averageSpeed,
      ];
}

class ApsAlerts extends Equatable {
  final int totalEvents;
  final int fatigueEvents;
  final int sleepEvents;
  final int overspeedEvents;
  final int distractionEvents;
  final int noFaceEvents;

  const ApsAlerts({
    required this.totalEvents,
    required this.fatigueEvents,
    this.sleepEvents = 0,
    required this.overspeedEvents,
    required this.distractionEvents,
    required this.noFaceEvents,
  });

  @override
  List<Object?> get props => [
        totalEvents,
        fatigueEvents,
        sleepEvents,
        overspeedEvents,
        distractionEvents,
        noFaceEvents,
      ];
}

class TopPerformingVehicle extends Equatable {
  final String vehicleId;
  final String vehicleNumber;
  final double apsScore;
  final int totalKilometersDriven;
  final String? imageUrl;

  const TopPerformingVehicle({
    required this.vehicleId,
    required this.vehicleNumber,
    required this.apsScore,
    required this.totalKilometersDriven,
    this.imageUrl,
  });

  @override
  List<Object?> get props => [
        vehicleId,
        vehicleNumber,
        apsScore,
        totalKilometersDriven,
        imageUrl,
      ];
}

class TopPerformingDriver extends Equatable {
  final String driverId;
  final String driverLicenseNumber;
  final double apsScore;
  final int totalKilometersDriven;
  final String? imageUrl;

  const TopPerformingDriver({
    required this.driverId,
    required this.driverLicenseNumber,
    required this.apsScore,
    required this.totalKilometersDriven,
    this.imageUrl,
  });

  @override
  List<Object?> get props => [
        driverId,
        driverLicenseNumber,
        apsScore,
        totalKilometersDriven,
        imageUrl,
      ];
}

class VehicleLocation extends Equatable {
  final String vehicleId;
  final String vehicleName;
  final String plateNumber;
  final double latitude;
  final double longitude;
  final double speed;
  final bool isRunning;

  const VehicleLocation({
    required this.vehicleId,
    required this.vehicleName,
    required this.plateNumber,
    required this.latitude,
    required this.longitude,
    required this.speed,
    required this.isRunning,
  });

  @override
  List<Object?> get props => [vehicleId, vehicleName, plateNumber, latitude, longitude, speed, isRunning];
}
