import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../../core/network/api_client.dart';
import '../models/ota_models.dart';

class OTARemoteDataSource {
  final ApiClient _apiClient;

  OTARemoteDataSource(this._apiClient);

  Future<List<OTAFile>> getOTAFiles({int page = 1, int pageSize = 20}) async {
    final response = await _apiClient.get(
      '/ota/files',
      queryParameters: {'page': page.toString(), 'page_size': pageSize.toString()},
    );

    if (response['success'] == true && response['data'] != null) {
      final List<dynamic> data = response['data'] as List<dynamic>;
      return data.map((e) => OTAFile.fromJson(e as Map<String, dynamic>)).toList();
    }
    return [];
  }

  Future<OTAFile?> getOTAFile(int id) async {
    final response = await _apiClient.get('/ota/files/$id');

    if (response['success'] == true && response['data'] != null) {
      return OTAFile.fromJson(response['data'] as Map<String, dynamic>);
    }
    return null;
  }

  Future<String?> getDownloadUrl(int id) async {
    final response = await _apiClient.get('/ota/files/$id/download');

    if (response['success'] == true) {
      return response['download_url'] as String?;
    }
    return null;
  }

  Future<OTAFile?> uploadOTAFile({
    String? filePath,
    Uint8List? fileBytes,
    required String filename,
    String? version,
    required String type,
    String? targetPath,
    String? description,
  }) async {
    MultipartFile multipartFile;
    
    if (fileBytes != null) {
      // Web platform - use bytes
      multipartFile = MultipartFile.fromBytes(fileBytes, filename: filename);
    } else if (filePath != null) {
      // Native platform - use file path
      multipartFile = await MultipartFile.fromFile(filePath, filename: filename);
    } else {
      throw Exception('Either filePath or fileBytes must be provided');
    }
    
    final formData = FormData.fromMap({
      'file': multipartFile,
      if (version != null) 'version': version,
      'type': type,
      if (targetPath != null) 'target_path': targetPath,
      if (description != null) 'description': description,
    });

    final response = await _apiClient.dio.post('/ota/upload', data: formData);

    if (response.statusCode == 200 && response.data != null) {
      final data = response.data as Map<String, dynamic>;
      if (data['success'] == true && data['data'] != null) {
        return OTAFile.fromJson(data['data'] as Map<String, dynamic>);
      }
    }
    return null;
  }

  Future<bool> deleteOTAFile(int id) async {
    final response = await _apiClient.delete('/ota/files/$id');
    return response['success'] == true;
  }

  Future<List<OTADeployment>> deployOTA({
    required int otaFileId,
    required List<int> deviceIds,
  }) async {
    final response = await _apiClient.post('/ota/deploy', data: {
      'ota_file_id': otaFileId,
      'device_ids': deviceIds,
    });

    if (response['success'] == true && response['deployments'] != null) {
      final List<dynamic> data = response['deployments'] as List<dynamic>;
      return data.map((e) => OTADeployment.fromJson(e as Map<String, dynamic>)).toList();
    }
    return [];
  }

  Future<List<OTADeployment>> getDeployments({
    required int deviceId,
    int page = 1,
    int pageSize = 20,
  }) async {
    final response = await _apiClient.get(
      '/ota/deployments',
      queryParameters: {
        'device_id': deviceId.toString(),
        'page': page.toString(),
        'page_size': pageSize.toString(),
      },
    );

    if (response['success'] == true && response['data'] != null) {
      final List<dynamic> data = response['data'] as List<dynamic>;
      return data.map((e) => OTADeployment.fromJson(e as Map<String, dynamic>)).toList();
    }
    return [];
  }

  Future<DeviceVersion?> getDeviceVersion(int deviceId) async {
    final response = await _apiClient.get('/ota/devices/$deviceId/version');

    if (response['success'] == true && response['data'] != null) {
      return DeviceVersion.fromJson(response['data'] as Map<String, dynamic>);
    }
    return null;
  }

  /// Check for pending updates for a device
  Future<CheckUpdatesResult?> checkUpdates({
    required String deviceId,
    String? currentVersion,
  }) async {
    final response = await _apiClient.get(
      '/auth/ota/check-updates',
      queryParameters: {
        'device_id': deviceId,
        if (currentVersion != null) 'current_version': currentVersion,
      },
    );

    if (response['success'] == true) {
      return CheckUpdatesResult.fromJson(response);
    }
    return null;
  }

