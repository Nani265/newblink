import 'package:dio/dio.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/error/exceptions.dart';
import '../models/trip_log_model.dart';

abstract class TripLogsRemoteDataSource {
  Future<List<TripLogModel>> getTrips({
    String dateFilter = 'week',
    String? startDate,
    String? endDate,
    int? vehicleId,
    int limit = 50,
    String? search,
    String? sortBy,
    String? sortOrder,
  });
}

class TripLogsRemoteDataSourceImpl implements TripLogsRemoteDataSource {
  final Dio dio;

  TripLogsRemoteDataSourceImpl({required this.dio});

  @override
  Future<List<TripLogModel>> getTrips({
    String dateFilter = 'week',
    String? startDate,
    String? endDate,
    int? vehicleId,
    int limit = 50,
    String? search,
    String? sortBy,
    String? sortOrder,
  }) async {
    try {
      final queryParams = <String, dynamic>{'limit': limit.toString()};
      if (startDate != null && endDate != null) {
        queryParams['start_date'] = startDate;
        queryParams['end_date'] = endDate;
      } else {
        queryParams['date'] = dateFilter;
      }
      if (vehicleId != null) {
        queryParams['vehicle_id'] = vehicleId.toString();
      }
      if (search != null && search.isNotEmpty) {
        queryParams['search'] = search;
      }
      if (sortBy != null && sortBy.isNotEmpty) {
        queryParams['sort_by'] = sortBy;
      }
      if (sortOrder != null && sortOrder.isNotEmpty) {
        queryParams['sort_order'] = sortOrder;
      }

      final response = await dio.get(
        '${ApiConstants.baseUrl}${ApiConstants.trips}',
        queryParameters: queryParams,
      );

      if (response.statusCode == 200 && response.data['success'] == true) {
        final data = response.data['data'] as List<dynamic>? ?? [];
        return data
            .map((e) => TripLogModel.fromJson(e as Map<String, dynamic>))
            .toList();
      } else {
        throw ServerException(
          message: response.data['error'] ?? 'Failed to get trip logs',
        );
      }
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout) {
        throw NetworkException(message: 'Network error occurred');
      }
      throw ServerException(
        message: e.response?.data?['error'] ?? 'Server error occurred',
      );
    }
  }
}
