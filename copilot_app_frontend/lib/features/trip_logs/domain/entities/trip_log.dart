import 'package:equatable/equatable.dart';

class TripLog extends Equatable {
  final int id;
  final String tripUid;
  final int vehicleId;
  final String vehicleName;
  final String plateNumber;
  final String startLocation;
  final String endLocation;
  final double distance;
  final int duration; // in minutes
  final DateTime startTime;
  final DateTime endTime;
  final double startLat;
  final double startLng;
  final double endLat;
  final double endLng;

  const TripLog({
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

  /// Average speed in km/h, or null if duration is zero
  double? get avgSpeed {
    if (duration <= 0) return null;
    return distance / (duration / 60.0);
  }

  /// Human-readable duration string, e.g. "8h 30m"
  String get durationLabel {
    final h = duration ~/ 60;
    final m = duration % 60;
    if (h > 0 && m > 0) return '${h}h ${m}m';
    if (h > 0) return '${h}h';
    return '${m}m';
  }

  @override
  List<Object?> get props => [id];
}
