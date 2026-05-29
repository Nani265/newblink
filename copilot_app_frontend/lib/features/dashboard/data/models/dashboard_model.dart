import '../../domain/entities/dashboard_stats.dart';

class DashboardModel {
  final DashboardStatsModel? stats;
  final ApsAlertsModel? apsAlerts;
  final TopPerformingVehicleModel? topVehicle;
  final TopPerformingDriverModel? topDriver;
  final List<VehicleLocationModel> vehicleLocations;

  DashboardModel({
    this.stats,
    this.apsAlerts,
    this.topVehicle,
    this.topDriver,
    this.vehicleLocations = const [],
  });

  factory DashboardModel.fromJson(Map<String, dynamic> json) {
    return DashboardModel(
      stats: json['stats'] != null
          ? DashboardStatsModel.fromJson(json['stats'])
          : null,
      apsAlerts: json['aps_alerts'] != null
          ? ApsAlertsModel.fromJson(json['aps_alerts'])
          : null,
      topVehicle: json['top_vehicle'] != null
          ? TopPerformingVehicleModel.fromJson(json['top_vehicle'])
          : null,
      topDriver: json['top_driver'] != null
          ? TopPerformingDriverModel.fromJson(json['top_driver'])
          : null,
      vehicleLocations: json['vehicle_locations'] != null
          ? (json['vehicle_locations'] as List)
              .map((e) => VehicleLocationModel.fromJson(e))
              .toList()
          : [],
    );
  }

  DashboardStats? toStatsEntity() => stats?.toEntity();
  ApsAlerts? toApsAlertsEntity() => apsAlerts?.toEntity();
  TopPerformingVehicle? toTopVehicleEntity() => topVehicle?.toEntity();
  TopPerformingDriver? toTopDriverEntity() => topDriver?.toEntity();
  List<VehicleLocation> toVehicleLocationsEntity() =>
      vehicleLocations.map((e) => e.toEntity()).toList();
}

class DashboardStatsModel {
  final int totalVehicles;
  final int runningVehicles;
  final int idleVehicles;
  final int totalKilometers;
  final int averageSpeed;

  DashboardStatsModel({
    required this.totalVehicles,
    required this.runningVehicles,
    required this.idleVehicles,
    required this.totalKilometers,
    required this.averageSpeed,
  });

  factory DashboardStatsModel.fromJson(Map<String, dynamic> json) {
    return DashboardStatsModel(
      totalVehicles: json['total_vehicles'] ?? 0,
      runningVehicles: json['running_vehicles'] ?? 0,
      idleVehicles: json['idle_vehicles'] ?? 0,
      totalKilometers: json['total_kilometers'] ?? 0,
      averageSpeed: json['average_speed'] ?? 0,
    );
  }

  DashboardStats toEntity() => DashboardStats(
        totalVehicles: totalVehicles,
        runningVehicles: runningVehicles,
        idleVehicles: idleVehicles,
        totalKilometers: totalKilometers,
        averageSpeed: averageSpeed,
      );
}

class ApsAlertsModel {
  final int totalEvents;
  final int fatigueEvents;
  final int sleepEvents;
  final int overspeedEvents;
  final int distractionEvents;
  final int noFaceEvents;

  ApsAlertsModel({
    required this.totalEvents,
    required this.fatigueEvents,
    this.sleepEvents = 0,
    required this.overspeedEvents,
    required this.distractionEvents,
    required this.noFaceEvents,
  });

  factory ApsAlertsModel.fromJson(Map<String, dynamic> json) {
    return ApsAlertsModel(
      totalEvents: json['total_events'] ?? 0,
      fatigueEvents: json['fatigue_events'] ?? 0,
      sleepEvents: json['sleep_events'] ?? 0,
      overspeedEvents: json['overspeed_events'] ?? 0,
      distractionEvents: json['distraction_events'] ?? 0,
      noFaceEvents: json['no_face_events'] ?? 0,
    );
  }

  ApsAlerts toEntity() => ApsAlerts(
        totalEvents: totalEvents,
        fatigueEvents: fatigueEvents,
        sleepEvents: sleepEvents,
        overspeedEvents: overspeedEvents,
        distractionEvents: distractionEvents,
        noFaceEvents: noFaceEvents,
      );
}

class TopPerformingVehicleModel {
  final String vehicleId;
  final String vehicleNumber;
  final double apsScore;
  final int totalKilometersDriven;
  final String? imageUrl;

  TopPerformingVehicleModel({
    required this.vehicleId,
    required this.vehicleNumber,
    required this.apsScore,
    required this.totalKilometersDriven,
    this.imageUrl,
  });

  factory TopPerformingVehicleModel.fromJson(Map<String, dynamic> json) {
    return TopPerformingVehicleModel(
      vehicleId: json['vehicle_id']?.toString() ?? '',
      vehicleNumber: json['vehicle_number'] ?? '',
      apsScore: (json['aps_score'] ?? 0).toDouble(),
      totalKilometersDriven: json['total_kilometers_driven'] ?? 0,
      imageUrl: json['image_url'],
    );
  }

  TopPerformingVehicle toEntity() => TopPerformingVehicle(
        vehicleId: vehicleId,
        vehicleNumber: vehicleNumber,
        apsScore: apsScore,
        totalKilometersDriven: totalKilometersDriven,
        imageUrl: imageUrl,
      );
}

class TopPerformingDriverModel {
  final String driverId;
  final String driverLicenseNumber;
  final double apsScore;
  final int totalKilometersDriven;
  final String? imageUrl;

  TopPerformingDriverModel({
    required this.driverId,
    required this.driverLicenseNumber,
    required this.apsScore,
    required this.totalKilometersDriven,
    this.imageUrl,
  });

  factory TopPerformingDriverModel.fromJson(Map<String, dynamic> json) {
    return TopPerformingDriverModel(
      driverId: json['driver_id']?.toString() ?? '',
      driverLicenseNumber: json['driver_license_number'] ?? '',
      apsScore: (json['aps_score'] ?? 0).toDouble(),
      totalKilometersDriven: json['total_kilometers_driven'] ?? 0,
      imageUrl: json['image_url'],
    );
  }

  TopPerformingDriver toEntity() => TopPerformingDriver(
        driverId: driverId,
        driverLicenseNumber: driverLicenseNumber,
        apsScore: apsScore,
        totalKilometersDriven: totalKilometersDriven,
        imageUrl: imageUrl,
      );
}

class VehicleLocationModel {
  final String vehicleId;
  final String vehicleName;
  final String plateNumber;
  final double latitude;
  final double longitude;
  final double speed;
  final bool isRunning;

  VehicleLocationModel({
    required this.vehicleId,
    required this.vehicleName,
    required this.plateNumber,
    required this.latitude,
    required this.longitude,
    required this.speed,
    required this.isRunning,
  });

  factory VehicleLocationModel.fromJson(Map<String, dynamic> json) {
    return VehicleLocationModel(
      vehicleId: json['vehicle_id']?.toString() ?? '',
      vehicleName: json['vehicle_name'] ?? '',
      plateNumber: json['plate_number'] ?? '',
      latitude: (json['latitude'] ?? 0).toDouble(),
      longitude: (json['longitude'] ?? 0).toDouble(),
      speed: (json['speed'] ?? 0).toDouble(),
      isRunning: json['is_running'] ?? false,
    );
  }

  VehicleLocation toEntity() => VehicleLocation(
        vehicleId: vehicleId,
        vehicleName: vehicleName,
        plateNumber: plateNumber,
        latitude: latitude,
        longitude: longitude,
        speed: speed,
        isRunning: isRunning,
      );
}
