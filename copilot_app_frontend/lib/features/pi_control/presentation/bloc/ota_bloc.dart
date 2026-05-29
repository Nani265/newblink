import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';

import '../../data/datasources/ota_remote_datasource.dart';
import '../../data/datasources/pi_control_remote_datasource.dart';
import '../../data/models/ota_models.dart';
import '../../domain/entities/pi_device.dart';

part 'ota_event.dart';
part 'ota_state.dart';

class OTABloc extends Bloc<OTAEvent, OTAState> {
  final OTARemoteDataSource _dataSource;
  final PiControlRemoteDataSourceImpl _piControlDataSource;

  OTABloc(this._dataSource, this._piControlDataSource) : super(OTAInitial()) {
    on<LoadOTAFiles>(_onLoadOTAFiles);
    on<UploadOTAFile>(_onUploadOTAFile);
    on<DeleteOTAFile>(_onDeleteOTAFile);
    on<DeployOTAFile>(_onDeployOTAFile);
    on<LoadDeployments>(_onLoadDeployments);
    on<LoadBackups>(_onLoadBackups);
    on<RollbackOTA>(_onRollbackOTA);
    on<CheckForUpdates>(_onCheckForUpdates);
    on<TriggerUpdate>(_onTriggerUpdate);
    on<LoadDeploymentStats>(_onLoadDeploymentStats);
    on<LoadAllDeviceVersions>(_onLoadAllDeviceVersions);
    on<LoadAllDeployments>(_onLoadAllDeployments);
    on<CancelDeployment>(_onCancelDeployment);
    on<RetryDeployment>(_onRetryDeployment);
    on<TriggerRollback>(_onTriggerRollback);
    on<LoadLatestBundle>(_onLoadLatestBundle);
    on<UploadOTABundle>(_onUploadOTABundle);
  }

  Future<void> _onLoadOTAFiles(LoadOTAFiles event, Emitter<OTAState> emit) async {
    emit(OTALoading());
    try {
      final files = await _dataSource.getOTAFiles(page: event.page, pageSize: event.pageSize);
      emit(OTAFilesLoaded(files));
    } catch (e) {
      emit(OTAError(e.toString()));
    }
  }

  Future<void> _onUploadOTAFile(UploadOTAFile event, Emitter<OTAState> emit) async {
    emit(OTAUploading());
    try {
      final file = await _dataSource.uploadOTAFile(
        filePath: event.filePath,
        fileBytes: event.fileBytes,
        filename: event.filename,
        version: event.version,
        type: event.type,
        targetPath: event.targetPath,
        description: event.description,
      );
      if (file != null) {
        emit(OTAUploadSuccess(file));
        add(const LoadOTAFiles());
      } else {
        emit(const OTAError('Failed to upload file'));
      }
    } catch (e) {
      emit(OTAError(e.toString()));
    }
  }

  Future<void> _onDeleteOTAFile(DeleteOTAFile event, Emitter<OTAState> emit) async {
    emit(OTALoading());
    try {
      final success = await _dataSource.deleteOTAFile(event.id);
      if (success) {
        emit(OTADeleteSuccess());
        add(const LoadOTAFiles());
      } else {
        emit(const OTAError('Failed to delete file'));
      }
    } catch (e) {
      emit(OTAError(e.toString()));
    }
  }

  Future<void> _onDeployOTAFile(DeployOTAFile event, Emitter<OTAState> emit) async {
    emit(OTADeploying());
    try {
      final deployments = await _dataSource.deployOTA(
        otaFileId: event.otaFileId,
        deviceIds: event.deviceIds,
      );
      emit(OTADeploySuccess(deployments));
    } catch (e) {
      emit(OTAError(e.toString()));
    }
  }

  Future<void> _onLoadDeployments(LoadDeployments event, Emitter<OTAState> emit) async {
    emit(OTALoading());
    try {
      final deployments = await _dataSource.getDeployments(
        deviceId: event.deviceId,
        page: event.page,
        pageSize: event.pageSize,
      );
      emit(OTADeploymentsLoaded(deployments));
    } catch (e) {
      emit(OTAError(e.toString()));
    }
  }

  Future<void> _onLoadBackups(LoadBackups event, Emitter<OTAState> emit) async {
    emit(OTALoading());
    try {
      print('OTABloc: Loading backups for device ${event.deviceId}');
      
      // Send command (this is async - just sends MQTT message)
      final sendResult = await _piControlDataSource.sendCommand(
        event.deviceId,
        PiCommand.otaListBackups,
      );
      print('OTABloc: Command sent: ${sendResult.success}');
      
      if (!sendResult.success) {
        emit(OTAError(sendResult.error ?? 'Failed to send command'));
        return;
      }
      
      // Poll for response (Pi responds async via MQTT)
      for (int i = 0; i < 10; i++) {
        await Future.delayed(const Duration(milliseconds: 500));
        
        final response = await _piControlDataSource.getCommandResponse(event.deviceId);
        print('OTABloc: Poll $i - response: ${response?.response}');
        
        if (response != null && response.command == 'ota_list_backups') {
          final responseData = response.response;
          if (responseData['success'] == true) {
            final backupsList = responseData['backups'] as List<dynamic>?;
            final backups = backupsList?.map((b) {
              if (b is Map) return b['name']?.toString() ?? b.toString();
              return b.toString();
            }).toList() ?? [];
            print('OTABloc: Found ${backups.length} backups: $backups');
            emit(OTABackupsLoaded(backups));
            return;
          } else {
            emit(OTAError(responseData['error']?.toString() ?? 'Failed to list backups'));
            return;
          }
        }
      }
      
      emit(const OTAError('Timeout waiting for device response'));
    } catch (e, stack) {
      print('OTABloc: Exception - $e\n$stack');
      emit(OTAError(e.toString()));
    }
  }

