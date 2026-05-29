import 'package:equatable/equatable.dart';

/// OTA file type
enum OTAFileType {
  bundle,
  package,
  singleFile,
  config;

  static OTAFileType fromString(String value) {
    switch (value) {
      case 'bundle':
        return OTAFileType.bundle;
      case 'package':
        return OTAFileType.package;
      case 'single_file':
        return OTAFileType.singleFile;
      case 'config':
        return OTAFileType.config;
      default:
        return OTAFileType.singleFile;
    }
  }

  String toJson() {
    switch (this) {
      case OTAFileType.bundle:
        return 'bundle';
      case OTAFileType.package:
        return 'package';
      case OTAFileType.singleFile:
        return 'single_file';
      case OTAFileType.config:
        return 'config';
    }
  }
}

/// OTA deployment status
enum OTADeploymentStatus {
  pending,
  downloading,
  applying,
  migrating,
  healthCheck,
  success,
  failed,
  rolledBack,
  rollingBack;

  static OTADeploymentStatus fromString(String value) {
    switch (value) {
      case 'pending':
        return OTADeploymentStatus.pending;
      case 'downloading':
        return OTADeploymentStatus.downloading;
      case 'applying':
        return OTADeploymentStatus.applying;
      case 'migrating':
        return OTADeploymentStatus.migrating;
      case 'health_check':
        return OTADeploymentStatus.healthCheck;
      case 'success':
        return OTADeploymentStatus.success;
      case 'failed':
        return OTADeploymentStatus.failed;
      case 'rolled_back':
        return OTADeploymentStatus.rolledBack;
      case 'rolling_back':
        return OTADeploymentStatus.rollingBack;
      default:
        return OTADeploymentStatus.pending;
    }
  }

  String toJson() {
    switch (this) {
      case OTADeploymentStatus.pending:
        return 'pending';
      case OTADeploymentStatus.downloading:
        return 'downloading';
      case OTADeploymentStatus.applying:
        return 'applying';
      case OTADeploymentStatus.migrating:
        return 'migrating';
      case OTADeploymentStatus.healthCheck:
        return 'health_check';
      case OTADeploymentStatus.success:
        return 'success';
      case OTADeploymentStatus.failed:
        return 'failed';
      case OTADeploymentStatus.rolledBack:
        return 'rolled_back';
      case OTADeploymentStatus.rollingBack:
        return 'rolling_back';
    }
  }
}

/// OTA File model
class OTAFile extends Equatable {
  final int id;
  final String name;
  final String? version;
  final OTAFileType type;
  final String s3Key;
  final String? s3Url;
  final int sizeBytes;
  final String? checksum;
  final String? targetPath;
  final String? description;
  final int? uploadedBy;
  final bool hasMigration;
  final String? releaseNotes;
  final String? minVersion;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<OTADeployment> deployments;

  const OTAFile({
    required this.id,
    required this.name,
    this.version,
    required this.type,
    required this.s3Key,
    this.s3Url,
    required this.sizeBytes,
    this.checksum,
    this.targetPath,
    this.description,
    this.uploadedBy,
    this.hasMigration = false,
    this.releaseNotes,
    this.minVersion,
    required this.createdAt,
    required this.updatedAt,
    this.deployments = const [],
  });

