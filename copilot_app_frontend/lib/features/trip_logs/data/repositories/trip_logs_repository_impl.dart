import 'package:dartz/dartz.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/trip_log.dart';
import '../../domain/repositories/trip_logs_repository.dart';
import '../datasources/trip_logs_remote_datasource.dart';

class TripLogsRepositoryImpl implements TripLogsRepository {
  final TripLogsRemoteDataSource remoteDataSource;

  TripLogsRepositoryImpl({required this.remoteDataSource});

  @override
  Future<Either<Failure, List<TripLog>>> getTrips({
    String dateFilter = 'week',
    String? startDate,
    String? endDate,
    int? vehicleId,
    int limit = 50,
    String? search,
    String? sortBy,
    String? sortOrder,
  }) async {
    try {
      final models = await remoteDataSource.getTrips(
        dateFilter: dateFilter,
        startDate: startDate,
        endDate: endDate,
        vehicleId: vehicleId,
        limit: limit,
        search: search,
        sortBy: sortBy,
        sortOrder: sortOrder,
      );
      return Right(models.map((m) => m.toEntity()).toList());
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    }
  }
}
