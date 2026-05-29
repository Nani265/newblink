import 'package:equatable/equatable.dart';

enum VehicleStatus { running, idle, maintenance }

class Vehicle extends Equatable {
  final int id;
  final String vehicleId;
  final String vehicleNumber;
  final VehicleStatus status;
  final int totalKilometers;
  final double apsScore;

  const Vehicle({
    required this.id,
    required this.vehicleId,
    required this.vehicleNumber,
    required this.status,
    required this.totalKilometers,
    required this.apsScore,
  });

  @override
  List<Object?> get props => [
        id,
        vehicleId,
        vehicleNumber,
        status,
        totalKilometers,
        apsScore,
      ];
}
