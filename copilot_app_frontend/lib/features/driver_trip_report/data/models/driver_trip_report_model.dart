import '../../domain/entities/driver_trip_report.dart';

class DriverTripReportModel {
  final DriverDetailsModel driverDetails;
  final VehicleDetailsModel vehicleDetails;
  final SpeedAnalysisModel speedAnalysis;
  final APSEventsModel apsEvents;
  final TripInfoModel? tripInfo;
  final List<TripImageModel> tripImages;

  DriverTripReportModel({
    required this.driverDetails,
    required this.vehicleDetails,
    required this.speedAnalysis,
    required this.apsEvents,
    this.tripInfo,
    this.tripImages = const [],
  });

  factory DriverTripReportModel.fromJson(Map<String, dynamic> json) {
    return DriverTripReportModel(
      driverDetails: DriverDetailsModel.fromJson(json['driver_details'] ?? {}),
      vehicleDetails: VehicleDetailsModel.fromJson(json['vehicle_details'] ?? {}),
      speedAnalysis: SpeedAnalysisModel.fromJson(json['speed_analysis'] ?? {}),
      apsEvents: APSEventsModel.fromJson(json['aps_events'] ?? {}),
      tripInfo: json['trip_info'] != null && json['trip_info']['trip_id'] != null && json['trip_info']['trip_id'] != 0
          ? TripInfoModel.fromJson(json['trip_info'])
          : null,
      tripImages: (json['trip_images'] as List<dynamic>?)
          ?.map((e) => TripImageModel.fromJson(e as Map<String, dynamic>))
          .toList() ?? [],
    );
  }

  DriverTripReport toEntity() => DriverTripReport(
        driverDetails: driverDetails.toEntity(),
        vehicleDetails: vehicleDetails.toEntity(),
        speedAnalysis: speedAnalysis.toEntity(),
        apsEvents: apsEvents.toEntity(),
        tripInfo: tripInfo?.toEntity(),
        tripImages: tripImages.map((e) => e.toEntity()).toList(),
      );
}

class DriverDetailsModel {
  final int driverId;
  final String driverName;
  final String driverPhone;
  final String? driverImage;
  final String? licenceNumber;
  final String? licenceImage;

  DriverDetailsModel({
    required this.driverId,
    required this.driverName,
    required this.driverPhone,
    this.driverImage,
    this.licenceNumber,
    this.licenceImage,
  });

  factory DriverDetailsModel.fromJson(Map<String, dynamic> json) {
    return DriverDetailsModel(
      driverId: json['driver_id'] ?? 0,
      driverName: json['driver_name'] ?? '',
      driverPhone: json['driver_phone'] ?? '',
      driverImage: json['driver_image'],
      licenceNumber: json['licence_number'],
      licenceImage: json['licence_image'],
    );
  }

  DriverDetails toEntity() => DriverDetails(
        driverId: driverId,
        driverName: driverName,
        driverPhone: driverPhone,
        driverImage: driverImage,
        licenceNumber: licenceNumber,
        licenceImage: licenceImage,
      );
}

class VehicleDetailsModel {
  final int vehicleId;
  final String vehicleName;
  final String vehicleNumber;
  final String? vehicleImage;
  final String departure;
  final String arrival;
  final String startTime;
  final String endTime;

  VehicleDetailsModel({
    required this.vehicleId,
    required this.vehicleName,
    required this.vehicleNumber,
    this.vehicleImage,
    required this.departure,
    required this.arrival,
    required this.startTime,
    required this.endTime,
  });

  factory VehicleDetailsModel.fromJson(Map<String, dynamic> json) {
    return VehicleDetailsModel(
      vehicleId: json['vehicle_id'] ?? 0,
      vehicleName: json['vehicle_name'] ?? '',
      vehicleNumber: json['vehicle_number'] ?? '',
      vehicleImage: json['vehicle_image'],
      departure: json['departure'] ?? '',
      arrival: json['arrival'] ?? '',
      startTime: json['start_time'] ?? '',
      endTime: json['end_time'] ?? '',
    );
  }

  VehicleDetails toEntity() => VehicleDetails(
        vehicleId: vehicleId,
        vehicleName: vehicleName,
        vehicleNumber: vehicleNumber,
        vehicleImage: vehicleImage,
        departure: departure,
        arrival: arrival,
        startTime: startTime,
        endTime: endTime,
      );
}

class SpeedAnalysisModel {
  final double topSpeed;
  final double lowestSpeed;
  final double averageSpeed;
  final double topSpeedChange;
  final double lowestSpeedChange;
  final double previousTopSpeed;
  final double previousLowestSpeed;