  factory OTAFile.fromJson(Map<String, dynamic> json) {
    final deploymentsList = json['deployments'] as List<dynamic>? ?? [];
    return OTAFile(
      id: json['id'] as int? ?? 0,
      name: json['name'] as String? ?? '',
      version: json['version'] as String?,
      type: OTAFileType.fromString(json['type'] as String? ?? 'single_file'),
      s3Key: json['s3_key'] as String? ?? '',
      s3Url: json['s3_url'] as String?,
      sizeBytes: json['size_bytes'] as int? ?? 0,
      checksum: json['checksum'] as String?,
      targetPath: json['target_path'] as String?,
      description: json['description'] as String?,
      uploadedBy: json['uploaded_by'] as int?,
      hasMigration: json['has_migration'] as bool? ?? false,
      releaseNotes: json['release_notes'] as String?,
      minVersion: json['min_version'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'] as String)
          : DateTime.now(),
      deployments: deploymentsList
          .map((e) => OTADeployment.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  String get formattedSize {
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) return '${(sizeBytes / 1024).toStringAsFixed(1)} KB';
    return '${(sizeBytes / 1024 / 1024).toStringAsFixed(1)} MB';
  }

  /// Get list of device IDs that have active (in-progress) deployments
  /// Note: success, failed, and rolled_back are NOT included - allowing re-deploy
  Set<int> get deployedDeviceIds => deployments
      .where((d) => d.status == OTADeploymentStatus.pending || 
                    d.status == OTADeploymentStatus.downloading ||
                    d.status == OTADeploymentStatus.applying ||
                    d.status == OTADeploymentStatus.migrating ||
                    d.status == OTADeploymentStatus.healthCheck ||
                    d.status == OTADeploymentStatus.rollingBack)
      .map((d) => d.deviceId)
      .toSet();

  /// Check if this is a bundle type
  bool get isBundle => type == OTAFileType.bundle;

  @override
  List<Object?> get props => [id, name, version, type, s3Key, sizeBytes, deployments];
}

/// OTA Deployment model
class OTADeployment extends Equatable {
  final int id;
  final int otaFileId;
  final int deviceId;
  final OTADeploymentStatus status;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final String? errorMessage;
  final String? previousVersion;
  final int rollbackCount;
  final bool healthCheckPassed;
  final bool migrationRan;
  final DateTime createdAt;
  final OTAFile? otaFile;

  const OTADeployment({
    required this.id,
    required this.otaFileId,
    required this.deviceId,
    required this.status,
    this.startedAt,
    this.completedAt,
    this.errorMessage,
    this.previousVersion,
    this.rollbackCount = 0,
    this.healthCheckPassed = false,
    this.migrationRan = false,
    required this.createdAt,
    this.otaFile,
  });

  factory OTADeployment.fromJson(Map<String, dynamic> json) {
    return OTADeployment(
      id: json['id'] as int? ?? 0,
      otaFileId: json['ota_file_id'] as int? ?? 0,
      deviceId: json['device_id'] as int? ?? 0,
      status: OTADeploymentStatus.fromString(json['status'] as String? ?? 'pending'),
      startedAt: json['started_at'] != null
          ? DateTime.parse(json['started_at'] as String)
          : null,
      completedAt: json['completed_at'] != null
          ? DateTime.parse(json['completed_at'] as String)
          : null,
      errorMessage: json['error_message'] as String?,
      previousVersion: json['previous_version'] as String?,
      rollbackCount: json['rollback_count'] as int? ?? 0,
      healthCheckPassed: json['health_check_passed'] as bool? ?? false,
      migrationRan: json['migration_ran'] as bool? ?? false,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
      otaFile: json['ota_file'] != null
          ? OTAFile.fromJson(json['ota_file'] as Map<String, dynamic>)
          : null,
    );
  }

  /// Check if deployment can be rolled back
  bool get canRollback => status == OTADeploymentStatus.success ||
      status == OTADeploymentStatus.applying ||
      status == OTADeploymentStatus.healthCheck;

  /// Check if deployment is in progress
  bool get isInProgress => status == OTADeploymentStatus.pending ||
      status == OTADeploymentStatus.downloading ||
      status == OTADeploymentStatus.applying ||
      status == OTADeploymentStatus.migrating ||
      status == OTADeploymentStatus.healthCheck ||
      status == OTADeploymentStatus.rollingBack;

  @override
  List<Object?> get props => [id, otaFileId, deviceId, status];
}

/// Pending update info model
class PendingUpdate extends Equatable {
  final int id;
  final int deploymentId;
  final String name;
  final String? version;
  final String? targetPath;
  final String? checksum;
  final int sizeBytes;
  final String downloadUrl;

  const PendingUpdate({
    required this.id,
    required this.deploymentId,
    required this.name,
    this.version,
    this.targetPath,
    this.checksum,
    required this.sizeBytes,
    required this.downloadUrl,
  });

  factory PendingUpdate.fromJson(Map<String, dynamic> json) {
    return PendingUpdate(
      id: json['id'] as int? ?? 0,
      deploymentId: json['deployment_id'] as int? ?? 0,
      name: json['name'] as String? ?? '',
      version: json['version'] as String?,
      targetPath: json['target_path'] as String?,
      checksum: json['checksum'] as String?,
      sizeBytes: json['size_bytes'] as int? ?? 0,
      downloadUrl: json['download_url'] as String? ?? '',
    );
  }

  String get formattedSize {
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) return '${(sizeBytes / 1024).toStringAsFixed(1)} KB';
    return '${(sizeBytes / 1024 / 1024).toStringAsFixed(1)} MB';
  }

  @override
  List<Object?> get props => [id, deploymentId, name, version];
}

/// Check updates response model
class CheckUpdatesResult extends Equatable {
  final bool updatesAvailable;
  final String? currentVersion;
  final List<PendingUpdate> updates;

  const CheckUpdatesResult({
    required this.updatesAvailable,
    this.currentVersion,
    required this.updates,
  });

  factory CheckUpdatesResult.fromJson(Map<String, dynamic> json) {
    final updatesList = json['updates'] as List<dynamic>? ?? [];
    return CheckUpdatesResult(
      updatesAvailable: json['updates_available'] as bool? ?? false,
      currentVersion: json['current_version'] as String?,
      updates: updatesList.map((e) => PendingUpdate.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }

  @override
  List<Object?> get props => [updatesAvailable, currentVersion, updates];
}

/// Device version model
class DeviceVersion extends Equatable {
  final int id;
  final int deviceId;
  final String? currentVersion;
  final String? previousVersion;
  final DateTime? lastUpdateAt;
  final Map<String, String> installedFiles;
  final String healthStatus;
  final DateTime? lastHealthCheck;
  final DateTime createdAt;
  final DeviceInfo? device;

  const DeviceVersion({
    required this.id,
    required this.deviceId,
    this.currentVersion,
    this.previousVersion,
    this.lastUpdateAt,
    required this.installedFiles,
    this.healthStatus = 'unknown',
    this.lastHealthCheck,
    required this.createdAt,
    this.device,
  });

  factory DeviceVersion.fromJson(Map<String, dynamic> json) {
    Map<String, String> files = {};
    if (json['installed_files'] != null) {
      final filesJson = json['installed_files'];
      if (filesJson is Map) {
        files = filesJson.map((k, v) => MapEntry(k.toString(), v.toString()));
      } else if (filesJson is String && filesJson.isNotEmpty) {
        try {
          final parsed = Map<String, dynamic>.from(
            json['installed_files'] is String 
              ? {} 
              : json['installed_files'] as Map
          );
          files = parsed.map((k, v) => MapEntry(k.toString(), v.toString()));
        } catch (_) {}
      }
    }

    return DeviceVersion(
      id: json['id'] as int? ?? 0,
      deviceId: json['device_id'] as int? ?? 0,
      currentVersion: json['current_version'] as String?,
      previousVersion: json['previous_version'] as String?,
      lastUpdateAt: json['last_update_at'] != null
          ? DateTime.parse(json['last_update_at'] as String)
          : null,
      installedFiles: files,
      healthStatus: json['health_status'] as String? ?? 'unknown',
      lastHealthCheck: json['last_health_check'] != null
          ? DateTime.parse(json['last_health_check'] as String)
          : null,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
      device: json['device'] != null
          ? DeviceInfo.fromJson(json['device'] as Map<String, dynamic>)
          : null,
    );
  }

  /// Check if device is healthy
  bool get isHealthy => healthStatus == 'healthy';

  /// Check if device is unhealthy
  bool get isUnhealthy => healthStatus == 'unhealthy';

  @override
  List<Object?> get props => [id, deviceId, currentVersion, healthStatus];
}

/// Simple device info for version display
class DeviceInfo extends Equatable {
  final int id;
  final String deviceId;
  final String? name;

  const DeviceInfo({
    required this.id,
    required this.deviceId,
    this.name,
  });

  factory DeviceInfo.fromJson(Map<String, dynamic> json) {
    return DeviceInfo(
      id: json['id'] as int? ?? 0,
      deviceId: json['device_id'] as String? ?? '',
      name: json['name'] as String?,
    );
  }

  @override
  List<Object?> get props => [id, deviceId];
}

/// Deployment statistics model
class DeploymentStats extends Equatable {
  final int totalDeployments;
  final int pendingCount;
  final int downloadingCount;
  final int successCount;
  final int failedCount;
  final int rolledBackCount;
  final int totalOtaFiles;
  final int devicesWithVersion;

  const DeploymentStats({
    required this.totalDeployments,
    required this.pendingCount,
    required this.downloadingCount,
    required this.successCount,
    required this.failedCount,
    required this.rolledBackCount,
    required this.totalOtaFiles,
    required this.devicesWithVersion,
  });

  factory DeploymentStats.fromJson(Map<String, dynamic> json) {
    return DeploymentStats(
      totalDeployments: json['total_deployments'] as int? ?? 0,
      pendingCount: json['pending_count'] as int? ?? 0,
      downloadingCount: json['downloading_count'] as int? ?? 0,
      successCount: json['success_count'] as int? ?? 0,
      failedCount: json['failed_count'] as int? ?? 0,
      rolledBackCount: json['rolled_back_count'] as int? ?? 0,
      totalOtaFiles: json['total_ota_files'] as int? ?? 0,
      devicesWithVersion: json['devices_with_version'] as int? ?? 0,
    );
  }

  int get inProgressCount => pendingCount + downloadingCount;
  
  double get successRate {
    final completed = successCount + failedCount + rolledBackCount;
    if (completed == 0) return 0;
    return successCount / completed * 100;
  }

  @override
  List<Object?> get props => [totalDeployments, successCount, failedCount];
}
