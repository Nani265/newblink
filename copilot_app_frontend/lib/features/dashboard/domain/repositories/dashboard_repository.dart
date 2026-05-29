import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../../data/repositories/dashboard_repository_impl.dart';

abstract class DashboardRepository {
  Future<Either<Failure, DashboardData>> getAdminDashboard({int? ownerId, String? dateFilter});
  Future<Either<Failure, DashboardData>> getFleetDashboard({String? dateFilter});
}
