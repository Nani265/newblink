import 'package:dio/dio.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/error/exceptions.dart';
import '../models/aps_stats_model.dart';

abstract class ApsStatsRemoteDataSource {
  Future<ApsStatsModel> getApsStats({
    String dateFilter = 'today',
    String? startDate,
    String? endDate,
    int? vehicleId,
  });
}

class ApsStatsRemoteDataSourceImpl implements ApsStatsRemoteDataSource {
  final Dio dio;

  ApsStatsRemoteDataSourceImpl({required this.dio});

  @override
  Future<ApsStatsModel> getApsStats({
    String dateFilter = 'today',
    String? startDate,
    String? endDate,
    int? vehicleId,
  }) async {
    try {
      final queryParams = <String, dynamic>{};
      if (startDate != null && endDate != null) {
        queryParams['start_date'] = startDate;
        queryParams['end_date'] = endDate;
      } else {
        queryParams['date'] = dateFilter;
      }
      if (vehicleId != null) {
        queryParams['vehicle_id'] = vehicleId.toString();
      }
      
      final response = await dio.get(
        '${ApiConstants.baseUrl}${ApiConstants.apsStats}',
        queryParameters: queryParams,
      );

      if (response.statusCode == 200) {
        return ApsStatsModel.fromJson(response.data);
      } else {
        throw ServerException(
          message: response.data['error'] ?? 'Failed to get APS stats',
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
