import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../../data/models/driver_detail_model.dart';
import '../../data/models/driver_model.dart';

abstract class DriverRepository {
  Future<Either<Failure, List<DriverModel>>> getDrivers({int page = 1, int limit = 10});
  Future<Either<Failure, DriverDetailModel>> getDriverDetail(int id);
  Future<Either<Failure, DriverPerformanceModel?>> getDriverPerformance(int vehicleId);
  Future<Either<Failure, DriverLiveStatus>> getDriverLiveStatus(int id);
  Future<Either<Failure, Map<int, String>>> getBatchDriverStatus(List<int> driverIds);
  Future<Either<Failure, DriverModel>> createDriver(Map<String, dynamic> data);
  Future<Either<Failure, DriverModel>> updateDriver(int id, Map<String, dynamic> data);
  Future<Either<Failure, void>> deleteDriver(int id);
  Future<Either<Failure, DriverModel>> transferDriver(int driverId, int newOwnerId);
}
