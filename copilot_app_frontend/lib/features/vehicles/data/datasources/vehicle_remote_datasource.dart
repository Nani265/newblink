import '../../../../core/constants/api_constants.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/network/api_client.dart';
import '../models/trip_model.dart';
import '../models/vehicle_detail_model.dart';
import '../models/vehicle_model.dart';

abstract class VehicleRemoteDataSource {
  Future<List<VehicleModel>> getVehicles({int page = 1, int limit = 10});
  Future<VehicleModel> getVehicle(int id);
  Future<VehicleDetailModel> getVehicleDetail(int id);
  Future<VehicleTrackModel?> getVehicleTrack(int id);
  Future<VehicleGraphModel> getVehicleGraph(int id);
  Future<VehicleModel> createVehicle(Map<String, dynamic> data);
  Future<VehicleModel> updateVehicle(int id, Map<String, dynamic> data);
  Future<void> deleteVehicle(int id);
  
  // Trip/Route methods
  Future<VehicleLiveLocation?> getVehicleLiveLocation(int id);
  Future<List<TripLogEntry>> getTripLogs(int id, {int limit = 50});
  Future<List<RoutePoint>> getRoutesByDate(int vehicleId, String date);
  
  // Batch status
  Future<Map<int, Map<String, String>>> getBatchVehicleStatus(List<int> vehicleIds);
  
  // Admin: Assign vehicle to fleet owner
  Future<void> assignVehicleToFleetOwner(int vehicleId, int ownerId);
}

class VehicleRemoteDataSourceImpl implements VehicleRemoteDataSource {
  final ApiClient _apiClient;

  VehicleRemoteDataSourceImpl(this._apiClient);

  @override
  Future<List<VehicleModel>> getVehicles({int page = 1, int limit = 10}) async {
    final response = await _apiClient.get(
      ApiConstants.getVehicles,
      queryParameters: {'page': page, 'limit': limit},
    );

    if (response['success'] == true && response['data'] != null) {
      final List<dynamic> data = response['data'] as List<dynamic>;
      return data.map((json) => VehicleModel.fromJson(json)).toList();
    }

    throw ServerException(message: response['message'] ?? 'Failed to get vehicles');
  }

  @override
  Future<VehicleModel> getVehicle(int id) async {
    final response = await _apiClient.get('${ApiConstants.getVehicle}/$id');

    if (response['success'] == true && response['data'] != null) {
      return VehicleModel.fromJson(response['data']);
    }

    throw ServerException(message: response['message'] ?? 'Failed to get vehicle');
  }

  @override
  Future<VehicleDetailModel> getVehicleDetail(int id) async {
    final response = await _apiClient.get('${ApiConstants.getVehicle}/$id');

    if (response['success'] == true && response['data'] != null) {
      return VehicleDetailModel.fromJson(response['data']);
    }

    throw ServerException(message: response['message'] ?? 'Failed to get vehicle detail');
  }

  @override
  Future<VehicleTrackModel?> getVehicleTrack(int id) async {
    final response = await _apiClient.get('${ApiConstants.getTrackVehicle}/$id');

    if (response['success'] == true && response['data'] != null) {
      return VehicleTrackModel.fromJson(response['data']);
    }

    return null;
  }

  @override
  Future<VehicleGraphModel> getVehicleGraph(int id) async {
    final response = await _apiClient.get('${ApiConstants.getGraphVehicle}/$id');

    if (response['success'] == true && response['data'] != null) {
      return VehicleGraphModel.fromJson(response['data']);
    }

    // Return default data if API fails
    return VehicleGraphModel(dailyStats: [], totalKilometers: 0, averageSpeed: 0);
  }

  @override
  Future<VehicleModel> createVehicle(Map<String, dynamic> data) async {
    final response = await _apiClient.post(ApiConstants.createVehicle, data: data);

    if (response['success'] == true && response['data'] != null) {
      return VehicleModel.fromJson(response['data']);
    }

    throw ServerException(message: response['message'] ?? 'Failed to create vehicle');
  }

  @override
  Future<VehicleModel> updateVehicle(int id, Map<String, dynamic> data) async {
    final response = await _apiClient.post('${ApiConstants.editVehicle}/$id', data: data);

    if (response['success'] == true && response['data'] != null) {
      return VehicleModel.fromJson(response['data']);
    }

    throw ServerException(message: response['message'] ?? 'Failed to update vehicle');
  }

  @override
  Future<void> deleteVehicle(int id) async {
    final response = await _apiClient.delete('${ApiConstants.deleteVehicle}/$id');

    if (response['success'] != true) {
      throw ServerException(message: response['message'] ?? 'Failed to delete vehicle');
    }
  }

  @override
  Future<VehicleLiveLocation?> getVehicleLiveLocation(int id) async {
    try {
      final response = await _apiClient.get('${ApiConstants.vehicleLiveLocation}/$id');

      if (response['success'] == true && response['data'] != null) {
        return VehicleLiveLocation.fromJson(response['data']);
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  @override
  Future<List<TripLogEntry>> getTripLogs(int id, {int limit = 50}) async {
    try {
      final response = await _apiClient.get(
        '${ApiConstants.tripLogs}/$id',
        queryParameters: {'limit': limit},
      );

      if (response['success'] == true && response['data'] != null) {
        final List<dynamic> data = response['data'] as List<dynamic>;
        return data.map((json) => TripLogEntry.fromJson(json)).toList();
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  @override
  Future<List<RoutePoint>> getRoutesByDate(int vehicleId, String date) async {
    try {
      final response = await _apiClient.post(
        ApiConstants.getRouteByDate,
        data: {'vehicle_id': vehicleId, 'date': date},
      );

      if (response['success'] == true && response['data'] != null) {
        final List<dynamic> data = response['data'] as List<dynamic>;
        return data.map((json) => RoutePoint.fromJson(json)).toList();
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  @override
  Future<Map<int, Map<String, String>>> getBatchVehicleStatus(List<int> vehicleIds) async {
    if (vehicleIds.isEmpty) return {};
    
    try {
      final idsParam = vehicleIds.join(',');
      final response = await _apiClient.get(
        ApiConstants.batchVehicleStatus,
        queryParameters: {'ids': idsParam},
      );

      if (response['success'] == true && response['data'] != null) {
        final List<dynamic> data = response['data'] as List<dynamic>;
        final Map<int, Map<String, String>> result = {};
        
        for (final item in data) {
          final vehicleId = item['vehicle_id'] as int;
          result[vehicleId] = {
            'driver_status': item['driver_status'] ?? 'Idle',
            'vehicle_status': item['vehicle_status'] ?? 'Idle',
          };
        }
        return result;
      }
      return {};
    } catch (e) {
      return {};
    }
  }

  @override
  Future<void> assignVehicleToFleetOwner(int vehicleId, int ownerId) async {
    // Use the existing edit vehicle endpoint with owner_id field
    final response = await _apiClient.post(
      '${ApiConstants.editVehicle}/$vehicleId',
      data: {'owner_id': ownerId},
    );

    if (response['success'] != true) {
      throw ServerException(message: response['message'] ?? 'Failed to assign vehicle to fleet owner');
    }
  }
}
