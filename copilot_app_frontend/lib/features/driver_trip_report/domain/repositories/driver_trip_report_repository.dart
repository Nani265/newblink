import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/driver_trip_report.dart';

abstract class DriverTripReportRepository {
  Future<Either<Failure, DriverTripReport>> getDriverTripReport({
    required int driverId,
    String? date,
  });

  Future<Either<Failure, DriverTripReport>> getDriverTripReportByDate({
    required int driverId,
    required String date,
  });
}
