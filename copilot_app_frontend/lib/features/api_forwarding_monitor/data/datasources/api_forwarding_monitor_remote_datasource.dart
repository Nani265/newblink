import '../../../../core/network/api_client.dart';
import '../models/forwarding_metrics_model.dart';

abstract class ApiForwardingMonitorRemoteDataSource {
  Future<ForwardingMetricsModel> getForwardingMetrics();
  Future<List<FleetOwnerForwardingConfigModel>> getFleetOwnersConfig();
}

class ApiForwardingMonitorRemoteDataSourceImpl
    implements ApiForwardingMonitorRemoteDataSource {
  final ApiClient apiClient;

  ApiForwardingMonitorRemoteDataSourceImpl(this.apiClient);

  @override
  Future<ForwardingMetricsModel> getForwardingMetrics() async {
    final response = await apiClient.get('/metrics/json');
    return ForwardingMetricsModel.fromJson(response);
  }

  @override
  Future<List<FleetOwnerForwardingConfigModel>> getFleetOwnersConfig() async {
    final response = await apiClient.get('/get-fleet-owners-api-config');
    if (response['success'] == true) {
      final data = response['data'] as List<dynamic>? ?? [];
      return data
          .map((e) => FleetOwnerForwardingConfigModel.fromJson(
              e as Map<String, dynamic>))
          .toList();
    }
    throw Exception(response['error'] ?? 'Failed to load fleet owners config');
  }
}
