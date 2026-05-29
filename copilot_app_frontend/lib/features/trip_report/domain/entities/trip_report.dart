import 'package:equatable/equatable.dart';

class TripReport extends Equatable {
  final VehicleDetails vehicleDetails;
  final SpeedAnalysis speedAnalysis;
  final APSEvents apsEvents;
  final TripInfo? tripInfo;
  final List<TripImage> tripImages;

  const TripReport({
    required this.vehicleDetails,
    required this.speedAnalysis,
    required this.apsEvents,
    this.tripInfo,
    this.tripImages = const [],
  });

  @override
  List<Object?> get props => [vehicleDetails, speedAnalysis, apsEvents, tripInfo, tripImages];
}

class VehicleDetails extends Equatable {
  final int vehicleId;
  final String vehicleName;
  final String vehicleNumber;
  final String? vehicleImage;
  final String departure;
  final String arrival;
  final String startTime;
  final String endTime;

  const VehicleDetails({
    required this.vehicleId,
    required this.vehicleName,
    required this.vehicleNumber,
    this.vehicleImage,
    required this.departure,
    required this.arrival,
    required this.startTime,
    required this.endTime,
  });

  @override
  List<Object?> get props => [
        vehicleId,
        vehicleName,
        vehicleNumber,
        vehicleImage,
        departure,
        arrival,
        startTime,
        endTime,
      ];
}

class SpeedAnalysis extends Equatable {
  final double topSpeed;
  final double lowestSpeed;
  final double averageSpeed;
  final double topSpeedChange;
  final double lowestSpeedChange;
  final double previousTopSpeed;
  final double previousLowestSpeed;

  const SpeedAnalysis({
    required this.topSpeed,
    required this.lowestSpeed,
    required this.averageSpeed,
    required this.topSpeedChange,
    required this.lowestSpeedChange,
    required this.previousTopSpeed,
    required this.previousLowestSpeed,
  });

  @override
  List<Object?> get props => [
        topSpeed,
        lowestSpeed,
        averageSpeed,
        topSpeedChange,
        lowestSpeedChange,
        previousTopSpeed,
        previousLowestSpeed,
      ];
}

class APSEvents extends Equatable {
  final int totalEvents;
  final int fatigueEvents;
  final int sleepEvents;
  final int overspeedEvents;
  final int noFaceEvents;

  const APSEvents({
    required this.totalEvents,
    required this.fatigueEvents,
    required this.sleepEvents,
    required this.overspeedEvents,
    required this.noFaceEvents,
  });

  @override
  List<Object?> get props => [
        totalEvents,
        fatigueEvents,
        sleepEvents,
        overspeedEvents,
        noFaceEvents,
      ];
}

class TripInfo extends Equatable {
  final int tripId;
  final double distance;
  final int duration;
  final DateTime startTime;
  final DateTime endTime;
  final String startLocation;
  final String endLocation;

  const TripInfo({
    required this.tripId,
    required this.distance,
    required this.duration,
    required this.startTime,
    required this.endTime,
    required this.startLocation,
    required this.endLocation,
  });

  @override
  List<Object?> get props => [
        tripId,
        distance,
        duration,
        startTime,
        endTime,
        startLocation,
        endLocation,
      ];
}

class TripImage extends Equatable {
  final int id;
  final String imageUrl;
  final String thumbnailUrl;
  final String driverStatus;
  final String capturedAt;
  final double latitude;
  final double longitude;

  const TripImage({
    required this.id,
    required this.imageUrl,
    required this.thumbnailUrl,
    required this.driverStatus,
    required this.capturedAt,
    required this.latitude,
    required this.longitude,
  });

  @override
  List<Object?> get props => [
        id,
        imageUrl,
        thumbnailUrl,
        driverStatus,
        capturedAt,
        latitude,
        longitude,
      ];
}
