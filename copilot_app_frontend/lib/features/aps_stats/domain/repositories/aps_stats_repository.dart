import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/aps_stats.dart';

abstract class ApsStatsRepository {
  Future<Either<Failure, ApsStats>> getApsStats({
    String dateFilter = 'today',
    String? startDate,
    String? endDate,
    int? vehicleId,
  });
}
