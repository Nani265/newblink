part of 'ota_bloc.dart';

abstract class OTAEvent extends Equatable {
  const OTAEvent();

  @override
  List<Object?> get props => [];
}

class LoadOTAFiles extends OTAEvent {
  final int page;
  final int pageSize;

  const LoadOTAFiles({this.page = 1, this.pageSize = 20});

  @override
  List<Object?> get props => [page, pageSize];
}

class UploadOTAFile extends OTAEvent {
  final String? filePath;
  final Uint8List? fileBytes;
  final String filename;
  final String? version;
  final String type;
  final String? targetPath;
  final String? description;

  const UploadOTAFile({
    this.filePath,
    this.fileBytes,
    required this.filename,
    this.version,
    required this.type,
    this.targetPath,
    this.description,
  });

  @override
  List<Object?> get props => [filePath, fileBytes, filename, version, type, targetPath, description];
}

class DeleteOTAFile extends OTAEvent {
  final int id;

  const DeleteOTAFile(this.id);

  @override
  List<Object?> get props => [id];
}

class DeployOTAFile extends OTAEvent {
  final int otaFileId;
  final List<int> deviceIds;

  const DeployOTAFile({
    required this.otaFileId,
    required this.deviceIds,
  });

  @override
  List<Object?> get props => [otaFileId, deviceIds];
}

class LoadDeployments extends OTAEvent {
  final int deviceId;
  final int page;
  final int pageSize;

  const LoadDeployments({
    required this.deviceId,
    this.page = 1,
    this.pageSize = 20,
  });

  @override
  List<Object?> get props => [deviceId, page, pageSize];
}

class LoadBackups extends OTAEvent {
  final int deviceId;

  const LoadBackups({required this.deviceId});

  @override
  List<Object?> get props => [deviceId];
}

class RollbackOTA extends OTAEvent {
  final int deviceId;
  final String backupName;
  final String targetDir;

  const RollbackOTA({
    required this.deviceId,
    required this.backupName,
    required this.targetDir,
  });

  @override
  List<Object?> get props => [deviceId, backupName, targetDir];
}

class CheckForUpdates extends OTAEvent {
  final String deviceId;
  final String? currentVersion;

  const CheckForUpdates({
    required this.deviceId,
    this.currentVersion,
  });

  @override
  List<Object?> get props => [deviceId, currentVersion];
}

class TriggerUpdate extends OTAEvent {
  final int deviceDbId;
  final PendingUpdate update;

  const TriggerUpdate({
    required this.deviceDbId,
    required this.update,
  });

  @override
  List<Object?> get props => [deviceDbId, update];
}

class LoadDeploymentStats extends OTAEvent {
  const LoadDeploymentStats();
}

class LoadAllDeviceVersions extends OTAEvent {
  final int page;
  final int pageSize;

  const LoadAllDeviceVersions({this.page = 1, this.pageSize = 50});

  @override
  List<Object?> get props => [page, pageSize];
}

class LoadAllDeployments extends OTAEvent {
  final int page;
  final int pageSize;
  final String? status;

  const LoadAllDeployments({this.page = 1, this.pageSize = 20, this.status});

  @override
  List<Object?> get props => [page, pageSize, status];
}

class CancelDeployment extends OTAEvent {
  final int deploymentId;

  const CancelDeployment({required this.deploymentId});

  @override
  List<Object?> get props => [deploymentId];
}

class RetryDeployment extends OTAEvent {
  final int deploymentId;

  const RetryDeployment({required this.deploymentId});

  @override
  List<Object?> get props => [deploymentId];
}

class TriggerRollback extends OTAEvent {
  final int deploymentId;

  const TriggerRollback({required this.deploymentId});

  @override
  List<Object?> get props => [deploymentId];
}

class LoadLatestBundle extends OTAEvent {
  const LoadLatestBundle();
}

class UploadOTABundle extends OTAEvent {
  final String? filePath;
  final Uint8List? fileBytes;
  final String filename;
  final String version;
  final String? targetPath;
  final String? description;
  final String? releaseNotes;
  final String? minVersion;
  final bool hasMigration;

  const UploadOTABundle({
    this.filePath,
    this.fileBytes,
    required this.filename,
    required this.version,
    this.targetPath,
    this.description,
    this.releaseNotes,
    this.minVersion,
    this.hasMigration = false,
  });

  @override
  List<Object?> get props => [filePath, fileBytes, filename, version, targetPath, description, releaseNotes, minVersion, hasMigration];
}
