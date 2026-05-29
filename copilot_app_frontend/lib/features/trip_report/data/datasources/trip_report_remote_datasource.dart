import 'package:dio/dio.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/error/exceptions.dart';
import '../models/trip_report_model.dart';

abstract class TripReportRemoteDataSource {
  Future<TripReportModel> getTripReport({
    required int vehicleId,
    String? date,
  });

  Future<TripReportModel> getTripReportByDate({
    required int vehicleId,
    required String date,
  });
}

class TripReportRemoteDataSourceImpl implements TripReportRemoteDataSource {
  final Dio dio;

  TripReportRemoteDataSourceImpl({required this.dio});

  @override
  Future<TripReportModel> getTripReport({
    required int vehicleId,
    String? date,
  }) async {
    try {
      final queryParams = <String, dynamic>{};
      if (date != null) {
        queryParams['date'] = date;
      }

      final response = await dio.get(
        '${ApiConstants.baseUrl}/trip-report/$vehicleId',
        queryParameters: queryParams,
      );

      if (response.statusCode == 200 && response.data['success'] == true) {
        return TripReportModel.fromJson(response.data['data']);
      } else {
        throw ServerException(
          message: response.data['message'] ?? 'Failed to get trip report',
        );
      }
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout) {
        throw NetworkException(message: 'Network error occurred');
      }
      throw ServerException(
        message: e.response?.data?['message'] ?? 'Server error occurred',
      );
    }
  }

  @override
  Future<TripReportModel> getTripReportByDate({
    required int vehicleId,
    required String date,
  }) async {
    try {
      final response = await dio.post(
        '${ApiConstants.baseUrl}/trip-report',
        data: {
          'vehicle_id': vehicleId,
          'date': date,
        },
      );

      if (response.statusCode == 200 && response.data['success'] == true) {
        return TripReportModel.fromJson(response.data['data']);
      } else {
        throw ServerException(
          message: response.data['message'] ?? 'Failed to get trip report',
        );
      }
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout) {
        throw NetworkException(message: 'Network error occurred');
      }
      throw ServerException(
        message: e.response?.data?['message'] ?? 'Server error occurred',
      );
    }
  }
}
