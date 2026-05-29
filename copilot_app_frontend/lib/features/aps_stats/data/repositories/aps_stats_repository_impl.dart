import 'package:dartz/dartz.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/aps_stats.dart';
import '../../domain/repositories/aps_stats_repository.dart';
import '../datasources/aps_stats_remote_datasource.dart';

class ApsStatsRepositoryImpl implements ApsStatsRepository {
  final ApsStatsRemoteDataSource remoteDataSource;

  ApsStatsRepositoryImpl({required this.remoteDataSource});

  @override
  Future<Either<Failure, ApsStats>> getApsStats({
    String dateFilter = 'today',
    String? startDate,
    String? endDate,
    int? vehicleId,
  }) async {
    try {
      final result = await remoteDataSource.getApsStats(
        dateFilter: dateFilter,
        startDate: startDate,
        endDate: endDate,
        vehicleId: vehicleId,
      );
      return Right(result.toEntity());
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    }
  }
}
