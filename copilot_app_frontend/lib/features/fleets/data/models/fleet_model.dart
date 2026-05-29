class FleetModel {
  final int id;
  final String name;
  final String fleetId;
  final String? image;
  final double totalKilometers;
  final double apsScore;
  final String subscriptionStatus;
  final int vehicleCount;
  final int driverCount;
  final DateTime createdAt;
  final DateTime updatedAt;

  FleetModel({
    required this.id,
    required this.name,
    required this.fleetId,
    this.image,
    required this.totalKilometers,
    required this.apsScore,
    required this.subscriptionStatus,
    required this.vehicleCount,
    required this.driverCount,
    required this.createdAt,
    required this.updatedAt,
  });

  factory FleetModel.fromJson(Map<String, dynamic> json) {
    return FleetModel(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      fleetId: json['fleet_id'] ?? '',
      image: json['image'],
      totalKilometers: (json['total_kilometers'] ?? 0).toDouble(),
      apsScore: (json['aps_score'] ?? 0).toDouble(),
      subscriptionStatus: json['subscription_status'] ?? 'Active',
      vehicleCount: json['vehicle_count'] ?? 0,
      driverCount: json['driver_count'] ?? 0,
      createdAt: DateTime.parse(json['created_at'] ?? DateTime.now().toIso8601String()),
      updatedAt: DateTime.parse(json['updated_at'] ?? DateTime.now().toIso8601String()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'fleet_id': fleetId,
      'image': image,
      'total_kilometers': totalKilometers,
      'aps_score': apsScore,
      'subscription_status': subscriptionStatus,
      'vehicle_count': vehicleCount,
      'driver_count': driverCount,
    };
  }
}
