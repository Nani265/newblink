import 'package:equatable/equatable.dart';

import '../../data/models/user_search_model.dart';
import '../../domain/entities/device.dart';

enum DeviceStatus { initial, loading, success, failure }

class DeviceState extends Equatable {
  final DeviceStatus status;
  final List<Device> devices;
  final String? errorMessage;
  final bool isCreating;
  final bool isAssigning;
  final List<UserSearchResult> searchedUsers;
  final bool isSearchingUsers;
  final List<UserSearchResult> fleetOwners;
  final bool isLoadingFleetOwners;

  const DeviceState({
    this.status = DeviceStatus.initial,
    this.devices = const [],
    this.errorMessage,
    this.isCreating = false,
    this.isAssigning = false,
    this.searchedUsers = const [],
    this.isSearchingUsers = false,
    this.fleetOwners = const [],
    this.isLoadingFleetOwners = false,
  });

  DeviceState copyWith({
    DeviceStatus? status,
    List<Device>? devices,
    String? errorMessage,
    bool? isCreating,
    bool? isAssigning,
    List<UserSearchResult>? searchedUsers,
    bool? isSearchingUsers,
    List<UserSearchResult>? fleetOwners,
    bool? isLoadingFleetOwners,
  }) {
    return DeviceState(
      status: status ?? this.status,
      devices: devices ?? this.devices,
      errorMessage: errorMessage,
      isCreating: isCreating ?? this.isCreating,
      isAssigning: isAssigning ?? this.isAssigning,
      searchedUsers: searchedUsers ?? this.searchedUsers,
      isSearchingUsers: isSearchingUsers ?? this.isSearchingUsers,
      fleetOwners: fleetOwners ?? this.fleetOwners,
      isLoadingFleetOwners: isLoadingFleetOwners ?? this.isLoadingFleetOwners,
    );
  }

  @override
  List<Object?> get props => [status, devices, errorMessage, isCreating, isAssigning, searchedUsers, isSearchingUsers, fleetOwners, isLoadingFleetOwners];
}
