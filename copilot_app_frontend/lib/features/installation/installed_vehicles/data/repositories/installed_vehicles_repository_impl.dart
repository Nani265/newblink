import 'package:dartz/dartz.dart';

import '../../../../../core/error/exceptions.dart';
import '../../../../../core/error/failures.dart';
import '../../domain/entities/installed_vehicle.dart';
import '../../domain/repositories/installed_vehicles_repository.dart';
import '../datasources/installed_vehicles_remote_datasource.dart';

class InstalledVehiclesRepositoryImpl implements InstalledVehiclesRepository {
  final InstalledVehiclesRemoteDataSource _remote;

  InstalledVehiclesRepositoryImpl(this._remote);

  @override
  Future<Either<Failure, InstalledVehiclesPage>> getInstalledVehicles({
    int page = 1,
    int limit = 20,
    String? search,
  }) async {
    try {
      final dto = await _remote.getInstalledVehicles(
        page: page,
        limit: limit,
        search: search,
      );
      return Right(InstalledVehiclesPage(
        items: dto.items.map((m) => m.toEntity()).toList(),
        page: dto.page,
        limit: dto.limit,
        total: dto.total,
      ));
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }
}
