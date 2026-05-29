import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/forwarding_metrics.dart';

abstract class ApiForwardingMonitorRepository {
  Future<Either<Failure, ForwardingMetrics>> getForwardingMetrics();
  Future<Either<Failure, List<FleetOwnerForwardingConfig>>>
      getFleetOwnersConfig();
}
