import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../../data/models/device_model.dart';
import '../../data/models/user_search_model.dart';
import '../entities/device.dart';

abstract class DeviceRepository {
  Future<Either<Failure, Device>> createDevice({
    required String deviceType,
    required int ownerId,
  });

  Future<Either<Failure, List<Device>>> getDevices({
    int page = 1,
    int limit = 50,
  });

  Future<Either<Failure, List<Device>>> searchDevices({
    required String query,
  });

  Future<Either<Failure, AssignDevice>> assignDevice({
    required int deviceId,
    required int userId,
  });

  Future<Either<Failure, void>> unassignDevice({
    required int id,
  });

  Future<Either<Failure, UnassignDeviceInfo>> getUnassignDeviceInfo({
    required int id,
  });

  Future<Either<Failure, void>> deleteDevice({
    required int id,
  });

  Future<Either<Failure, List<UserSearchResult>>> searchUsers({
    required String query,
  });

  Future<Either<Failure, List<UserSearchResult>>> getFleetOwners();
}
