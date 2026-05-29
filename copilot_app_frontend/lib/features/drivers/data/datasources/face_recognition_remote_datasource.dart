import '../../../../core/error/exceptions.dart';
import '../../../../core/network/api_client.dart';
import '../models/face_recognition_models.dart';

abstract class FaceRecognitionRemoteDataSource {
  Future<List<FaceRecognitionAlertModel>> getAlerts({int page = 1, int limit = 20});
  Future<int> getUnreadAlertCount();
  Future<void> markAlertAsRead(int alertId);
  Future<void> markAlertAsResolved(int alertId);
  Future<VehicleCurrentDriverModel> getVehicleCurrentDriver(int vehicleId);
  Future<List<DriverRecognitionLogModel>> getVehicleRecognitionLogs(int vehicleId, {int page = 1, int limit = 20});
}

class FaceRecognitionRemoteDataSourceImpl implements FaceRecognitionRemoteDataSource {
  final ApiClient _apiClient;

  FaceRecognitionRemoteDataSourceImpl(this._apiClient);

  @override
  Future<List<FaceRecognitionAlertModel>> getAlerts({int page = 1, int limit = 20}) async {
    final response = await _apiClient.get(
      '/face-recognition/alerts',
      queryParameters: {'page': page, 'limit': limit},
    );

    if (response['success'] == true && response['data'] != null) {
      final List<dynamic> data = response['data'] as List<dynamic>;
      return data.map((json) => FaceRecognitionAlertModel.fromJson(json)).toList();
    }

    return [];
  }

  @override
  Future<int> getUnreadAlertCount() async {
    final response = await _apiClient.get('/face-recognition/alerts/unread-count');

    if (response['success'] == true) {
      return response['count'] ?? 0;
    }

    return 0;
  }

  @override
  Future<void> markAlertAsRead(int alertId) async {
    final response = await _apiClient.put('/face-recognition/alerts/$alertId/read');

    if (response['success'] != true) {
      throw ServerException(message: response['message'] ?? 'Failed to mark alert as read');
    }
  }

  @override
  Future<void> markAlertAsResolved(int alertId) async {
    final response = await _apiClient.put('/face-recognition/alerts/$alertId/resolve');

    if (response['success'] != true) {
      throw ServerException(message: response['message'] ?? 'Failed to resolve alert');
    }
  }

  @override
  Future<VehicleCurrentDriverModel> getVehicleCurrentDriver(int vehicleId) async {
    final response = await _apiClient.get('/vehicles/$vehicleId/current-driver');

    if (response['success'] == true && response['data'] != null) {
      return VehicleCurrentDriverModel.fromJson(response['data']);
    }

    throw ServerException(message: 'Failed to get current driver');
  }

  @override
  Future<List<DriverRecognitionLogModel>> getVehicleRecognitionLogs(int vehicleId, {int page = 1, int limit = 20}) async {
    final response = await _apiClient.get(
      '/vehicles/$vehicleId/recognition-logs',
      queryParameters: {'page': page, 'limit': limit},
    );

    if (response['success'] == true && response['data'] != null) {
      final List<dynamic> data = response['data'] as List<dynamic>;
      return data.map((json) => DriverRecognitionLogModel.fromJson(json)).toList();
    }

    return [];
  }
}
