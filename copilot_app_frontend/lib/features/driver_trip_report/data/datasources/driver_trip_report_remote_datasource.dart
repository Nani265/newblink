import 'package:dio/dio.dart';

import '../models/driver_trip_report_model.dart';

abstract class DriverTripReportRemoteDataSource {
  Future<DriverTripReportModel> getDriverTripReport(int driverId);
  Future<DriverTripReportModel> getDriverTripReportByDate(int driverId, String date);
}

class DriverTripReportRemoteDataSourceImpl implements DriverTripReportRemoteDataSource {
  final Dio dio;

  DriverTripReportRemoteDataSourceImpl({required this.dio});

  @override
  Future<DriverTripReportModel> getDriverTripReport(int driverId) async {
    final response = await dio.get('/driver-trip-report/$driverId');

    if (response.data['success'] == true) {
      return DriverTripReportModel.fromJson(response.data['data']);
    }

    throw Exception(response.data['message'] ?? 'Failed to load driver trip report');
  }

  @override
  Future<DriverTripReportModel> getDriverTripReportByDate(int driverId, String date) async {
    final response = await dio.post(
      '/driver-trip-report',
      data: {
        'driver_id': driverId,
        'date': date,
      },
    );

    if (response.data['success'] == true) {
      return DriverTripReportModel.fromJson(response.data['data']);
    }

    throw Exception(response.data['message'] ?? 'Failed to load driver trip report');
  }
}