  /// Get deployment statistics
  Future<DeploymentStats?> getDeploymentStats() async {
    final response = await _apiClient.get('/ota/stats');

    if (response['success'] == true && response['data'] != null) {
      return DeploymentStats.fromJson(response['data'] as Map<String, dynamic>);
    }
    return null;
  }

  /// Get all device versions
  Future<List<DeviceVersion>> getAllDeviceVersions({int page = 1, int pageSize = 50}) async {
    final response = await _apiClient.get(
      '/ota/versions',
      queryParameters: {'page': page.toString(), 'page_size': pageSize.toString()},
    );

    if (response['success'] == true && response['data'] != null) {
      final List<dynamic> data = response['data'] as List<dynamic>;
      return data.map((e) => DeviceVersion.fromJson(e as Map<String, dynamic>)).toList();
    }
    return [];
  }

  /// Get all deployments with optional status filter
  Future<List<OTADeployment>> getAllDeployments({
    int page = 1,
    int pageSize = 20,
    String? status,
  }) async {
    final response = await _apiClient.get(
      '/ota/all-deployments',
      queryParameters: {
        'page': page.toString(),
        'page_size': pageSize.toString(),
        if (status != null) 'status': status,
      },
    );

    if (response['success'] == true && response['data'] != null) {
      final List<dynamic> data = response['data'] as List<dynamic>;
      return data.map((e) => OTADeployment.fromJson(e as Map<String, dynamic>)).toList();
    }
    return [];
  }

  /// Cancel a pending deployment
  Future<bool> cancelDeployment(int deploymentId) async {
    final response = await _apiClient.post('/ota/deployments/$deploymentId/cancel');
    return response['success'] == true;
  }

  /// Retry a failed deployment
  Future<bool> retryDeployment(int deploymentId) async {
    final response = await _apiClient.post('/ota/deployments/$deploymentId/retry');
    return response['success'] == true;
  }

  /// Bulk deploy to multiple devices
  Future<Map<String, dynamic>> bulkDeploy({
    required int otaFileId,
    required List<int> deviceIds,
    String? priority,
  }) async {
    final response = await _apiClient.post('/ota/bulk-deploy', data: {
      'ota_file_id': otaFileId,
      'device_ids': deviceIds,
      if (priority != null) 'priority': priority,
    });

    return response;
  }

  /// Trigger rollback for a deployment
  Future<bool> triggerRollback(int deploymentId) async {
    final response = await _apiClient.post('/ota/deployments/$deploymentId/rollback');
    return response['success'] == true;
  }

  /// Get latest bundle version
  Future<Map<String, dynamic>?> getLatestBundle() async {
    final response = await _apiClient.get('/ota/bundles/latest');

    if (response['success'] == true && response['data'] != null) {
      return response['data'] as Map<String, dynamic>;
    }
    return null;
  }

  /// Upload OTA bundle with migration and release notes
  Future<OTAFile?> uploadOTABundle({
    String? filePath,
    Uint8List? fileBytes,
    required String filename,
    required String version,
    String? targetPath,
    String? description,
    String? releaseNotes,
    String? minVersion,
    bool hasMigration = false,
  }) async {
    MultipartFile multipartFile;
    
    if (fileBytes != null) {
      multipartFile = MultipartFile.fromBytes(fileBytes, filename: filename);
    } else if (filePath != null) {
      multipartFile = await MultipartFile.fromFile(filePath, filename: filename);
    } else {
      throw Exception('Either filePath or fileBytes must be provided');
    }
    
    final formData = FormData.fromMap({
      'file': multipartFile,
      'version': version,
      'type': 'bundle',
      if (targetPath != null) 'target_path': targetPath,
      if (description != null) 'description': description,
      if (releaseNotes != null) 'release_notes': releaseNotes,
      if (minVersion != null) 'min_version': minVersion,
      'has_migration': hasMigration.toString(),
    });

    final response = await _apiClient.dio.post('/ota/upload', data: formData);

    if (response.statusCode == 200 && response.data != null) {
      final data = response.data as Map<String, dynamic>;
      if (data['success'] == true && data['data'] != null) {
        return OTAFile.fromJson(data['data'] as Map<String, dynamic>);
      }
    }
    return null;
  }
}
