import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../../domain/entities/dashboard_stats.dart';
import '../../domain/repositories/dashboard_repository.dart';
import '../datasources/dashboard_remote_datasource.dart';

class DashboardRepositoryImpl implements DashboardRepository {
  final DashboardRemoteDataSource remoteDataSource;

  DashboardRepositoryImpl({required this.remoteDataSource});

  @override
  Future<Either<Failure, DashboardData>> getAdminDashboard({int? ownerId, String? dateFilter}) async {
    try {
      final result = await remoteDataSource.getAdminDashboard(ownerId: ownerId, dateFilter: dateFilter);
      return Right(DashboardData(
        stats: result.toStatsEntity(),
        apsAlerts: result.toApsAlertsEntity(),
        topVehicle: result.toTopVehicleEntity(),
        topDriver: result.toTopDriverEntity(),
        vehicleLocations: result.toVehicleLocationsEntity(),
      ));
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, DashboardData>> getFleetDashboard({String? dateFilter}) async {
    try {
      final result = await remoteDataSource.getFleetDashboard(dateFilter: dateFilter);
      return Right(DashboardData(
        stats: result.toStatsEntity(),
        apsAlerts: result.toApsAlertsEntity(),
        topVehicle: result.toTopVehicleEntity(),
        topDriver: result.toTopDriverEntity(),
        vehicleLocations: result.toVehicleLocationsEntity(),
      ));
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }
}

class DashboardData {
  final DashboardStats? stats;
  final ApsAlerts? apsAlerts;
  final TopPerformingVehicle? topVehicle;
  final TopPerformingDriver? topDriver;
  final List<VehicleLocation> vehicleLocations;

  DashboardData({
    this.stats,
    this.apsAlerts,
    this.topVehicle,
    this.topDriver,
    this.vehicleLocations = const [],
  });
}
