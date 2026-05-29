part of 'ota_bloc.dart';

abstract class OTAState extends Equatable {
  const OTAState();

  @override
  List<Object?> get props => [];
}

class OTAInitial extends OTAState {}

class OTALoading extends OTAState {}

class OTAUploading extends OTAState {}

class OTADeploying extends OTAState {}

class OTAFilesLoaded extends OTAState {
  final List<OTAFile> files;

  const OTAFilesLoaded(this.files);

  @override
  List<Object?> get props => [files];
}

class OTAUploadSuccess extends OTAState {
  final OTAFile file;

  const OTAUploadSuccess(this.file);

  @override
  List<Object?> get props => [file];
}

class OTADeleteSuccess extends OTAState {}

class OTADeploySuccess extends OTAState {
  final List<OTADeployment> deployments;

  const OTADeploySuccess(this.deployments);

  @override
  List<Object?> get props => [deployments];
}

class OTADeploymentsLoaded extends OTAState {
  final List<OTADeployment> deployments;

  const OTADeploymentsLoaded(this.deployments);

  @override
  List<Object?> get props => [deployments];
}

class OTABackupsLoaded extends OTAState {
  final List<String> backups;

  const OTABackupsLoaded(this.backups);

  @override
  List<Object?> get props => [backups];
}

class OTARollbackSuccess extends OTAState {}

class OTACheckingUpdates extends OTAState {}

class OTAUpdatesChecked extends OTAState {
  final CheckUpdatesResult result;

  const OTAUpdatesChecked(this.result);

  @override
  List<Object?> get props => [result];
}

class OTAUpdateTriggered extends OTAState {
  final String message;

  const OTAUpdateTriggered(this.message);

  @override
  List<Object?> get props => [message];
}

class OTAError extends OTAState {
  final String message;

  const OTAError(this.message);

  @override
  List<Object?> get props => [message];
}

class OTAStatsLoaded extends OTAState {
  final DeploymentStats stats;

  const OTAStatsLoaded(this.stats);

  @override
  List<Object?> get props => [stats];
}

class OTAVersionsLoaded extends OTAState {
  final List<DeviceVersion> versions;

  const OTAVersionsLoaded(this.versions);

  @override
  List<Object?> get props => [versions];
}

class OTAAllDeploymentsLoaded extends OTAState {
  final List<OTADeployment> deployments;

  const OTAAllDeploymentsLoaded(this.deployments);

  @override
  List<Object?> get props => [deployments];
}

class OTACancelSuccess extends OTAState {}

class OTARetrySuccess extends OTAState {}

class OTARollbackTriggered extends OTAState {
  final String message;

  const OTARollbackTriggered(this.message);

  @override
  List<Object?> get props => [message];
}

class OTALatestBundleLoaded extends OTAState {
  final Map<String, dynamic> bundle;

  const OTALatestBundleLoaded(this.bundle);

  @override
  List<Object?> get props => [bundle];
}

class OTABundleUploadSuccess extends OTAState {
  final OTAFile file;

  const OTABundleUploadSuccess(this.file);

  @override
  List<Object?> get props => [file];
}
