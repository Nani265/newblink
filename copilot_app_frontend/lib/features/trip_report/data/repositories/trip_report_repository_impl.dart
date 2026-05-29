import 'package:dartz/dartz.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/trip_report.dart';
import '../../domain/repositories/trip_report_repository.dart';
import '../datasources/trip_report_remote_datasource.dart';

class TripReportRepositoryImpl implements TripReportRepository {
  final TripReportRemoteDataSource remoteDataSource;

  TripReportRepositoryImpl({required this.remoteDataSource});

  @override
  Future<Either<Failure, TripReport>> getTripReport({
    required int vehicleId,
    String? date,
  }) async {
    try {
      final result = await remoteDataSource.getTripReport(
        vehicleId: vehicleId,
        date: date,
      );
      return Right(result.toEntity());
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, TripReport>> getTripReportByDate({
    required int vehicleId,
    required String date,
  }) async {
    try {
      final result = await remoteDataSource.getTripReportByDate(
        vehicleId: vehicleId,
        date: date,
      );
      return Right(result.toEntity());
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }
}