  Future<void> _onRollbackOTA(RollbackOTA event, Emitter<OTAState> emit) async {
    emit(OTALoading());
    try {
      final response = await _piControlDataSource.sendCommand(
        event.deviceId,
        PiCommand.otaRollback,
        params: {
          'backup_name': event.backupName,
          'target_dir': event.targetDir,
        },
      );
      if (response.success) {
        emit(OTARollbackSuccess());
      } else {
        emit(OTAError(response.error ?? 'Rollback failed'));
      }
    } catch (e) {
      emit(OTAError(e.toString()));
    }
  }

  Future<void> _onCheckForUpdates(CheckForUpdates event, Emitter<OTAState> emit) async {
    emit(OTACheckingUpdates());
    try {
      final result = await _dataSource.checkUpdates(
        deviceId: event.deviceId,
        currentVersion: event.currentVersion,
      );
      if (result != null) {
        emit(OTAUpdatesChecked(result));
      } else {
        emit(const OTAError('Failed to check for updates'));
      }
    } catch (e) {
      emit(OTAError(e.toString()));
    }
  }

  Future<void> _onTriggerUpdate(TriggerUpdate event, Emitter<OTAState> emit) async {
    emit(OTALoading());
    try {
      // Send OTA download command to device via MQTT
      final response = await _piControlDataSource.sendCommand(
        event.deviceDbId,
        PiCommand.otaDownload,
        params: {
          'deployment_id': event.update.deploymentId,
          'download_url': event.update.downloadUrl,
          'filename': event.update.name,
          'target_path': event.update.targetPath,
          'checksum': event.update.checksum,
          'size_bytes': event.update.sizeBytes,
        },
      );
      if (response.success) {
        emit(OTAUpdateTriggered('Update started for ${event.update.name}'));
      } else {
        emit(OTAError(response.error ?? 'Failed to trigger update'));
      }
    } catch (e) {
      emit(OTAError(e.toString()));
    }
  }

  Future<void> _onLoadDeploymentStats(LoadDeploymentStats event, Emitter<OTAState> emit) async {
    try {
      final stats = await _dataSource.getDeploymentStats();
      if (stats != null) {
        emit(OTAStatsLoaded(stats));
      }
    } catch (e) {
      emit(OTAError(e.toString()));
    }
  }

  Future<void> _onLoadAllDeviceVersions(LoadAllDeviceVersions event, Emitter<OTAState> emit) async {
    try {
      final versions = await _dataSource.getAllDeviceVersions(
        page: event.page,
        pageSize: event.pageSize,
      );
      emit(OTAVersionsLoaded(versions));
    } catch (e) {
      emit(OTAError(e.toString()));
    }
  }

  Future<void> _onLoadAllDeployments(LoadAllDeployments event, Emitter<OTAState> emit) async {
    try {
      final deployments = await _dataSource.getAllDeployments(
        page: event.page,
        pageSize: event.pageSize,
        status: event.status,
      );
      emit(OTAAllDeploymentsLoaded(deployments));
    } catch (e) {
      emit(OTAError(e.toString()));
    }
  }

  Future<void> _onCancelDeployment(CancelDeployment event, Emitter<OTAState> emit) async {
    try {
      final success = await _dataSource.cancelDeployment(event.deploymentId);
      if (success) {
        emit(OTACancelSuccess());
        add(const LoadAllDeployments());
      } else {
        emit(const OTAError('Failed to cancel deployment'));
      }
    } catch (e) {
      emit(OTAError(e.toString()));
    }
  }

  Future<void> _onRetryDeployment(RetryDeployment event, Emitter<OTAState> emit) async {
    try {
      final success = await _dataSource.retryDeployment(event.deploymentId);
      if (success) {
        emit(OTARetrySuccess());
        add(const LoadAllDeployments());
      } else {
        emit(const OTAError('Failed to retry deployment'));
      }
    } catch (e) {
      emit(OTAError(e.toString()));
    }
  }

  Future<void> _onTriggerRollback(TriggerRollback event, Emitter<OTAState> emit) async {
    emit(OTALoading());
    try {
      final success = await _dataSource.triggerRollback(event.deploymentId);
      if (success) {
        emit(const OTARollbackTriggered('Rollback initiated successfully'));
        add(const LoadAllDeployments());
      } else {
        emit(const OTAError('Failed to trigger rollback'));
      }
    } catch (e) {
      emit(OTAError(e.toString()));
    }
  }

  Future<void> _onLoadLatestBundle(LoadLatestBundle event, Emitter<OTAState> emit) async {
    emit(OTALoading());
    try {
      final bundle = await _dataSource.getLatestBundle();
      if (bundle != null) {
        emit(OTALatestBundleLoaded(bundle));
      } else {
        emit(const OTAError('No bundles found'));
      }
    } catch (e) {
      emit(OTAError(e.toString()));
    }
  }

  Future<void> _onUploadOTABundle(UploadOTABundle event, Emitter<OTAState> emit) async {
    emit(OTAUploading());
    try {
      final file = await _dataSource.uploadOTABundle(
        filePath: event.filePath,
        fileBytes: event.fileBytes,
        filename: event.filename,
        version: event.version,
        targetPath: event.targetPath,
        description: event.description,
        releaseNotes: event.releaseNotes,
        minVersion: event.minVersion,
        hasMigration: event.hasMigration,
      );
      if (file != null) {
        emit(OTABundleUploadSuccess(file));
        add(const LoadOTAFiles());
      } else {
        emit(const OTAError('Failed to upload bundle'));
      }
    } catch (e) {
      emit(OTAError(e.toString()));
    }
  }
}
