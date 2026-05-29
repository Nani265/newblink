import '../../domain/entities/pi_device.dart';

/// Data model for quick metrics
class DeviceQuickMetricsModel extends DeviceQuickMetrics {
  const DeviceQuickMetricsModel({
    required super.cpuPercent,
    required super.cpuTemp,
    required super.memPercent,
    required super.diskPercent,
    super.hasAlert,
    super.alertType,
  });

  factory DeviceQuickMetricsModel.fromJson(Map<String, dynamic> json) {
    return DeviceQuickMetricsModel(
      cpuPercent: (json['cpu_percent'] as num?)?.toDouble() ?? 0,
      cpuTemp: (json['cpu_temp'] as num?)?.toDouble() ?? 0,
      memPercent: (json['mem_percent'] as num?)?.toDouble() ?? 0,
      diskPercent: (json['disk_percent'] as num?)?.toDouble() ?? 0,
      hasAlert: json['has_alert'] as bool? ?? false,
      alertType: json['alert_type'] as String? ?? '',
    );
  }
}

/// Data model for network info
class DeviceNetworkInfoModel extends DeviceNetworkInfo {
  const DeviceNetworkInfoModel({
    required super.hostname,
    required super.ipAddress,
    required super.interface_,
    required super.systemUptime,
  });

  factory DeviceNetworkInfoModel.fromJson(Map<String, dynamic> json) {
    return DeviceNetworkInfoModel(
      hostname: json['hostname'] as String? ?? '',
      ipAddress: json['ip_address'] as String? ?? '',
      interface_: json['interface'] as String? ?? '',
      systemUptime: json['system_uptime'] as String? ?? '',
    );
  }
}

/// Data model for device alert
class DeviceAlertModel extends DeviceAlert {
  const DeviceAlertModel({
    required super.id,
    required super.type,
    required super.metric,
    required super.value,
    required super.threshold,
    required super.message,
    required super.timestamp,
    super.acknowledged,
  });

  factory DeviceAlertModel.fromJson(Map<String, dynamic> json) {
    return DeviceAlertModel(
      id: json['id'] as String? ?? '',
      type: json['type'] as String? ?? 'warning',
      metric: json['metric'] as String? ?? '',
      value: (json['value'] as num?)?.toDouble() ?? 0,
      threshold: (json['threshold'] as num?)?.toDouble() ?? 0,
      message: json['message'] as String? ?? '',
      timestamp: json['timestamp'] as int? ?? 0,
      acknowledged: json['acknowledged'] as bool? ?? false,
    );
  }
}

/// Data model for service status
class ServiceStatusModel extends ServiceStatus {
  const ServiceStatusModel({
    required super.name,
    required super.service,
    required super.active,
    required super.enabled,
    required super.status,
    super.pid,
    super.memory,
    super.startedAt,
  });

  factory ServiceStatusModel.fromJson(Map<String, dynamic> json) {
    return ServiceStatusModel(
      name: json['name'] as String? ?? '',
      service: json['service'] as String? ?? '',
      active: json['active'] as bool? ?? false,
      enabled: json['enabled'] as bool? ?? false,
      status: json['status'] as String? ?? 'unknown',
      pid: json['pid'] as String?,
      memory: json['memory'] as String?,
      startedAt: json['started_at'] as String?,
    );
  }
}

/// Data model for file info
class FileInfoModel extends FileInfo {
  const FileInfoModel({
    required super.name,
    required super.path,
    required super.isDir,
    required super.size,
    required super.modified,
    required super.permissions,
  });

  factory FileInfoModel.fromJson(Map<String, dynamic> json) {
    return FileInfoModel(
      name: json['name'] as String? ?? '',
      path: json['path'] as String? ?? '',
      isDir: json['is_dir'] as bool? ?? false,
      size: json['size'] as int? ?? 0,
      modified: json['modified'] as int? ?? 0,
      permissions: json['permissions'] as String? ?? '',
    );
  }
}

/// Data model for OTA backup
class OtaBackupModel extends OtaBackup {
  const OtaBackupModel({
    required super.name,
    required super.size,
    required super.created,
  });

  factory OtaBackupModel.fromJson(Map<String, dynamic> json) {
    return OtaBackupModel(
      name: json['name'] as String? ?? '',
      size: json['size'] as int? ?? 0,
      created: json['created'] as int? ?? 0,
    );
  }
}

/// Data model for DMS service status
class DmsServiceStatusModel extends DmsServiceStatus {
  const DmsServiceStatusModel({
    required super.name,
    required super.active,
    required super.enabled,
    required super.status,
    super.pid,
  });

