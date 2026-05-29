import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/trip_log.dart';

abstract class TripLogsRepository {
  Future<Either<Failure, List<TripLog>>> getTrips({
    String dateFilter = 'week',
    String? startDate,
    String? endDate,
    int? vehicleId,
    int limit = 50,
    String? search,
    String? sortBy,
    String? sortOrder,
  });
}
