import 'package:equatable/equatable.dart';

class ForwardingMetrics extends Equatable {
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

  const ForwardingMetrics({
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

  double get successRate {
    if (forwardingRequests == 0) return 100.0;
    return (forwardingSuccess / forwardingRequests) * 100;
  }

  double get failureRate {
    if (forwardingRequests == 0) return 0.0;
    return (forwardingFailed / forwardingRequests) * 100;
  }

  double get imageMatchRate {
    final total = forwardingImagesMatched + forwardingImagesUnmatched;
    if (total == 0) return 100.0;
    return (forwardingImagesMatched / total) * 100;
  }

  int get totalErrors =>
      forwardingClientErrors + forwardingServerErrors + forwardingTimeouts;

  String get bytesSentFormatted {
    if (forwardingBytesSent < 1024) return '$forwardingBytesSent B';
    if (forwardingBytesSent < 1024 * 1024) {
      return '${(forwardingBytesSent / 1024).toStringAsFixed(1)} KB';
    }
    if (forwardingBytesSent < 1024 * 1024 * 1024) {
      return '${(forwardingBytesSent / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(forwardingBytesSent / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  @override
  List<Object?> get props => [
        forwardingRequests,
        forwardingSuccess,
        forwardingFailed,
        forwardingRetries,
        forwardingClientErrors,
        forwardingServerErrors,
        forwardingTimeouts,
        forwardingLatencyAvgMs,
        forwardingLatencyMaxMs,
        forwardingBytesSent,
        forwardingActiveUsers,
        forwardingBufferSize,
        forwardingImagesMatched,
        forwardingImagesUnmatched,
        forwardingGPSBuffered,
        dataForwarded,
      ];
}

class FleetOwnerForwardingConfig extends Equatable {
  final int id;
  final String name;
  final String email;
  final String fleetName;
  final bool isApi;
  final String apiUrl;
  final int interval;
  final Map<String, String> customHeaders;

  const FleetOwnerForwardingConfig({
    required this.id,
    required this.name,
    required this.email,
    required this.fleetName,
    required this.isApi,
    required this.apiUrl,
    required this.interval,
    this.customHeaders = const {},
  });

  @override
  List<Object?> get props =>
      [id, name, email, fleetName, isApi, apiUrl, interval, customHeaders];
}
