import '../../domain/entities/device.dart';

class DeviceModel extends Device {
  const DeviceModel({
    required super.id,
    required super.deviceId,
    required super.timestamp,
    required super.deviceType,
    required super.accessToken,
    required super.ownerId,
    super.fleetId,
    super.ownerName,
    super.ownerEmail,
    super.state,
    super.firstDataAt,
    super.lastDataReceivedAt,
    required super.createdAt,
    required super.updatedAt,
  });

  static DeviceState _parseState(String? stateStr) {
    switch (stateStr) {
      case 'manufactured':
        return DeviceState.manufactured;
      case 'provisioned':
        return DeviceState.provisioned;
      case 'assigned':
        return DeviceState.assigned;
      case 'installed':
        return DeviceState.installed;
      case 'active':
        return DeviceState.active;
      case 'suspended':
        return DeviceState.suspended;
      case 'decommissioned':
        return DeviceState.decommissioned;
      case 'created': // Legacy: backward compatibility
        return DeviceState.created;
      default:
        return DeviceState.manufactured;
    }
  }

  factory DeviceModel.fromJson(Map<String, dynamic> json) {
    return DeviceModel(
      id: json['id'] as int,
      deviceId: json['device_id'] as String? ?? '',
      timestamp: json['timestamp'] as String? ?? '',
      deviceType: json['device_type'] as String? ?? '',
      accessToken: json['access_token'] as String? ?? '',
      ownerId: json['owner_id'] as int? ?? 0,
      fleetId: json['fleet_id'] as int?,
      ownerName: json['owner_name'] as String?,
      ownerEmail: json['owner_email'] as String?,
      state: _parseState(json['state'] as String?),
      firstDataAt: json['first_data_at'] != null
          ? DateTime.parse(json['first_data_at'] as String)
          : null,
      lastDataReceivedAt: json['last_data_received_at'] != null
          ? DateTime.parse(json['last_data_received_at'] as String)
          : null,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'] as String)
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'device_id': deviceId,
      'timestamp': timestamp,
      'device_type': deviceType,
      'access_token': accessToken,
      'owner_id': ownerId,
      'state': state.name,
      'first_data_at': firstDataAt?.toIso8601String(),
      'last_data_received_at': lastDataReceivedAt?.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }
}

class AssignDeviceModel extends AssignDevice {
  const AssignDeviceModel({
    required super.id,
    required super.deviceId,
    required super.userId,
    required super.accessToken,
    required super.createdAt,
  });

  factory AssignDeviceModel.fromJson(Map<String, dynamic> json) {
    return AssignDeviceModel(
      id: json['id'] as int,
      deviceId: json['device_id'] as int? ?? 0,
      userId: json['user_id'] as int? ?? 0,
      accessToken: json['access_token'] as String? ?? '',
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
    );
  }
}

class LinkedVehicleInfo {
  final int id;
  final String name;
  final String plateNumber;

  const LinkedVehicleInfo({
    required this.id,
    required this.name,
    required this.plateNumber,
  });

  factory LinkedVehicleInfo.fromJson(Map<String, dynamic> json) {
    return LinkedVehicleInfo(
      id: json['id'] as int? ?? 0,
      name: json['name'] as String? ?? '',
      plateNumber: json['plate_number'] as String? ?? '',
    );
  }
}

class UnassignDeviceInfo {
  final int deviceId;
  final String deviceString;
  final int ownerId;
  final bool isAssigned;
  final bool hasLinkedVehicle;
  final LinkedVehicleInfo? linkedVehicle;

  const UnassignDeviceInfo({
    required this.deviceId,
    required this.deviceString,
    required this.ownerId,
    required this.isAssigned,
    required this.hasLinkedVehicle,
    this.linkedVehicle,
  });

  factory UnassignDeviceInfo.fromJson(Map<String, dynamic> json) {
    return UnassignDeviceInfo(
      deviceId: json['device_id'] as int? ?? 0,
      deviceString: json['device_string'] as String? ?? '',
      ownerId: json['owner_id'] as int? ?? 0,
      isAssigned: json['is_assigned'] as bool? ?? false,
      hasLinkedVehicle: json['has_linked_vehicle'] as bool? ?? false,
      linkedVehicle: json['linked_vehicle'] != null
          ? LinkedVehicleInfo.fromJson(json['linked_vehicle'] as Map<String, dynamic>)
          : null,
    );
  }
}
