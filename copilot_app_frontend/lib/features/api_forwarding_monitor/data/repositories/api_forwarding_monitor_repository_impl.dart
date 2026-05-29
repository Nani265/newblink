import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../../domain/entities/forwarding_metrics.dart';
import '../../domain/repositories/api_forwarding_monitor_repository.dart';
import '../datasources/api_forwarding_monitor_remote_datasource.dart';

class ApiForwardingMonitorRepositoryImpl
    implements ApiForwardingMonitorRepository {
  final ApiForwardingMonitorRemoteDataSource remoteDataSource;

  ApiForwardingMonitorRepositoryImpl({required this.remoteDataSource});

  @override
  Future<Either<Failure, ForwardingMetrics>> getForwardingMetrics() async {
    try {
      final model = await remoteDataSource.getForwardingMetrics();
      return Right(model.toEntity());
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<FleetOwnerForwardingConfig>>>
      getFleetOwnersConfig() async {
    try {
      final models = await remoteDataSource.getFleetOwnersConfig();
      return Right(models.map((m) => m.toEntity()).toList());
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }
}
