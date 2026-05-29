import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../../data/datasources/pi_control_remote_datasource.dart';
import '../entities/pi_device.dart';

/// Repository interface for Pi device control operations
abstract class PiControlRepository {
  /// Get list of Pi devices with their status
  Future<Either<Failure, List<PiDevice>>> getDevices();

  /// Get status of a specific device
  Future<Either<Failure, PiDevice>> getDeviceStatus(int deviceId);

  /// Send a command to a Pi device
  Future<Either<Failure, CommandResult>> sendCommand(
    int deviceId,
    PiCommand command, {
    Map<String, dynamic>? params,
  });

  /// Get MQTT broker connection status
  Future<Either<Failure, MqttStatus>> getMqttStatus();

  /// Get latest command response for a device
  Future<Either<Failure, CommandResponseModel?>> getCommandResponse(int deviceId);

  /// Get command history for a device
  Future<Either<Failure, List<CommandHistoryEntry>>> getCommandHistory(int deviceId, {int limit = 10});

  /// Get system metrics for a device
  Future<Either<Failure, SystemMetricsModel?>> getDeviceMetrics(int deviceId);
}
