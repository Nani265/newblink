import 'package:equatable/equatable.dart';

/// Quick metrics for device list display
class DeviceQuickMetrics extends Equatable {
  final double cpuPercent;
  final double cpuTemp;
  final double memPercent;
  final double diskPercent;
  final bool hasAlert;
  final String alertType; // 'warning' or 'critical'

  const DeviceQuickMetrics({
    required this.cpuPercent,
    required this.cpuTemp,
    required this.memPercent,
    required this.diskPercent,
    this.hasAlert = false,
    this.alertType = '',
  });

  bool get isCritical => alertType == 'critical';
  bool get isWarning => alertType == 'warning';

  @override
  List<Object?> get props => [cpuPercent, cpuTemp, memPercent, diskPercent, hasAlert, alertType];
}

/// Network info for device
class DeviceNetworkInfo extends Equatable {
  final String hostname;
  final String ipAddress;
  final String interface_;
  final String systemUptime;

  const DeviceNetworkInfo({
    required this.hostname,
    required this.ipAddress,
    required this.interface_,
    required this.systemUptime,
  });

  @override
  List<Object?> get props => [hostname, ipAddress, interface_, systemUptime];
}

/// Alert entity
class DeviceAlert extends Equatable {
  final String id;
  final String type; // 'warning' or 'critical'
  final String metric; // 'cpu', 'memory', 'disk', 'temperature'
  final double value;
  final double threshold;
  final String message;
  final int timestamp;
  final bool acknowledged;

  const DeviceAlert({
    required this.id,
    required this.type,
    required this.metric,
    required this.value,
    required this.threshold,
    required this.message,
    required this.timestamp,
    this.acknowledged = false,
  });

  bool get isCritical => type == 'critical';
  bool get isWarning => type == 'warning';

  @override
  List<Object?> get props => [id, type, metric, value, threshold, message, timestamp, acknowledged];
}

/// Service status entity
class ServiceStatus extends Equatable {
  final String name;
  final String service;
  final bool active;
  final bool enabled;
  final String status;
  final String? pid;
  final String? memory;
  final String? startedAt;

  const ServiceStatus({
    required this.name,
    required this.service,
    required this.active,
    required this.enabled,
    required this.status,
    this.pid,
    this.memory,
    this.startedAt,
  });

  @override
  List<Object?> get props => [name, service, active, enabled, status, pid, memory, startedAt];
}

/// File info entity
class FileInfo extends Equatable {
  final String name;
  final String path;
  final bool isDir;
  final int size;
  final int modified;
  final String permissions;

  const FileInfo({
    required this.name,
    required this.path,
    required this.isDir,
    required this.size,
    required this.modified,
    required this.permissions,
  });

  String get sizeFormatted {
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(1)} KB';
    if (size < 1024 * 1024 * 1024) return '${(size / 1024 / 1024).toStringAsFixed(1)} MB';
    return '${(size / 1024 / 1024 / 1024).toStringAsFixed(1)} GB';
  }

  @override
  List<Object?> get props => [name, path, isDir, size, modified, permissions];
}

/// OTA backup info
class OtaBackup extends Equatable {
  final String name;
  final int size;
  final int created;

  const OtaBackup({
    required this.name,
    required this.size,
    required this.created,
  });

  @override
  List<Object?> get props => [name, size, created];
}

/// DMS Service status for a single service
class DmsServiceStatus extends Equatable {
  final String name;
  final bool active;
  final bool enabled;
  final String status;
  final int? pid;

  const DmsServiceStatus({
    required this.name,
    required this.active,
    required this.enabled,
    required this.status,
    this.pid,
  });

  @override
  List<Object?> get props => [name, active, enabled, status, pid];
}

/// DMS Services status (facial, get_gps_data, upload_images)
class DmsServicesStatus extends Equatable {
  final DmsServiceStatus facial;
  final DmsServiceStatus getGpsData;
  final DmsServiceStatus uploadImages;

  const DmsServicesStatus({
    required this.facial,
    required this.getGpsData,
    required this.uploadImages,
  });

  int get runningCount => [facial, getGpsData, uploadImages].where((s) => s.active).length;
  int get totalCount => 3;
  bool get allRunning => runningCount == totalCount;
  bool get anyRunning => runningCount > 0;

  @override
  List<Object?> get props => [facial, getGpsData, uploadImages];
}

/// Entity representing a Pi device with its status
class PiDevice extends Equatable {
  final int id;
  final String deviceId;
  final String deviceType;
  final bool isOnline;
  final DateTime? lastSeen;
  final String lastSeenAgo;
  final String gpsStatus;
  final DeviceQuickMetrics? metrics;
  final DeviceNetworkInfo? network;
  final List<DeviceAlert> alerts;
  final String? otaVersion;
  final DmsServicesStatus? dmsServices;

