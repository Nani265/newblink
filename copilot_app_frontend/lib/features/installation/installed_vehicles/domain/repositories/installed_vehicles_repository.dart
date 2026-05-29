import 'package:dartz/dartz.dart';

import '../../../../../core/error/failures.dart';
import '../entities/installed_vehicle.dart';

abstract class InstalledVehiclesRepository {
  Future<Either<Failure, InstalledVehiclesPage>> getInstalledVehicles({
    int page = 1,
    int limit = 20,
    String? search,
  });
}
