import 'dart:convert';
import 'dart:typed_data';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/network/api_client.dart';
import '../models/driver_detail_model.dart';
import '../models/driver_model.dart';
import '../models/face_recognition_models.dart';

abstract class DriverRemoteDataSource {
  Future<List<DriverModel>> getDrivers({int page = 1, int limit = 10});
  Future<DriverDetailModel> getDriverDetail(int id);
  Future<DriverPerformanceModel?> getDriverPerformance(int vehicleId);
  Future<DriverLiveStatus> getDriverLiveStatus(int id);
  Future<Map<int, String>> getBatchDriverStatus(List<int> driverIds);
  Future<DriverModel> createDriver(Map<String, dynamic> data);
  Future<DriverModel> updateDriver(int id, Map<String, dynamic> data);
  Future<void> deleteDriver(int id);
  Future<DriverModel> transferDriver(int driverId, int newOwnerId);

  // Face Recognition methods
  Future<RegisterFaceResponse> registerDriverFace(int driverId, Uint8List imageBytes, String mimeType);
  Future<void> deleteDriverFace(int driverId);
  Future<List<DriverRecognitionLogModel>> getDriverRecognitionLogs(int driverId, {int page = 1, int limit = 20});
}

class DriverRemoteDataSourceImpl implements DriverRemoteDataSource {
  final ApiClient _apiClient;

  DriverRemoteDataSourceImpl(this._apiClient);

  @override
  Future<List<DriverModel>> getDrivers({int page = 1, int limit = 10}) async {
    final response = await _apiClient.get(
      ApiConstants.getDrivers,
      queryParameters: {'page': page, 'limit': limit},
    );

    if (response['success'] == true && response['data'] != null) {
      final List<dynamic> data = response['data'] as List<dynamic>;
      return data.map((json) => DriverModel.fromJson(json)).toList();
    }

    throw ServerException(message: response['message'] ?? 'Failed to get drivers');
  }

  @override
  Future<DriverDetailModel> getDriverDetail(int id) async {
    final response = await _apiClient.get('${ApiConstants.getDriverDetail}/$id');

    if (response['success'] == true && response['data'] != null) {
      return DriverDetailModel.fromJson(response['data']);
    }

    throw ServerException(message: response['message'] ?? 'Driver not found');
  }

  @override
  Future<DriverPerformanceModel?> getDriverPerformance(int vehicleId) async {
    try {
      final response = await _apiClient.get('${ApiConstants.driverPerformance}/$vehicleId');

      if (response['success'] == true && response['data'] != null) {
        return DriverPerformanceModel.fromJson(response['data']);
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  @override
  Future<DriverLiveStatus> getDriverLiveStatus(int id) async {
    final response = await _apiClient.get('${ApiConstants.driverLiveStatus}/$id');

    if (response['success'] == true && response['data'] != null) {
      return DriverLiveStatus.fromJson(response['data']);
    }

    // Return idle status if API fails
    return DriverLiveStatus(driverId: id, driverStatus: 'Idle');
  }

  @override
  Future<Map<int, String>> getBatchDriverStatus(List<int> driverIds) async {
    if (driverIds.isEmpty) return {};

    try {
      final idsParam = driverIds.join(',');
      final response = await _apiClient.get(
        ApiConstants.batchDriverStatus,
        queryParameters: {'ids': idsParam},
      );

      if (response['success'] == true && response['data'] != null) {
        final List<dynamic> data = response['data'] as List<dynamic>;
        final Map<int, String> result = {};

        for (final item in data) {
          final driverId = item['driver_id'] as int;
          result[driverId] = item['driver_status'] ?? 'Idle';
        }
        return result;
      }
      return {};
    } catch (e) {
      return {};
    }
  }

  @override
  Future<DriverModel> createDriver(Map<String, dynamic> data) async {
    final response = await _apiClient.post(ApiConstants.createDriver, data: data);

    if (response['success'] == true && response['data'] != null) {
      return DriverModel.fromJson(response['data']);
    }

    throw ServerException(message: response['message'] ?? 'Failed to create driver');
  }

  @override
  Future<DriverModel> updateDriver(int id, Map<String, dynamic> data) async {
    final response = await _apiClient.post('${ApiConstants.editDriver}/$id', data: data);

    if (response['success'] == true && response['data'] != null) {
      return DriverModel.fromJson(response['data']);
    }

    throw ServerException(message: response['message'] ?? 'Failed to update driver');
  }

  @override
  Future<void> deleteDriver(int id) async {
    final response = await _apiClient.delete('${ApiConstants.deleteDriver}/$id');

    if (response['success'] != true) {
      throw ServerException(message: response['message'] ?? 'Failed to delete driver');
    }
  }

  @override
  Future<DriverModel> transferDriver(int driverId, int newOwnerId) async {
    final response = await _apiClient.post(
      '${ApiConstants.transferDriver}/$driverId',
      data: {'new_owner_id': newOwnerId},
    );

    if (response['success'] == true && response['data'] != null) {
      return DriverModel.fromJson(response['data']);
    }

    throw ServerException(message: response['message'] ?? 'Failed to transfer driver');
  }

  @override
  Future<RegisterFaceResponse> registerDriverFace(int driverId, Uint8List imageBytes, String mimeType) async {
    final base64Image = base64Encode(imageBytes);
    
    final response = await _apiClient.post(
      '/drivers/$driverId/register-face',
      data: {
        'image': base64Image,
        'mimeType': mimeType,
      },
    );

    return RegisterFaceResponse.fromJson(response);
  }

  @override
  Future<void> deleteDriverFace(int driverId) async {
    final response = await _apiClient.delete('/drivers/$driverId/face');

    if (response['success'] != true) {
      throw ServerException(message: response['message'] ?? 'Failed to delete driver face');
    }
  }

  @override
  Future<List<DriverRecognitionLogModel>> getDriverRecognitionLogs(int driverId, {int page = 1, int limit = 20}) async {
    final response = await _apiClient.get(
      '/drivers/$driverId/recognition-logs',
      queryParameters: {'page': page, 'limit': limit},
    );

    if (response['success'] == true && response['data'] != null) {
      final List<dynamic> data = response['data'] as List<dynamic>;
      return data.map((json) => DriverRecognitionLogModel.fromJson(json)).toList();
    }

    return [];
  }
}
