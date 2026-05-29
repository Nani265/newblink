class DriverDetailModel {
  final int id;
  final String name;
  final String phone;
  final String? licenceNumber;
  final String? licenceImage;
  final String? image;
  final int status;
  final int sleepingCount;
  final int yawningCount;
  final int rashDrivingCount;
  final int overSpeedingCount;
  final int noFaceCount;
  final double apsScore;
  final DateTime createdAt;
  final DateTime updatedAt;

  DriverDetailModel({
    required this.id,
    required this.name,
    required this.phone,
    this.licenceNumber,
    this.licenceImage,
    this.image,
    required this.status,
    required this.sleepingCount,
    required this.yawningCount,
    required this.rashDrivingCount,
    required this.overSpeedingCount,
    required this.noFaceCount,
    required this.apsScore,
    required this.createdAt,
    required this.updatedAt,
  });

  factory DriverDetailModel.fromJson(Map<String, dynamic> json) {
    return DriverDetailModel(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      phone: json['phone'] ?? '',
      licenceNumber: json['licence_number'],
      licenceImage: json['licence_image'],
      image: json['image'],
      status: json['status'] ?? 0,
      sleepingCount: json['sleeping_count'] ?? 0,
      yawningCount: json['yawning_count'] ?? 0,
      rashDrivingCount: json['rash_driving_count'] ?? 0,
      overSpeedingCount: json['over_speeding_count'] ?? 0,
      noFaceCount: json['no_face_count'] ?? 0,
      apsScore: (json['aps_score'] ?? 5.0).toDouble(),
      createdAt: DateTime.parse(json['created_at'] ?? DateTime.now().toIso8601String()),
      updatedAt: DateTime.parse(json['updated_at'] ?? DateTime.now().toIso8601String()),
    );
  }

  bool get isActive => status == 1;

  int get totalAlerts => sleepingCount + yawningCount + rashDrivingCount + overSpeedingCount + noFaceCount;

  /// Calculate rating for a single event type based on count
  /// 0 = 5, 1-5 = 4, 6-10 = 3, 11-15 = 2, 16-20 = 1, 21-25 = 0.5, >25 = 0
  double _getEventRating(int count) {
    if (count == 0) return 5.0;
    if (count <= 5) return 4.0;
    if (count <= 10) return 3.0;
    if (count <= 15) return 2.0;
    if (count <= 20) return 1.0;
    if (count <= 25) return 0.5;
    return 0.0;
  }

  /// Calculate APS Score as average of ratings for sleeping, yawning, rash driving, overspeeding
  double get calculatedApsScore {
    final sleepingRating = _getEventRating(sleepingCount);
    final yawningRating = _getEventRating(yawningCount);
    final rashDrivingRating = _getEventRating(rashDrivingCount);
    final overspeedingRating = _getEventRating(overSpeedingCount);
    
    return (sleepingRating + yawningRating + rashDrivingRating + overspeedingRating) / 4;
  }
}

class DriverPerformanceModel {
  final int vehicleId;
  final String vehicleName;
  final String plateNumber;
  final int sleepingCount;
  final int yawningCount;
  final int overSpeedingCount;
  final int totalKilometers;

  DriverPerformanceModel({
    required this.vehicleId,
    required this.vehicleName,
    required this.plateNumber,
    required this.sleepingCount,
    required this.yawningCount,
    required this.overSpeedingCount,
    required this.totalKilometers,
  });

  factory DriverPerformanceModel.fromJson(Map<String, dynamic> json) {
    return DriverPerformanceModel(
      vehicleId: json['vehicle_id'] ?? 0,
      vehicleName: json['vehicle_name'] ?? '',
      plateNumber: json['plate_number'] ?? '',
      sleepingCount: json['sleeping_count'] ?? 0,
      yawningCount: json['yawning_count'] ?? 0,
      overSpeedingCount: json['over_speeding_count'] ?? 0,
      totalKilometers: json['total_kilometers'] ?? 0,
    );
  }

  int get totalAlerts => sleepingCount + yawningCount + overSpeedingCount;
}

/// Model for driver's live status
class DriverLiveStatus {
  final int driverId;
  final String driverStatus; // Active, Sleeping, Yawning, NoFace, Idle, etc.
  final int? vehicleId;
  final DateTime? updatedAt;

  DriverLiveStatus({
    required this.driverId,
    required this.driverStatus,
    this.vehicleId,
    this.updatedAt,
  });

  factory DriverLiveStatus.fromJson(Map<String, dynamic> json) {
    return DriverLiveStatus(
      driverId: json['driver_id'] ?? 0,
      driverStatus: json['driver_status'] ?? 'Idle',
      vehicleId: json['vehicle_id'],
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'])
          : null,
    );
  }

  /// Get display label for driver status
  String get statusLabel {
    switch (driverStatus) {
      case 'Sleeping':
        return 'Drowsy/Sleeping';
      case 'Yawning':
        return 'Fatigued';
      case 'OverSpeeding':
        return 'Over Speeding';
      case 'RashDriving':
        return 'Rash Driving';
      case 'NoFace':
        return 'No Face';
      case 'Active':
        return 'Active';
      case 'Idle':
        return 'Idle';
      default:
        return driverStatus;
    }
  }

  bool get isIdle => driverStatus == 'Idle';
}