  SpeedAnalysisModel({
    required this.topSpeed,
    required this.lowestSpeed,
    required this.averageSpeed,
    required this.topSpeedChange,
    required this.lowestSpeedChange,
    required this.previousTopSpeed,
    required this.previousLowestSpeed,
  });

  factory SpeedAnalysisModel.fromJson(Map<String, dynamic> json) {
    return SpeedAnalysisModel(
      topSpeed: (json['top_speed'] ?? 0).toDouble(),
      lowestSpeed: (json['lowest_speed'] ?? 0).toDouble(),
      averageSpeed: (json['average_speed'] ?? 0).toDouble(),
      topSpeedChange: (json['top_speed_change'] ?? 0).toDouble(),
      lowestSpeedChange: (json['lowest_speed_change'] ?? 0).toDouble(),
      previousTopSpeed: (json['previous_top_speed'] ?? 0).toDouble(),
      previousLowestSpeed: (json['previous_lowest_speed'] ?? 0).toDouble(),
    );
  }

  SpeedAnalysis toEntity() => SpeedAnalysis(
        topSpeed: topSpeed,
        lowestSpeed: lowestSpeed,
        averageSpeed: averageSpeed,
        topSpeedChange: topSpeedChange,
        lowestSpeedChange: lowestSpeedChange,
        previousTopSpeed: previousTopSpeed,
        previousLowestSpeed: previousLowestSpeed,
      );
}

class APSEventsModel {
  final int totalEvents;
  final int fatigueEvents;
  final int sleepEvents;
  final int overspeedEvents;
  final int noFaceEvents;

  APSEventsModel({
    required this.totalEvents,
    required this.fatigueEvents,
    required this.sleepEvents,
    required this.overspeedEvents,
    required this.noFaceEvents,
  });

  factory APSEventsModel.fromJson(Map<String, dynamic> json) {
    return APSEventsModel(
      totalEvents: json['total_events'] ?? 0,
      fatigueEvents: json['fatigue_events'] ?? 0,
      sleepEvents: json['sleep_events'] ?? 0,
      overspeedEvents: json['overspeed_events'] ?? 0,
      noFaceEvents: json['no_face_events'] ?? 0,
    );
  }

  APSEvents toEntity() => APSEvents(
        totalEvents: totalEvents,
        fatigueEvents: fatigueEvents,
        sleepEvents: sleepEvents,
        overspeedEvents: overspeedEvents,
        noFaceEvents: noFaceEvents,
      );
}

class TripInfoModel {
  final int tripId;
  final double distance;
  final int duration;
  final String startTime;
  final String endTime;
  final String startLocation;
  final String endLocation;

  TripInfoModel({
    required this.tripId,
    required this.distance,
    required this.duration,
    required this.startTime,
    required this.endTime,
    required this.startLocation,
    required this.endLocation,
  });

  factory TripInfoModel.fromJson(Map<String, dynamic> json) {
    return TripInfoModel(
      tripId: json['trip_id'] ?? 0,
      distance: (json['distance'] ?? 0).toDouble(),
      duration: json['duration'] ?? 0,
      startTime: json['start_time']?.toString() ?? '',
      endTime: json['end_time']?.toString() ?? '',
      startLocation: json['start_location'] ?? '',
      endLocation: json['end_location'] ?? '',
    );
  }

  TripInfo toEntity() => TripInfo(
        tripId: tripId,
        distance: distance,
        duration: duration,
        startTime: startTime,
        endTime: endTime,
        startLocation: startLocation,
        endLocation: endLocation,
      );
}

class TripImageModel {
  final int id;
  final String imageUrl;
  final String thumbnailUrl;
  final String driverStatus;
  final String capturedAt;
  final double latitude;
  final double longitude;

  TripImageModel({
    required this.id,
    required this.imageUrl,
    required this.thumbnailUrl,
    required this.driverStatus,
    required this.capturedAt,
    required this.latitude,
    required this.longitude,
  });

  factory TripImageModel.fromJson(Map<String, dynamic> json) {
    return TripImageModel(
      id: json['id'] ?? 0,
      imageUrl: json['image_url'] ?? '',
      thumbnailUrl: json['thumbnail_url'] ?? '',
      driverStatus: json['driver_status'] ?? '',
      capturedAt: json['captured_at'] ?? '',
      latitude: (json['latitude'] ?? 0).toDouble(),
      longitude: (json['longitude'] ?? 0).toDouble(),
    );
  }

  TripImage toEntity() => TripImage(
        id: id,
        imageUrl: imageUrl,
        thumbnailUrl: thumbnailUrl,
        driverStatus: driverStatus,
        capturedAt: capturedAt,
        latitude: latitude,
        longitude: longitude,
      );
}
