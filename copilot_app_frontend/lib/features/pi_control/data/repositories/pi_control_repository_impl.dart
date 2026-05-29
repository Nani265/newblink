import 'package:dartz/dartz.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/pi_device.dart';
import '../../domain/repositories/pi_control_repository.dart';
import '../datasources/pi_control_remote_datasource.dart';

class PiControlRepositoryImpl implements PiControlRepository {
  final PiControlRemoteDataSource _remoteDataSource;

  PiControlRepositoryImpl(this._remoteDataSource);

  @override
  Future<Either<Failure, List<PiDevice>>> getDevices() async {
    try {
      final devices = await _remoteDataSource.getDevices();
      return Right(devices);
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, PiDevice>> getDeviceStatus(int deviceId) async {
    try {
      final device = await _remoteDataSource.getDeviceStatus(deviceId);
      return Right(device);
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, CommandResult>> sendCommand(
    int deviceId,
    PiCommand command, {
    Map<String, dynamic>? params,
  }) async {
    try {
      final result = await _remoteDataSource.sendCommand(deviceId, command, params: params);
      return Right(result);
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, MqttStatus>> getMqttStatus() async {
    try {
      final status = await _remoteDataSource.getMqttStatus();
      return Right(status);
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, CommandResponseModel?>> getCommandResponse(int deviceId) async {
    try {
      final response = await _remoteDataSource.getCommandResponse(deviceId);
      return Right(response);
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<CommandHistoryEntry>>> getCommandHistory(int deviceId, {int limit = 10}) async {
    try {
      final history = await _remoteDataSource.getCommandHistory(deviceId, limit: limit);
      return Right(history);
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, SystemMetricsModel?>> getDeviceMetrics(int deviceId) async {
    try {
      final metrics = await _remoteDataSource.getDeviceMetrics(deviceId);
      return Right(metrics);
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }
}
