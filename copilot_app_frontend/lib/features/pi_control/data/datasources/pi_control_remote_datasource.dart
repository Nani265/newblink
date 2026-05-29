import '../../../../core/network/api_client.dart';
import '../../domain/entities/pi_device.dart';
import '../models/pi_device_model.dart';

/// Command response from Pi device
class CommandResponseModel {
  final String command;
  final Map<String, dynamic> response;
  final int timestamp;

  CommandResponseModel({
    required this.command,
    required this.response,
    required this.timestamp,
  });

  factory CommandResponseModel.fromJson(Map<String, dynamic> json) {
    return CommandResponseModel(
      command: json['command'] as String? ?? '',
      response: json['response'] as Map<String, dynamic>? ?? {},
      timestamp: json['timestamp'] as int? ?? 0,
    );
  }
}

/// System metrics from Pi device
class SystemMetricsModel {
  final double cpuPercent;
  final double cpuTemp;
  final double memTotalMb;
  final double memUsedMb;
  final double memPercent;
  final double diskTotalGb;
  final double diskUsedGb;
  final double diskPercent;
  final int updatedAt;

  SystemMetricsModel({
    required this.cpuPercent,
    required this.cpuTemp,
    required this.memTotalMb,
    required this.memUsedMb,
    required this.memPercent,
    required this.diskTotalGb,
    required this.diskUsedGb,
    required this.diskPercent,
    required this.updatedAt,
  });

  factory SystemMetricsModel.fromJson(Map<String, dynamic> json) {
    return SystemMetricsModel(
      cpuPercent: (json['cpu_percent'] as num?)?.toDouble() ?? 0,
      cpuTemp: (json['cpu_temp'] as num?)?.toDouble() ?? 0,
      memTotalMb: (json['mem_total_mb'] as num?)?.toDouble() ?? 0,
      memUsedMb: (json['mem_used_mb'] as num?)?.toDouble() ?? 0,
      memPercent: (json['mem_percent'] as num?)?.toDouble() ?? 0,
      diskTotalGb: (json['disk_total_gb'] as num?)?.toDouble() ?? 0,
      diskUsedGb: (json['disk_used_gb'] as num?)?.toDouble() ?? 0,
      diskPercent: (json['disk_percent'] as num?)?.toDouble() ?? 0,
      updatedAt: json['updated_at'] as int? ?? 0,
    );
  }
}

/// Command history entry
class CommandHistoryEntry {
  final String command;
  final int sentAt;
  final Map<String, dynamic>? response;
  final int? respondAt;
  final bool success;

  CommandHistoryEntry({
    required this.command,
    required this.sentAt,
    this.response,
    this.respondAt,
    required this.success,
  });

  factory CommandHistoryEntry.fromJson(Map<String, dynamic> json) {
    return CommandHistoryEntry(
      command: json['command'] as String? ?? '',
      sentAt: json['sent_at'] as int? ?? 0,
      response: json['response'] as Map<String, dynamic>?,
      respondAt: json['respond_at'] as int?,
      success: json['success'] as bool? ?? false,
    );
  }

  Duration? get responseTime {
    if (respondAt == null || respondAt == 0) return null;
    return Duration(seconds: respondAt! - sentAt);
  }
}

/// Remote data source for Pi control operations
abstract class PiControlRemoteDataSource {
  Future<List<PiDeviceModel>> getDevices();
  Future<PiDeviceModel> getDeviceStatus(int deviceId);
  Future<CommandResultModel> sendCommand(int deviceId, PiCommand command, {Map<String, dynamic>? params});
  Future<MqttStatusModel> getMqttStatus();
  Future<CommandResponseModel?> getCommandResponse(int deviceId);
  Future<List<CommandHistoryEntry>> getCommandHistory(int deviceId, {int limit = 10});
  Future<SystemMetricsModel?> getDeviceMetrics(int deviceId);
}

class PiControlRemoteDataSourceImpl implements PiControlRemoteDataSource {
  final ApiClient _apiClient;

  PiControlRemoteDataSourceImpl(this._apiClient);

  @override
  Future<List<PiDeviceModel>> getDevices() async {
    final response = await _apiClient.get('/pi-control/devices');
    final data = response['data'] as List<dynamic>? ?? [];
    return data.map((e) => PiDeviceModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  @override
  Future<PiDeviceModel> getDeviceStatus(int deviceId) async {
    final response = await _apiClient.get('/pi-control/devices/$deviceId/status');
    final data = response['data'] as Map<String, dynamic>;
    return PiDeviceModel.fromJson(data);
  }

  @override
  Future<CommandResultModel> sendCommand(int deviceId, PiCommand command, {Map<String, dynamic>? params}) async {
    final data = <String, dynamic>{'command': command.value};
    if (params != null) {
      data['params'] = params;
    }
    final response = await _apiClient.post(
      '/pi-control/devices/$deviceId/command',
      data: data,
    );
    return CommandResultModel.fromJson(response);
  }

  @override
  Future<MqttStatusModel> getMqttStatus() async {
    final response = await _apiClient.get('/pi-control/mqtt-status');
    final data = response['data'] as Map<String, dynamic>;
    return MqttStatusModel.fromJson(data);
  }

  @override
  Future<CommandResponseModel?> getCommandResponse(int deviceId) async {
    final response = await _apiClient.get('/pi-control/devices/$deviceId/response');
    final data = response['data'];
    if (data == null) return null;
    return CommandResponseModel.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<List<CommandHistoryEntry>> getCommandHistory(int deviceId, {int limit = 10}) async {
    final response = await _apiClient.get('/pi-control/devices/$deviceId/history?limit=$limit');
    final data = response['data'] as List<dynamic>? ?? [];
    return data.map((e) => CommandHistoryEntry.fromJson(e as Map<String, dynamic>)).toList();
  }

  @override
  Future<SystemMetricsModel?> getDeviceMetrics(int deviceId) async {
    final response = await _apiClient.get('/pi-control/devices/$deviceId/metrics');
    final data = response['data'];
    if (data == null) return null;
    return SystemMetricsModel.fromJson(data as Map<String, dynamic>);
  }
}
