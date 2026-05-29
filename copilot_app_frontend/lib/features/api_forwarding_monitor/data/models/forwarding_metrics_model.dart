import '../../domain/entities/forwarding_metrics.dart';

class ForwardingMetricsModel {
  final int forwardingRequests;
  final int forwardingSuccess;
  final int forwardingFailed;
  final int forwardingRetries;
  final int forwardingClientErrors;
  final int forwardingServerErrors;
  final int forwardingTimeouts;
  final double forwardingLatencyAvgMs;
  final double forwardingLatencyMaxMs;
  final int forwardingBytesSent;
  final int forwardingActiveUsers;
  final int forwardingBufferSize;
  final int forwardingImagesMatched;
  final int forwardingImagesUnmatched;
  final int forwardingGPSBuffered;
  final int dataForwarded;

  ForwardingMetricsModel({
    required this.forwardingRequests,
    required this.forwardingSuccess,
    required this.forwardingFailed,
    required this.forwardingRetries,
    required this.forwardingClientErrors,
    required this.forwardingServerErrors,
    required this.forwardingTimeouts,
    required this.forwardingLatencyAvgMs,
    required this.forwardingLatencyMaxMs,
    required this.forwardingBytesSent,
    required this.forwardingActiveUsers,
    required this.forwardingBufferSize,
    required this.forwardingImagesMatched,
    required this.forwardingImagesUnmatched,
    required this.forwardingGPSBuffered,
    required this.dataForwarded,
  });

  factory ForwardingMetricsModel.fromJson(Map<String, dynamic> json) {
    return ForwardingMetricsModel(
      forwardingRequests: (json['forwarding_requests'] as num?)?.toInt() ?? 0,
      forwardingSuccess: (json['forwarding_success'] as num?)?.toInt() ?? 0,
      forwardingFailed: (json['forwarding_failed'] as num?)?.toInt() ?? 0,
      forwardingRetries: (json['forwarding_retries'] as num?)?.toInt() ?? 0,
      forwardingClientErrors:
          (json['forwarding_client_errors'] as num?)?.toInt() ?? 0,
      forwardingServerErrors:
          (json['forwarding_server_errors'] as num?)?.toInt() ?? 0,
      forwardingTimeouts:
          (json['forwarding_timeouts'] as num?)?.toInt() ?? 0,
      forwardingLatencyAvgMs:
          (json['forwarding_latency_avg_ms'] as num?)?.toDouble() ?? 0.0,
      forwardingLatencyMaxMs:
          (json['forwarding_latency_max_ms'] as num?)?.toDouble() ?? 0.0,
      forwardingBytesSent:
          (json['forwarding_bytes_sent'] as num?)?.toInt() ?? 0,
      forwardingActiveUsers:
          (json['forwarding_active_users'] as num?)?.toInt() ?? 0,
      forwardingBufferSize:
          (json['forwarding_buffer_size'] as num?)?.toInt() ?? 0,
      forwardingImagesMatched:
          (json['forwarding_images_matched'] as num?)?.toInt() ?? 0,
      forwardingImagesUnmatched:
          (json['forwarding_images_unmatched'] as num?)?.toInt() ?? 0,
      forwardingGPSBuffered:
          (json['forwarding_gps_buffered'] as num?)?.toInt() ?? 0,
      dataForwarded: (json['data_forwarded'] as num?)?.toInt() ?? 0,
    );
  }

  ForwardingMetrics toEntity() {
    return ForwardingMetrics(
      forwardingRequests: forwardingRequests,
      forwardingSuccess: forwardingSuccess,
      forwardingFailed: forwardingFailed,
      forwardingRetries: forwardingRetries,
      forwardingClientErrors: forwardingClientErrors,
      forwardingServerErrors: forwardingServerErrors,
      forwardingTimeouts: forwardingTimeouts,
      forwardingLatencyAvgMs: forwardingLatencyAvgMs,
      forwardingLatencyMaxMs: forwardingLatencyMaxMs,
      forwardingBytesSent: forwardingBytesSent,
      forwardingActiveUsers: forwardingActiveUsers,
      forwardingBufferSize: forwardingBufferSize,
      forwardingImagesMatched: forwardingImagesMatched,
      forwardingImagesUnmatched: forwardingImagesUnmatched,
      forwardingGPSBuffered: forwardingGPSBuffered,
      dataForwarded: dataForwarded,
    );
  }
}

class FleetOwnerForwardingConfigModel {
  final int id;
  final String name;
  final String email;
  final String fleetName;
  final bool isApi;
  final String apiUrl;
  final int interval;
  final Map<String, String> customHeaders;

  FleetOwnerForwardingConfigModel({
    required this.id,
    required this.name,
    required this.email,
    required this.fleetName,
    required this.isApi,
    required this.apiUrl,
    required this.interval,
    this.customHeaders = const {},
  });

  factory FleetOwnerForwardingConfigModel.fromJson(Map<String, dynamic> json) {
    final headersRaw = json['custom_headers'];
    final Map<String, String> headers = {};
    if (headersRaw is Map) {
      headersRaw.forEach((key, value) {
        headers[key.toString()] = value.toString();
      });
    }
    return FleetOwnerForwardingConfigModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      fleetName: json['fleet_name'] as String? ?? '',
      isApi: json['is_api'] as bool? ?? false,
      apiUrl: json['api_url'] as String? ?? '',
      interval: (json['interval'] as num?)?.toInt() ?? 0,
      customHeaders: headers,
    );
  }

  FleetOwnerForwardingConfig toEntity() {
    return FleetOwnerForwardingConfig(
      id: id,
      name: name,
      email: email,
      fleetName: fleetName,
      isApi: isApi,
      apiUrl: apiUrl,
      interval: interval,
      customHeaders: customHeaders,
    );
  }
}
