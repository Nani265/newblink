import '../../../../core/network/api_client.dart';
import '../models/device_model.dart';
import '../models/user_search_model.dart';

abstract class DeviceRemoteDataSource {
  Future<DeviceModel> createDevice({
    required String deviceType,
    required int ownerId,
  });

  Future<List<DeviceModel>> getDevices({
    int page = 1,
    int limit = 50,
  });

  Future<List<DeviceModel>> searchDevices({
    required String query,
  });

  Future<AssignDeviceModel> assignDevice({
    required int deviceId,
    required int userId,
  });

  Future<void> unassignDevice({
    required int id,
  });

  Future<UnassignDeviceInfo> getUnassignDeviceInfo({
    required int id,
  });

  Future<void> deleteDevice({
    required int id,
  });

  Future<List<UserSearchResult>> searchUsers({
    required String query,
  });

  Future<List<UserSearchResult>> getFleetOwners();
}

class DeviceRemoteDataSourceImpl implements DeviceRemoteDataSource {
  final ApiClient _apiClient;

  DeviceRemoteDataSourceImpl(this._apiClient);

  @override
  Future<DeviceModel> createDevice({
    required String deviceType,
    required int ownerId,
  }) async {
    final response = await _apiClient.post(
      '/create-device',
      data: {
        'device_type': deviceType,
        'owner_id': ownerId,
      },
    );
    return DeviceModel.fromJson(response['data'] as Map<String, dynamic>);
  }

  @override
  Future<List<DeviceModel>> getDevices({
    int page = 1,
    int limit = 50,
  }) async {
    final response = await _apiClient.get(
      '/get-device',
      queryParameters: {
        'page': page,
        'limit': limit,
      },
    );
    final data = response['data'] as List<dynamic>;
    return data
        .map((e) => DeviceModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<List<DeviceModel>> searchDevices({
    required String query,
  }) async {
    final response = await _apiClient.post(
      '/search-device',
      data: {'query': query},
    );
    final data = response['data'] as List<dynamic>;
    return data
        .map((e) => DeviceModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<AssignDeviceModel> assignDevice({
    required int deviceId,
    required int userId,
  }) async {
    final response = await _apiClient.post(
      '/assign-device',
      data: {
        'device_id': deviceId.toString(),
        'user_id': userId,
      },
    );
    return AssignDeviceModel.fromJson(response['data'] as Map<String, dynamic>);
  }

  @override
  Future<void> unassignDevice({
    required int id,
  }) async {
    await _apiClient.delete('/unassign-device/$id');
  }

  @override
  Future<UnassignDeviceInfo> getUnassignDeviceInfo({
    required int id,
  }) async {
    final response = await _apiClient.get('/unassign-device-info/$id');
    return UnassignDeviceInfo.fromJson(response['data'] as Map<String, dynamic>);
  }

  @override
  Future<void> deleteDevice({
    required int id,
  }) async {
    await _apiClient.delete('/delete-device/$id');
  }

  @override
  Future<List<UserSearchResult>> searchUsers({
    required String query,
  }) async {
    final response = await _apiClient.get(
      '/search-users',
      queryParameters: {'q': query},
    );
    final data = response['data'] as List<dynamic>? ?? [];
    return data
        .map((e) => UserSearchResult.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<List<UserSearchResult>> getFleetOwners() async {
    final response = await _apiClient.get('/get-fleet-owners');
    final data = response['data'] as List<dynamic>? ?? [];
    return data
        .map((e) => UserSearchResult.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