  const PiDevice({
    required this.id,
    required this.deviceId,
    required this.deviceType,
    required this.isOnline,
    this.lastSeen,
    required this.lastSeenAgo,
    this.gpsStatus = 'unknown',
    this.metrics,
    this.network,
    this.alerts = const [],
    this.otaVersion,
    this.dmsServices,
  });
  
  bool get isGpsRunning => dmsServices?.getGpsData.active ?? false;
  bool get hasAlert => metrics?.hasAlert ?? alerts.isNotEmpty;
  bool get isCritical => metrics?.isCritical ?? alerts.any((a) => a.isCritical);
  bool get isWarning => metrics?.isWarning ?? alerts.any((a) => a.isWarning);
  int get alertCount => alerts.length;

  @override
  List<Object?> get props => [id, deviceId, deviceType, isOnline, lastSeen, lastSeenAgo, gpsStatus, metrics, network, alerts, otaVersion, dmsServices];
}

/// Entity representing MQTT connection status
class MqttStatus extends Equatable {
  final bool connected;

  const MqttStatus({required this.connected});

  @override
  List<Object?> get props => [connected];
}

/// Entity representing a command result
class CommandResult extends Equatable {
  final bool success;
  final String message;

  const CommandResult({
    required this.success,
    required this.message,
  });

  @override
  List<Object?> get props => [success, message];
}

/// Available commands for Pi devices
enum PiCommand {
  // Device commands
  ping('ping', 'Ping', 'Check if device is responding', PiCommandCategory.device),
  status('status', 'Get Status', 'Get current device status', PiCommandCategory.device),
  getConfig('get_config', 'Get Config', 'Get device configuration', PiCommandCategory.device),
  getStats('get_stats', 'Get Stats', 'Get device statistics', PiCommandCategory.device),
  systemInfo('system_info', 'System Info', 'Get comprehensive system info', PiCommandCategory.device),
  networkInfo('network_info', 'Network Info', 'Get network information', PiCommandCategory.device),
  diskInfo('disk_info', 'Disk Info', 'Get disk partition info', PiCommandCategory.device),
  processList('process_list', 'Processes', 'Get running processes', PiCommandCategory.device),
  reboot('reboot', 'Reboot', 'Restart the device', PiCommandCategory.device),
  shutdown('shutdown', 'Shutdown', 'Shutdown the device', PiCommandCategory.device),
  
  // Service commands (generic)
  listServices('list_services', 'List Services', 'List all managed services', PiCommandCategory.services),
  serviceStatus('service_status', 'Service Status', 'Get service status', PiCommandCategory.services),
  startService('start_service', 'Start Service', 'Start a service', PiCommandCategory.services),
  stopService('stop_service', 'Stop Service', 'Stop a service', PiCommandCategory.services),
  restartService('restart_service', 'Restart Service', 'Restart a service', PiCommandCategory.services),
  enableService('enable_service', 'Enable Service', 'Enable service on boot', PiCommandCategory.services),
  disableService('disable_service', 'Disable Service', 'Disable service on boot', PiCommandCategory.services),
  
  // DMS (Driver Monitoring System) batch commands
  dmsStatus('dms_status', 'DMS Status', 'Get all DMS services status', PiCommandCategory.services),
  startAllDms('start_all_dms', 'Start All DMS', 'Start all DMS services', PiCommandCategory.services),
  stopAllDms('stop_all_dms', 'Stop All DMS', 'Stop all DMS services', PiCommandCategory.services),
  restartAllDms('restart_all_dms', 'Restart All DMS', 'Restart all DMS services', PiCommandCategory.services),
  
  // Individual DMS service commands - Facial
  startFacial('start_facial', 'Start Facial', 'Start facial detection service', PiCommandCategory.services),
  stopFacial('stop_facial', 'Stop Facial', 'Stop facial detection service', PiCommandCategory.services),
  restartFacial('restart_facial', 'Restart Facial', 'Restart facial detection service', PiCommandCategory.services),
  
  // Individual DMS service commands - GPS Data
  startGpsData('start_gps_data', 'Start GPS Data', 'Start GPS data service', PiCommandCategory.services),
  stopGpsData('stop_gps_data', 'Stop GPS Data', 'Stop GPS data service', PiCommandCategory.services),
  restartGpsData('restart_gps_data', 'Restart GPS Data', 'Restart GPS data service', PiCommandCategory.services),
  
