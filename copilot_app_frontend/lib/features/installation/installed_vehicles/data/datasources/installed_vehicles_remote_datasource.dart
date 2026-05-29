import '../../../../../core/error/exceptions.dart';
import '../../../../../core/network/api_client.dart';
import '../models/installed_vehicle_model.dart';

abstract class InstalledVehiclesRemoteDataSource {
  Future<InstalledVehiclesPageDto> getInstalledVehicles({
    int page = 1,
    int limit = 20,
    String? search,
  });
}

class InstalledVehiclesPageDto {
  final List<InstalledVehicleModel> items;
  final int page;
  final int limit;
  final int total;

  const InstalledVehiclesPageDto({
    required this.items,
    required this.page,
    required this.limit,
    required this.total,
  });
}

class InstalledVehiclesRemoteDataSourceImpl
    implements InstalledVehiclesRemoteDataSource {
  final ApiClient _apiClient;

  InstalledVehiclesRemoteDataSourceImpl(this._apiClient);

  @override
  Future<InstalledVehiclesPageDto> getInstalledVehicles({
    int page = 1,
    int limit = 20,
    String? search,
  }) async {
    final qp = <String, dynamic>{'page': page, 'limit': limit};
    if (search != null && search.isNotEmpty) qp['search'] = search;

    final response = await _apiClient.get(
      '/installation/installed-vehicles',
      queryParameters: qp,
    );

    if (response['success'] == true && response['data'] != null) {
      final data = response['data'] as Map<String, dynamic>;
      final items = (data['items'] as List<dynamic>? ?? const [])
          .map((e) => InstalledVehicleModel.fromJson(e as Map<String, dynamic>))
          .toList();
      return InstalledVehiclesPageDto(
        items: items,
        page: data['page'] as int? ?? page,
        limit: data['limit'] as int? ?? limit,
        total: data['total'] as int? ?? 0,
      );
    }

    throw ServerException(
      message: response['message']?.toString() ??
          'Failed to load installed vehicles',
    );
  }
}
