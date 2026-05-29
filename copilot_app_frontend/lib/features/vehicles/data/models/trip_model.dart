import 'package:equatable/equatable.dart';

/// Model for live vehicle location
class VehicleLiveLocation extends Equatable {
  final int vehicleId;
  final double latitude;
  final double longitude;
  final double speed;
  final double direction;
  // Real-time driver status (Active, Sleeping, Yawning, NoFace, Idle if no status for 1 min).
  final String driverStatus;
  final String vehicleStatus; // Running or Idle (Idle if no data for 2 min)
  final DateTime updatedAt;

  const VehicleLiveLocation({
    required this.vehicleId,
    required this.latitude,
    required this.longitude,
    required this.speed,
    required this.direction,
    required this.driverStatus,
    required this.vehicleStatus,
    required this.updatedAt,
  });

  factory VehicleLiveLocation.fromJson(Map<String, dynamic> json) {
    final rawVehicleId = json['vehicle_id'];
    final parsedVehicleId = rawVehicleId is int
        ? rawVehicleId
        : int.tryParse(rawVehicleId?.toString() ?? '') ?? 0;

    return VehicleLiveLocation(
      vehicleId: parsedVehicleId,
      latitude: (json['latitude'] ?? 0).toDouble(),
      longitude: (json['longitude'] ?? 0).toDouble(),
      speed: (json['speed'] ?? 0).toDouble(),
      direction: (json['direction'] ?? 0).toDouble(),
      driverStatus: json['driver_status'] ?? 'Idle',
      vehicleStatus: json['vehicle_status'] ?? 'Idle',
      updatedAt: (json['updated_at'] ?? json['timestamp']) != null
          ? DateTime.parse((json['updated_at'] ?? json['timestamp']).toString())
          : DateTime.now(),
    );
  }

  /// Get display label for driver status
  String get driverStatusLabel {
    switch (driverStatus) {
      case 'Sleeping':
        return 'Drowsy/Sleeping';
      case 'Yawning':
        return 'Fatigued';
      case 'OverSpeeding':
        return 'Over Speeding';
      case 'ExtremeOverSpeeding':
        return 'Extreme Over Speeding';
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

  /// Check if vehicle is running
  bool get isRunning => vehicleStatus == 'Running';

  /// Check if driver is idle
  bool get isDriverIdle => driverStatus == 'Idle';

  @override
  List<Object?> get props => [
    vehicleId,
    latitude,
    longitude,
    speed,
    direction,
    driverStatus,
    vehicleStatus,
    updatedAt,
  ];
}

/// Model for trip log entry
class TripLogEntry extends Equatable {
  final int id;
  final double latitude;
  final double longitude;
  final double speed;
  final String driverStatus;
  final int timestamp;
  final DateTime createdAt;

  const TripLogEntry({
    required this.id,
    required this.latitude,
    required this.longitude,
    required this.speed,
    required this.driverStatus,
    required this.timestamp,
    required this.createdAt,
  });

  factory TripLogEntry.fromJson(Map<String, dynamic> json) {
    return TripLogEntry(
      id: json['id'] ?? 0,
      latitude: (json['latitude'] ?? 0).toDouble(),
      longitude: (json['longitude'] ?? 0).toDouble(),
      speed: (json['speed'] ?? 0).toDouble(),
      driverStatus: json['driver_status'] ?? 'Active',
      timestamp: json['timestamp'] ?? 0,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : DateTime.now(),
    );
  }

  String get statusLabel {
    switch (driverStatus) {
      case 'Sleeping':
        return 'Drowsy/Sleeping';
      case 'Yawning':
        return 'Fatigued';
      case 'OverSpeeding':
        return 'Over Speeding';
      case 'ExtremeOverSpeeding':
        return 'Extreme Over Speeding';
      case 'RashDriving':
        return 'Rash Driving';
      case 'NoFace':
        return 'No Face Detected';
      default:
        return driverStatus;
    }
  }

  @override
  List<Object?> get props => [
    id,
    latitude,
    longitude,
    speed,
    driverStatus,
    timestamp,
    createdAt,
  ];
}

/// Model for route point
class RoutePoint extends Equatable {
  final double latitude;
  final double longitude;
  final int timestamp;
  final double? speed;

  const RoutePoint({
    required this.latitude,
    required this.longitude,
    required this.timestamp,
    this.speed,
  });

  factory RoutePoint.fromJson(Map<String, dynamic> json) {
    return RoutePoint(
      latitude: (json['latitude'] ?? 0).toDouble(),
      longitude: (json['longitude'] ?? 0).toDouble(),
      timestamp: json['time_stemp'] ?? 0,
      speed: json['speed'] != null ? (json['speed']).toDouble() : null,
    );
  }

  @override
  List<Object?> get props => [latitude, longitude, timestamp, speed];
}

/// Model for daily routes
class DailyRoutes extends Equatable {
  final String date;
  final List<RoutePoint> routes;

  const DailyRoutes({required this.date, required this.routes});

  @override
  List<Object?> get props => [date, routes];
}
