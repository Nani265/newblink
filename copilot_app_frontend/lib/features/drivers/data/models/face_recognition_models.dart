class FaceRecognitionAlertModel {
  final int id;
  final int vehicleId;
  final int ownerId;
  final int? recognitionLogId;
  final String alertType;
  final String message;
  final String? imageUrl;
  final bool isRead;
  final bool isResolved;
  final DateTime? resolvedAt;
  final int? resolvedBy;
  final DateTime createdAt;
  final VehicleBasicInfo? vehicle;

  FaceRecognitionAlertModel({
    required this.id,
    required this.vehicleId,
    required this.ownerId,
    this.recognitionLogId,
    required this.alertType,
    required this.message,
    this.imageUrl,
    required this.isRead,
    required this.isResolved,
    this.resolvedAt,
    this.resolvedBy,
    required this.createdAt,
    this.vehicle,
  });

  factory FaceRecognitionAlertModel.fromJson(Map<String, dynamic> json) {
    return FaceRecognitionAlertModel(
      id: json['id'] ?? 0,
      vehicleId: json['vehicle_id'] ?? 0,
      ownerId: json['owner_id'] ?? 0,
      recognitionLogId: json['recognition_log_id'],
      alertType: json['alert_type'] ?? '',
      message: json['message'] ?? '',
      imageUrl: json['image_url'],
      isRead: json['is_read'] ?? false,
      isResolved: json['is_resolved'] ?? false,
      resolvedAt: json['resolved_at'] != null
          ? DateTime.parse(json['resolved_at'])
          : null,
      resolvedBy: json['resolved_by'],
      createdAt: DateTime.parse(json['created_at'] ?? DateTime.now().toIso8601String()),
      vehicle: json['vehicle'] != null
          ? VehicleBasicInfo.fromJson(json['vehicle'])
          : null,
    );
  }

  String get alertTypeDisplay {
    switch (alertType) {
      case 'unrecognized_driver':
        return 'Unrecognized Driver';
      case 'no_face':
        return 'No Face Detected';
      default:
        return alertType;
    }
  }
}

class VehicleBasicInfo {
  final int id;
  final String vehicleName;
  final String plateNumber;

  VehicleBasicInfo({
    required this.id,
    required this.vehicleName,
    required this.plateNumber,
  });

  factory VehicleBasicInfo.fromJson(Map<String, dynamic> json) {
    return VehicleBasicInfo(
      id: json['id'] ?? 0,
      vehicleName: json['vehicle_name'] ?? '',
      plateNumber: json['plate_number'] ?? '',
    );
  }
}

class DriverRecognitionLogModel {
  final int id;
  final int vehicleId;
  final int? assignedDriverId;
  final int? recognizedDriverId;
  final int? deviceImageId;
  final double similarity;
  final double confidence;
  final bool isMatch;
  final String recognizedName;
  final String status;
  final String? errorMessage;
  final int processingTimeMs;
  final DateTime createdAt;
  final DriverBasicInfo? assignedDriver;
  final DriverBasicInfo? recognizedDriver;

  DriverRecognitionLogModel({
    required this.id,
    required this.vehicleId,
    this.assignedDriverId,
    this.recognizedDriverId,
    this.deviceImageId,
    required this.similarity,
    required this.confidence,
    required this.isMatch,
    required this.recognizedName,
    required this.status,
    this.errorMessage,
    required this.processingTimeMs,
    required this.createdAt,
    this.assignedDriver,
    this.recognizedDriver,
  });

  factory DriverRecognitionLogModel.fromJson(Map<String, dynamic> json) {
    return DriverRecognitionLogModel(
      id: json['id'] ?? 0,
      vehicleId: json['vehicle_id'] ?? 0,
      assignedDriverId: json['assigned_driver_id'],
      recognizedDriverId: json['recognized_driver_id'],
      deviceImageId: json['device_image_id'],
      similarity: (json['similarity'] ?? 0).toDouble(),
      confidence: (json['confidence'] ?? 0).toDouble(),
      isMatch: json['is_match'] ?? false,
      recognizedName: json['recognized_name'] ?? '',
      status: json['status'] ?? '',
      errorMessage: json['error_message'],
      processingTimeMs: json['processing_time_ms'] ?? 0,
      createdAt: DateTime.parse(json['created_at'] ?? DateTime.now().toIso8601String()),
      assignedDriver: json['assigned_driver'] != null
          ? DriverBasicInfo.fromJson(json['assigned_driver'])
          : null,
      recognizedDriver: json['recognized_driver'] != null
          ? DriverBasicInfo.fromJson(json['recognized_driver'])
          : null,
    );
  }

