import 'package:equatable/equatable.dart';

enum DriverStatus { running, idle }

class Driver extends Equatable {
  final int id;
  final String driverId;
  final String name;
  final String licenseNumber;
  final DriverStatus status;
  final int totalKilometers;
  final double apsScore;
  final String? licenseFile;
  final String? photoFile;

  const Driver({
    required this.id,
    required this.driverId,
    required this.name,
    required this.licenseNumber,
    required this.status,
    required this.totalKilometers,
    required this.apsScore,
    this.licenseFile,
    this.photoFile,
  });

  Driver copyWith({
    int? id,
    String? driverId,
    String? name,
    String? licenseNumber,
    DriverStatus? status,
    int? totalKilometers,
    double? apsScore,
    String? licenseFile,
    String? photoFile,
  }) {
    return Driver(
      id: id ?? this.id,
      driverId: driverId ?? this.driverId,
      name: name ?? this.name,
      licenseNumber: licenseNumber ?? this.licenseNumber,
      status: status ?? this.status,
      totalKilometers: totalKilometers ?? this.totalKilometers,
      apsScore: apsScore ?? this.apsScore,
      licenseFile: licenseFile ?? this.licenseFile,
      photoFile: photoFile ?? this.photoFile,
    );
  }

  @override
  List<Object?> get props => [
        id,
        driverId,
        name,
        licenseNumber,
        status,
        totalKilometers,
        apsScore,
        licenseFile,
        photoFile,
      ];
}