  // Individual DMS service commands - Upload Images
  startUploader('start_uploader', 'Start Uploader', 'Start image uploader service', PiCommandCategory.services),
  stopUploader('stop_uploader', 'Stop Uploader', 'Stop image uploader service', PiCommandCategory.services),
  restartUploader('restart_uploader', 'Restart Uploader', 'Restart image uploader service', PiCommandCategory.services),
  
  // GPS Tracker service commands (legacy/shortcuts)
  startGps('start_gps', 'Start GPS', 'Start GPS tracking service', PiCommandCategory.gpsService),
  stopGps('stop_gps', 'Stop GPS', 'Stop GPS tracking service', PiCommandCategory.gpsService),
  restartGps('restart_gps', 'Restart GPS', 'Restart GPS tracking service', PiCommandCategory.gpsService),
  enableGps('enable_gps', 'Enable GPS', 'Enable GPS on boot', PiCommandCategory.gpsService),
  disableGps('disable_gps', 'Disable GPS', 'Disable GPS on boot', PiCommandCategory.gpsService),
  
  // Alert commands
  getAlerts('get_alerts', 'Get Alerts', 'Get active alerts', PiCommandCategory.alerts),
  getAlertHistory('get_alert_history', 'Alert History', 'Get alert history', PiCommandCategory.alerts),
  acknowledgeAlert('acknowledge_alert', 'Acknowledge', 'Acknowledge an alert', PiCommandCategory.alerts),
  clearAlerts('clear_alerts', 'Clear Alerts', 'Clear all active alerts', PiCommandCategory.alerts),
  getThresholds('get_thresholds', 'Get Thresholds', 'Get alert thresholds', PiCommandCategory.alerts),
  setThresholds('set_thresholds', 'Set Thresholds', 'Update alert thresholds', PiCommandCategory.alerts),
  
  // File management commands
  listFiles('list_files', 'List Files', 'List files in directory', PiCommandCategory.files),
  readFile('read_file', 'Read File', 'Read file contents', PiCommandCategory.files),
  writeFile('write_file', 'Write File', 'Write content to file', PiCommandCategory.files),
  deleteFile('delete_file', 'Delete File', 'Delete file or directory', PiCommandCategory.files),
  uploadFile('upload_file', 'Upload File', 'Upload file to Pi', PiCommandCategory.files),
  downloadFile('download_file', 'Download File', 'Download file from Pi', PiCommandCategory.files),
  
  // Shell commands
  shellExec('shell_exec', 'Execute Command', 'Execute shell command', PiCommandCategory.shell),
  shellScript('shell_script', 'Run Script', 'Execute multi-line script', PiCommandCategory.shell),
  
  // OTA commands
  otaStatus('ota_status', 'OTA Status', 'Get OTA update status', PiCommandCategory.ota),
  otaCheck('ota_check', 'Check Updates', 'Check for updates', PiCommandCategory.ota),
  otaDownload('ota_download', 'Download Update', 'Download and apply OTA update', PiCommandCategory.ota),
  otaPrepare('ota_prepare', 'Prepare Update', 'Prepare update package', PiCommandCategory.ota),
  otaApply('ota_apply', 'Apply Update', 'Apply prepared update', PiCommandCategory.ota),
  otaRollback('ota_rollback', 'Rollback', 'Rollback to backup', PiCommandCategory.ota),
  otaListBackups('ota_list_backups', 'List Backups', 'List available backups', PiCommandCategory.ota),
  otaCleanup('ota_cleanup', 'Cleanup Backups', 'Clean old backups', PiCommandCategory.ota),
  
  // Config commands
  configGet('config_get', 'Get Config', 'Get config value(s)', PiCommandCategory.config),
  configSet('config_set', 'Set Config', 'Set config value', PiCommandCategory.config),
  configDelete('config_delete', 'Delete Config', 'Delete config key', PiCommandCategory.config),
  configReset('config_reset', 'Reset Config', 'Reset all config', PiCommandCategory.config),
  
  // Logs commands
  getLogs('get_logs', 'View Logs', 'View recent service logs', PiCommandCategory.logs);

  final String value;
  final String label;
  final String description;
  final PiCommandCategory category;

  const PiCommand(this.value, this.label, this.description, this.category);
  
  bool get isDangerous => this == reboot || this == shutdown || this == stopGps || 
      this == disableGps || this == stopService || this == disableService ||
      this == deleteFile || this == configReset || this == otaApply || this == otaRollback ||
      this == stopAllDms;
}

enum PiCommandCategory {
  device('Device Control'),
  services('Service Management'),
  gpsService('GPS Tracker'),
  alerts('Alerts'),
  files('File Management'),
  shell('Shell'),
  ota('OTA Updates'),
  config('Configuration'),
  logs('Diagnostics');
  
  final String label;
  const PiCommandCategory(this.label);
}