  String get statusDisplay {
    switch (status) {
      case 'success':
        return 'Matched';
      case 'verified':
        return 'Verified';
      case 'mismatch':
        return 'Mismatch';
      case 'no_match':
        return 'Not Found';
      case 'no_face':
        return 'No Face';
      case 'unknown_face':
        return 'Unknown';
      case 'error':
        return 'Error';
      default:
        return status;
    }
  }
}

class DriverBasicInfo {
  final int id;
  final String name;
  final String? image;

  DriverBasicInfo({
    required this.id,
    required this.name,
    this.image,
  });

  factory DriverBasicInfo.fromJson(Map<String, dynamic> json) {
    return DriverBasicInfo(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      image: json['image'],
    );
  }
}

class VehicleCurrentDriverModel {
  final int vehicleId;
  final RecognizedDriverInfo? recognizedDriver;
  final bool isMatch;
  final LastRecognitionInfo? lastRecognition;
  final LastCapturedImageInfo? lastCapturedImage;

  VehicleCurrentDriverModel({
    required this.vehicleId,
    this.recognizedDriver,
    required this.isMatch,
    this.lastRecognition,
    this.lastCapturedImage,
  });

  factory VehicleCurrentDriverModel.fromJson(Map<String, dynamic> json) {
    return VehicleCurrentDriverModel(
      vehicleId: json['vehicleId'] ?? 0,
      recognizedDriver: json['recognizedDriver'] != null
          ? RecognizedDriverInfo.fromJson(json['recognizedDriver'])
          : null,
      isMatch: json['isMatch'] ?? false,
      lastRecognition: json['lastRecognition'] != null
          ? LastRecognitionInfo.fromJson(json['lastRecognition'])
          : null,
      lastCapturedImage: json['lastCapturedImage'] != null
          ? LastCapturedImageInfo.fromJson(json['lastCapturedImage'])
          : null,
    );
  }
}

class LastCapturedImageInfo {
  final String imageUrl;
  final DateTime timestamp;
  final String status;
  final double similarity;
  final bool isMatch;

  LastCapturedImageInfo({
    required this.imageUrl,
    required this.timestamp,
    required this.status,
    required this.similarity,
    required this.isMatch,
  });

  factory LastCapturedImageInfo.fromJson(Map<String, dynamic> json) {
    return LastCapturedImageInfo(
      imageUrl: json['imageUrl'] ?? '',
      timestamp: DateTime.parse(json['timestamp'] ?? DateTime.now().toIso8601String()),
      status: json['status'] ?? '',
      similarity: (json['similarity'] ?? 0).toDouble(),
      isMatch: json['isMatch'] ?? false,
    );
  }
}

class RecognizedDriverInfo {
  final int? id;
  final String name;
  final String? image;

  RecognizedDriverInfo({
    this.id,
    required this.name,
    this.image,
  });

  factory RecognizedDriverInfo.fromJson(Map<String, dynamic> json) {
    return RecognizedDriverInfo(
      id: json['id'],
      name: json['name'] ?? '',
      image: json['image'],
    );
  }
}

class LastRecognitionInfo {
  final DateTime timestamp;
  final String status;
  final double similarity;
  final double confidence;
  final bool isMatch;
  final String? capturedImageUrl;

  LastRecognitionInfo({
    required this.timestamp,
    required this.status,
    required this.similarity,
    required this.confidence,
    required this.isMatch,
    this.capturedImageUrl,
  });

  factory LastRecognitionInfo.fromJson(Map<String, dynamic> json) {
    return LastRecognitionInfo(
      timestamp: DateTime.parse(json['timestamp'] ?? DateTime.now().toIso8601String()),
      status: json['status'] ?? '',
      similarity: (json['similarity'] ?? 0).toDouble(),
      confidence: (json['confidence'] ?? 0).toDouble(),
      isMatch: json['isMatch'] ?? false,
      capturedImageUrl: json['capturedImageUrl'] ?? json['captured_image_url'],
    );
  }
}

class RegisterFaceResponse {
  final bool success;
  final String? message;
  final String? faceId;
  final String? s3Url;
  final Map<String, dynamic>? qualityScores;
  final String? error;

  RegisterFaceResponse({
    required this.success,
    this.message,
    this.faceId,
    this.s3Url,
    this.qualityScores,
    this.error,
  });

  factory RegisterFaceResponse.fromJson(Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>?;
    return RegisterFaceResponse(
      success: json['success'] ?? false,
      message: json['message'],
      faceId: data?['faceId'],
      s3Url: data?['s3Url'],
      qualityScores: data?['qualityScores'],
      error: json['error'],
    );
  }
}
