import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../../domain/entities/driver_trip_report.dart';
import '../../domain/repositories/driver_trip_report_repository.dart';
import '../datasources/driver_trip_report_remote_datasource.dart';

class DriverTripReportRepositoryImpl implements DriverTripReportRepository {
  final DriverTripReportRemoteDataSource remoteDataSource;

  DriverTripReportRepositoryImpl({required this.remoteDataSource});

  @override
  Future<Either<Failure, DriverTripReport>> getDriverTripReport({
    required int driverId,
    String? date,
  }) async {
    try {
      if (date != null) {
        final model = await remoteDataSource.getDriverTripReportByDate(driverId, date);
        return Right(model.toEntity());
      } else {
        final model = await remoteDataSource.getDriverTripReport(driverId);
        return Right(model.toEntity());
      }
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, DriverTripReport>> getDriverTripReportByDate({
    required int driverId,
    required String date,
  }) async {
    try {
      final model = await remoteDataSource.getDriverTripReportByDate(driverId, date);
      return Right(model.toEntity());
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }
}
