import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../../data/models/trip_model.dart';
import '../../data/models/vehicle_detail_model.dart';
import '../../data/models/vehicle_model.dart';

abstract class VehicleRepository {
  Future<Either<Failure, List<VehicleModel>>> getVehicles({int page = 1, int limit = 10});
  Future<Either<Failure, VehicleModel>> getVehicle(int id);
  Future<Either<Failure, VehicleDetailModel>> getVehicleDetail(int id);
  Future<Either<Failure, VehicleTrackModel?>> getVehicleTrack(int id);
  Future<Either<Failure, VehicleGraphModel>> getVehicleGraph(int id);
  Future<Either<Failure, VehicleModel>> createVehicle(Map<String, dynamic> data);
  Future<Either<Failure, VehicleModel>> updateVehicle(int id, Map<String, dynamic> data);
  Future<Either<Failure, void>> deleteVehicle(int id);
  
  // Trip/Route methods
  Future<Either<Failure, VehicleLiveLocation?>> getVehicleLiveLocation(int id);
  Future<Either<Failure, List<TripLogEntry>>> getTripLogs(int id, {int limit = 50});
  Future<Either<Failure, List<RoutePoint>>> getRoutesByDate(int vehicleId, String date);
  
  // Batch status for table display
  Future<Either<Failure, Map<int, Map<String, String>>>> getBatchVehicleStatus(List<int> vehicleIds);
  
  // Admin: Assign vehicle to fleet owner
  Future<Either<Failure, void>> assignVehicleToFleetOwner(int vehicleId, int ownerId);
}
