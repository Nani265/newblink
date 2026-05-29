import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/trip_report.dart';

abstract class TripReportRepository {
  Future<Either<Failure, TripReport>> getTripReport({
    required int vehicleId,
    String? date,
  });

  Future<Either<Failure, TripReport>> getTripReportByDate({
    required int vehicleId,
    required String date,
  });
}
