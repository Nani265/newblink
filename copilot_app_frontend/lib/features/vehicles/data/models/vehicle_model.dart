class VehicleModel {
  final int id;
  final String vehicleCode; // Format: YYYYMM-ID (e.g., 202601-01)
  final String vehicleName;
  final String plateNumber;
  final String vehicleImage;
  final int? deviceId;
  final int? assignDeviceId;
  final int? ownerId;
  final int? fleetId;
  final int sleepingCount;
  final int ecSleepingCount;
  final int yawningCount;
  final int overSpeedingCount;
  final int noFaceCount;
  final int isActive;
  final double totalKilometers;
  final double apsScore;
  final DateTime? lastCall;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DeviceModel? device;

  VehicleModel({
    required this.id,
    required this.vehicleCode,
    required this.vehicleName,
    required this.plateNumber,
    required this.vehicleImage,
    this.deviceId,
    this.assignDeviceId,
    this.ownerId,
    this.fleetId,
    required this.sleepingCount,
    required this.ecSleepingCount,
    required this.yawningCount,
    required this.overSpeedingCount,
    required this.noFaceCount,
    required this.isActive,
    required this.totalKilometers,
    required this.apsScore,
    this.lastCall,
    required this.createdAt,
    required this.updatedAt,
    this.device,
  });

  factory VehicleModel.fromJson(Map<String, dynamic> json) {
    return VehicleModel(
      id: json['id'] ?? 0,
      vehicleCode: json['vehicle_code'] ?? '',
      vehicleName: json['vehicle_name'] ?? '',
      plateNumber: json['plate_number'] ?? '',
      vehicleImage: json['vehicle_image'] ?? '',
      deviceId: json['device_id'],
      assignDeviceId: json['assign_device_id'],
      ownerId: json['owner_id'],
      fleetId: json['fleet_id'],
      sleepingCount: json['sleeping_count'] ?? 0,
      ecSleepingCount: json['ec_sleeping_count'] ?? 0,
      yawningCount: json['yawning_count'] ?? 0,
      overSpeedingCount: json['over_speeding_count'] ?? 0,
      noFaceCount: json['no_face_count'] ?? 0,
      isActive: json['is_active'] ?? 0,
      totalKilometers: (json['total_kilometers'] ?? 0).toDouble(),
      apsScore: (json['aps_score'] ?? 0).toDouble(),
      lastCall: json['last_call'] != null ? DateTime.parse(json['last_call']) : null,
      createdAt: DateTime.parse(json['created_at'] ?? DateTime.now().toIso8601String()),
      updatedAt: DateTime.parse(json['updated_at'] ?? DateTime.now().toIso8601String()),
      device: json['device'] != null ? DeviceModel.fromJson(json['device']) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'vehicle_name': vehicleName,
      'plate_number': plateNumber,
      'vehicle_image': vehicleImage,
      'device_id': deviceId,
    };
  }

  String get status => isActive == 1 ? 'Active' : 'Inactive';
  int get totalAlerts => sleepingCount + ecSleepingCount + yawningCount + overSpeedingCount + noFaceCount;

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
    
    return (sleepingRating + yawningRating + rashDrivingRating + overspeedingRating) / 4;
  }
}

class DeviceModel {
  final int id;
  final String deviceId;
  final String deviceType;
  final int ownerId;

  DeviceModel({
    required this.id,
    required this.deviceId,
    required this.deviceType,
    required this.ownerId,
  });

  factory DeviceModel.fromJson(Map<String, dynamic> json) {
    return DeviceModel(
      id: json['id'] ?? 0,
      deviceId: json['device_id'] ?? '',
      deviceType: json['device_type'] ?? '',
      ownerId: json['owner_id'] ?? 0,
    );
  }
}
