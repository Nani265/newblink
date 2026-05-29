class DriverModel {
  final int id;
  final int? ownerId;
  final int? fleetId;
  final String? ownerName;
  final String? ownerEmail;
  final String name;
  final String phone;
  final String? licenceNumber;
  final String? licenceImage;
  final String? image;
  final int status;
  final double apsScore;
  final DateTime createdAt;
  final DateTime updatedAt;

  // Face Recognition fields
  final String? faceId;
  final DateTime? faceRegisteredAt;
  final String? faceS3Key;
  final String? faceS3Url;
  final String? rekognitionExternalId;
  final String faceRegistrationStatus;

  DriverModel({
    required this.id,
    this.ownerId,
    this.fleetId,
    this.ownerName,
    this.ownerEmail,
    required this.name,
    required this.phone,
    this.licenceNumber,
    this.licenceImage,
    this.image,
    required this.status,
    required this.apsScore,
    required this.createdAt,
    required this.updatedAt,
    this.faceId,
    this.faceRegisteredAt,
    this.faceS3Key,
    this.faceS3Url,
    this.rekognitionExternalId,
    this.faceRegistrationStatus = 'pending',
  });

  factory DriverModel.fromJson(Map<String, dynamic> json) {
    return DriverModel(
      id: json['id'] ?? 0,
      ownerId: json['owner_id'],
      fleetId: json['fleet_id'],
      ownerName: json['owner_name'],
      ownerEmail: json['owner_email'],
      name: json['name'] ?? '',
      phone: json['phone'] ?? '',
      licenceNumber: json['licence_number'],
      licenceImage: json['licence_image'],
      image: json['image'],
      status: json['status'] ?? 0,
      apsScore: (json['aps_score'] ?? 5.0).toDouble(),
      createdAt: DateTime.parse(json['created_at'] ?? DateTime.now().toIso8601String()),
      updatedAt: DateTime.parse(json['updated_at'] ?? DateTime.now().toIso8601String()),
      faceId: json['face_id'],
      faceRegisteredAt: json['face_registered_at'] != null
          ? DateTime.parse(json['face_registered_at'])
          : null,
      faceS3Key: json['face_s3_key'],
      faceS3Url: json['face_s3_url'],
      rekognitionExternalId: json['rekognition_external_id'],
      faceRegistrationStatus: json['face_registration_status'] ?? 'pending',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'phone': phone,
      'licence_number': licenceNumber,
      'licence_image': licenceImage,
      'image': image,
      'status': status,
    };
  }

  bool get isActive => status == 1;
  String get statusText => isActive ? 'Active' : 'Inactive';
  bool get hasFaceRegistered => faceId != null && faceId!.isNotEmpty;
  String get faceStatusText {
    if (hasFaceRegistered) return 'Registered';
    if (faceRegistrationStatus == 'failed') return 'Failed';
    return 'Not Registered';
  }
}