  factory DmsServiceStatusModel.fromJson(String name, Map<String, dynamic> json) {
    return DmsServiceStatusModel(
      name: name,
      active: json['active'] as bool? ?? false,
      enabled: json['enabled'] as bool? ?? false,
      status: json['status'] as String? ?? 'unknown',
      pid: json['pid'] as int?,
    );
  }
}

/// Data model for DMS services status
class DmsServicesStatusModel extends DmsServicesStatus {
  const DmsServicesStatusModel({
    required super.facial,
    required super.getGpsData,
    required super.uploadImages,
  });

  factory DmsServicesStatusModel.fromJson(Map<String, dynamic> json) {
    return DmsServicesStatusModel(
      facial: DmsServiceStatusModel.fromJson(
        'Facial',
        json['facial'] as Map<String, dynamic>? ?? {},
      ),
      getGpsData: DmsServiceStatusModel.fromJson(
        'GPS Data',
        json['get_gps_data'] as Map<String, dynamic>? ?? {},
      ),
      uploadImages: DmsServiceStatusModel.fromJson(
        'Upload Images',
        json['upload_images'] as Map<String, dynamic>? ?? {},
      ),
    );
  }
}

/// Data model for Pi device
class PiDeviceModel extends PiDevice {
  const PiDeviceModel({
    required super.id,
    required super.deviceId,
    required super.deviceType,
    required super.isOnline,
    super.lastSeen,
    required super.lastSeenAgo,
    super.gpsStatus,
    super.metrics,
    super.network,
    super.alerts,
    super.otaVersion,
    super.dmsServices,
  });

  factory PiDeviceModel.fromJson(Map<String, dynamic> json) {
    DeviceQuickMetrics? metrics;
    if (json['metrics'] != null) {
      metrics = DeviceQuickMetricsModel.fromJson(json['metrics'] as Map<String, dynamic>);
    }

    DeviceNetworkInfo? network;
    if (json['network'] != null) {
      network = DeviceNetworkInfoModel.fromJson(json['network'] as Map<String, dynamic>);
    }

    List<DeviceAlert> alerts = [];
    if (json['alerts'] != null) {
      final alertsData = json['alerts'];
      if (alertsData is List) {
        alerts = alertsData
            .map((e) => DeviceAlertModel.fromJson(e as Map<String, dynamic>))
            .toList();
      } else if (alertsData is Map && alertsData['items'] != null) {
        alerts = (alertsData['items'] as List)
            .map((e) => DeviceAlertModel.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    }

    DmsServicesStatus? dmsServices;
    if (json['dms_services'] != null) {
      dmsServices = DmsServicesStatusModel.fromJson(json['dms_services'] as Map<String, dynamic>);
    }

    return PiDeviceModel(
      id: json['id'] as int,
      deviceId: json['device_id'] as String,
      deviceType: json['device_type'] as String? ?? 'DC',
      isOnline: json['is_online'] as bool? ?? false,
      lastSeen: json['last_seen'] != null
          ? DateTime.tryParse(json['last_seen'] as String)
          : null,
      lastSeenAgo: json['last_seen_ago'] as String? ?? 'Never',
      gpsStatus: json['gps_status'] as String? ?? 'unknown',
      metrics: metrics,
      network: network,
      alerts: alerts,
      otaVersion: json['ota_version'] as String?,
      dmsServices: dmsServices,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'device_id': deviceId,
      'device_type': deviceType,
      'is_online': isOnline,
      'last_seen': lastSeen?.toIso8601String(),
      'last_seen_ago': lastSeenAgo,
      'gps_status': gpsStatus,
      'ota_version': otaVersion,
    };
  }
}

/// Data model for MQTT status
class MqttStatusModel extends MqttStatus {
  const MqttStatusModel({required super.connected});

  factory MqttStatusModel.fromJson(Map<String, dynamic> json) {
    return MqttStatusModel(
      connected: json['connected'] as bool? ?? false,
    );
  }
}

/// Data model for command result
class CommandResultModel extends CommandResult {
  final Map<String, dynamic>? data;
  final String? error;

  const CommandResultModel({
    required super.success,
    required super.message,
    this.data,
    this.error,
  });

  factory CommandResultModel.fromJson(Map<String, dynamic> json) {
    final responseData = json['data'] as Map<String, dynamic>?;
    return CommandResultModel(
      success: responseData?['success'] as bool? ?? json['success'] as bool? ?? false,
      message: responseData?['message'] as String? ?? json['message'] as String? ?? '',
      data: responseData,
      error: responseData?['error'] as String? ?? json['error'] as String?,
    );
  }
}
