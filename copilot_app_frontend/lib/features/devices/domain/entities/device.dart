import 'package:equatable/equatable.dart';

/// Device lifecycle states
/// LIFECYCLE FLOW:
///   1. manufactured - Physical device manufactured, MFG ID + QR printed
///   2. provisioned  - Device record created in system, linked to MFG ID
///   3. assigned     - Device assigned to a fleet owner via order
///   4. installed    - Device physically installed in vehicle
///   5. active       - Device sending valid telemetry data
///   6. suspended    - Device temporarily disabled (can be reactivated)
///   7. decommissioned - Device permanently removed from service
enum DeviceState {
  manufactured,
  provisioned,
  assigned,
  installed,
  active,
  suspended,
  decommissioned,
  created, // Deprecated: kept for backward compatibility
}

class Device extends Equatable {
  final int id;
  final String deviceId;
  final String timestamp;
  final String deviceType;
  final String accessToken;
  final int ownerId;
  final int? fleetId;
  final String? ownerName;
  final String? ownerEmail;
  final DeviceState state;
  final DateTime? firstDataAt;
  final DateTime? lastDataReceivedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Device({
    required this.id,
    required this.deviceId,
    required this.timestamp,
    required this.deviceType,
    required this.accessToken,
    required this.ownerId,
    this.fleetId,
    this.ownerName,
    this.ownerEmail,
    this.state = DeviceState.manufactured,
    this.firstDataAt,
    this.lastDataReceivedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  @override
  List<Object?> get props => [
        id,
        deviceId,
        timestamp,
        deviceType,
        accessToken,
        ownerId,
        fleetId,
        ownerName,
        ownerEmail,
        state,
        firstDataAt,
        lastDataReceivedAt,
        createdAt,
        updatedAt,
      ];
}

class AssignDevice extends Equatable {
  final int id;
  final int deviceId;
  final int userId;
  final String accessToken;
  final DateTime createdAt;

  const AssignDevice({
    required this.id,
    required this.deviceId,
    required this.userId,
    required this.accessToken,
    required this.createdAt,
  });

  @override
  List<Object?> get props => [id, deviceId, userId, accessToken, createdAt];
}
