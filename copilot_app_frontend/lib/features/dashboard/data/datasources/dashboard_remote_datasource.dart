import 'package:dio/dio.dart';

import '../models/dashboard_model.dart';

abstract class DashboardRemoteDataSource {
  Future<DashboardModel> getAdminDashboard({int? ownerId, String? dateFilter});
  Future<DashboardModel> getFleetDashboard({String? dateFilter});
}

class DashboardRemoteDataSourceImpl implements DashboardRemoteDataSource {
  final Dio dio;

  DashboardRemoteDataSourceImpl({required this.dio});

  @override
  Future<DashboardModel> getAdminDashboard({int? ownerId, String? dateFilter}) async {
    final queryParams = <String, dynamic>{};
    if (ownerId != null) {
      queryParams['owner_id'] = ownerId;
    }
    if (dateFilter != null) {
      queryParams['date_filter'] = dateFilter;
    }
    final response = await dio.get('/admin-dashboard', queryParameters: queryParams);
    return DashboardModel.fromJson(response.data);
  }

  @override
  Future<DashboardModel> getFleetDashboard({String? dateFilter}) async {
    final queryParams = <String, dynamic>{};
    if (dateFilter != null) {
      queryParams['date_filter'] = dateFilter;
    }
    final response = await dio.get('/fleet-dashboard', queryParameters: queryParams);
    return DashboardModel.fromJson(response.data);
  }
}
