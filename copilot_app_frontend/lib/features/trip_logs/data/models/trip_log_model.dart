import '../../domain/entities/trip_log.dart';

class TripLogModel {
  final int id;
  final String tripUid;
  final int vehicleId;
  final String vehicleName;
  final String plateNumber;
  final String startLocation;
  final String endLocation;
  final double distance;
  final int duration;
  final DateTime startTime;
  final DateTime endTime;
  final double startLat;
  final double startLng;
  final double endLat;
  final double endLng;

  TripLogModel({
    required this.id,
    required this.tripUid,
    required this.vehicleId,
    required this.vehicleName,
    required this.plateNumber,
    required this.startLocation,
    required this.endLocation,
    required this.distance,
    required this.duration,
    required this.startTime,
    required this.endTime,
    required this.startLat,
    required this.startLng,
    required this.endLat,
    required this.endLng,
  });

  factory TripLogModel.fromJson(Map<String, dynamic> json) {
    DateTime parseTime(dynamic value) {
      if (value == null) return DateTime.now();
      try {
        // Backend formats as "2006-01-02 15:04"
        return DateTime.parse((value as String).replaceFirst(' ', 'T'));
      } catch (_) {
        return DateTime.now();
      }
    }

    return TripLogModel(
      id: (json['id'] as num).toInt(),
      tripUid: json['trip_uid'] as String? ?? '',
      vehicleId: (json['vehicle_id'] as num).toInt(),
      vehicleName: json['vehicle_name'] as String? ?? '',
      plateNumber: json['plate_number'] as String? ?? '',
      startLocation: json['start_location'] as String? ?? '',
      endLocation: json['end_location'] as String? ?? '',
      distance: (json['distance'] as num?)?.toDouble() ?? 0.0,
      duration: (json['duration'] as num?)?.toInt() ?? 0,
      startTime: parseTime(json['start_time']),
      endTime: parseTime(json['end_time']),
      startLat: (json['start_lat'] as num?)?.toDouble() ?? 0.0,
      startLng: (json['start_lng'] as num?)?.toDouble() ?? 0.0,
      endLat: (json['end_lat'] as num?)?.toDouble() ?? 0.0,
      endLng: (json['end_lng'] as num?)?.toDouble() ?? 0.0,
    );
  }

  TripLog toEntity() {
    return TripLog(
      id: id,
      tripUid: tripUid,
      vehicleId: vehicleId,
      vehicleName: vehicleName,
      plateNumber: plateNumber,
      startLocation: startLocation,
      endLocation: endLocation,
      distance: distance,
      duration: duration,
      startTime: startTime,
      endTime: endTime,
      startLat: startLat,
      startLng: startLng,
      endLat: endLat,
      endLng: endLng,
    );
  }
}
