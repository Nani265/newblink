class VehicleDetailModel {
  final int id;
  final String vehicleCode;
  final String vehicleName;
  final String plateNumber;
  final String? vehicleImage;
  final int isActive;
  final int sleepingCount;
  final int ecSleepingCount;
  final int yawningCount;
  final int overSpeedingCount;
  final int noFaceCount;
  final double apsScore;
  final DriverInfo? driver;
  final DeviceInfo? device;
  final DateTime createdAt;
  final DateTime updatedAt;

  VehicleDetailModel({
    required this.id,
    required this.vehicleCode,
    required this.vehicleName,
    required this.plateNumber,
    this.vehicleImage,
    required this.isActive,
    required this.sleepingCount,
    required this.ecSleepingCount,
    required this.yawningCount,
    required this.overSpeedingCount,
    required this.noFaceCount,
    required this.apsScore,
    this.driver,
    this.device,
    required this.createdAt,
    required this.updatedAt,
  });

  factory VehicleDetailModel.fromJson(Map<String, dynamic> json) {
    return VehicleDetailModel(
      id: json['id'] ?? 0,
      vehicleCode: json['vehicle_code'] ?? '',
      vehicleName: json['vehicle_name'] ?? '',
      plateNumber: json['plate_number'] ?? '',
      vehicleImage: json['vehicle_image'],
      isActive: json['is_active'] ?? 0,
      sleepingCount: json['sleeping_count'] ?? 0,
      ecSleepingCount: json['ec_sleeping_count'] ?? 0,
      yawningCount: json['yawning_count'] ?? 0,
      overSpeedingCount: json['over_speeding_count'] ?? 0,
      noFaceCount: json['no_face_count'] ?? 0,
      apsScore: (json['aps_score'] ?? 0).toDouble(),
      driver: json['driver'] != null
          ? DriverInfo.fromJson(json['driver'])
          : null,
      device: json['device'] != null
          ? DeviceInfo.fromJson(json['device'])
          : null,
      createdAt: DateTime.parse(
        json['created_at'] ?? DateTime.now().toIso8601String(),
      ),
      updatedAt: DateTime.parse(
        json['updated_at'] ?? DateTime.now().toIso8601String(),
      ),
    );
  }

  int get totalAlerts =>
      sleepingCount +
      ecSleepingCount +
      yawningCount +
      overSpeedingCount +
      noFaceCount;

  /// Calculate rating for a single event type based on count
  /// 0 = 5, 1-5 = 4, 5-10 = 3, 10-15 = 2, 15-20 = 1, 20-25 = 0.5, >25 = 0
  double _getEventRating(int count) {
    if (count == 0) return 5.0;
    if (count <= 5) return 4.0;
    if (count <= 10) return 3.0;
    if (count <= 15) return 2.0;
    if (count <= 20) return 1.0;
    if (count <= 25) return 0.5;
    return 0.0;
  }

  /// Calculate APS Score as average of ratings for sleeping, yawning, rash driving (ec_sleeping), overspeeding
  double get calculatedApsScore {
    final sleepingRating = _getEventRating(sleepingCount);
    final yawningRating = _getEventRating(yawningCount);
    final rashDrivingRating = _getEventRating(ecSleepingCount);
    final overspeedingRating = _getEventRating(overSpeedingCount);

    return (sleepingRating +
            yawningRating +
            rashDrivingRating +
            overspeedingRating) /
        4;
  }
}

class DriverInfo {
  final int id;
  final String name;
  final String phone;
  final int status;

  DriverInfo({
    required this.id,
    required this.name,
    required this.phone,
    required this.status,
  });

  factory DriverInfo.fromJson(Map<String, dynamic> json) {
    return DriverInfo(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      phone: json['phone'] ?? '',
      status: json['status'] ?? 0,
    );
  }
}

class DeviceInfo {
  final int id;
  final String deviceId;
  final String? deviceType;

  DeviceInfo({required this.id, required this.deviceId, this.deviceType});

  factory DeviceInfo.fromJson(Map<String, dynamic> json) {
    return DeviceInfo(
      id: json['id'] ?? 0,
      deviceId: json['device_id'] ?? '',
      deviceType: json['device_type'],
    );
  }
}

class VehicleTrackModel {
  final double latitude;
  final double longitude;
  final double speed;
  final String? driverStatus;
  final DateTime? gpsTime;

  VehicleTrackModel({
    required this.latitude,
    required this.longitude,
    required this.speed,
    this.driverStatus,
    this.gpsTime,
  });

  factory VehicleTrackModel.fromJson(Map<String, dynamic> json) {
    return VehicleTrackModel(
      latitude: (json['latitude'] ?? 0).toDouble(),
      longitude: (json['longitude'] ?? 0).toDouble(),
      speed: (json['speed'] ?? 0).toDouble(),
      driverStatus: json['driver_status'],
      gpsTime: json['gps_time'] != null
          ? DateTime.parse(json['gps_time'])
          : null,
    );
  }
}

class VehicleGraphModel {
  final List<DailyStats> dailyStats;
  final int totalKilometers;
  final double averageSpeed;

  VehicleGraphModel({
    required this.dailyStats,
    required this.totalKilometers,
    required this.averageSpeed,
  });

  factory VehicleGraphModel.fromJson(Map<String, dynamic> json) {
    return VehicleGraphModel(
      dailyStats:
          (json['daily_stats'] as List?)
              ?.map((e) => DailyStats.fromJson(e))
              .toList() ??
          [],
      totalKilometers: json['total_kilometers'] ?? 0,
      averageSpeed: (json['average_speed'] ?? 0).toDouble(),
    );
  }
}

class DailyStats {
  final DateTime date;
  final int kilometers;
  final int alerts;

  DailyStats({
    required this.date,
    required this.kilometers,
    required this.alerts,
  });

  factory DailyStats.fromJson(Map<String, dynamic> json) {
    return DailyStats(
      date: DateTime.parse(json['date'] ?? DateTime.now().toIso8601String()),
      kilometers: json['kilometers'] ?? 0,
      alerts: json['alerts'] ?? 0,
    );
  }
}
