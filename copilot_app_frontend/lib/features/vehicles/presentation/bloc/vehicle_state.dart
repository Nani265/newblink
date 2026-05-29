import 'package:equatable/equatable.dart';

import '../../data/models/vehicle_model.dart';

abstract class VehicleState extends Equatable {
  const VehicleState();

  @override
  List<Object?> get props => [];
}

class VehicleInitial extends VehicleState {}

class VehicleLoading extends VehicleState {}

class VehicleLoaded extends VehicleState {
  final List<VehicleModel> vehicles;
  final int currentPage;
  final bool hasMore;

  const VehicleLoaded({
    required this.vehicles,
    this.currentPage = 1,
    this.hasMore = true,
  });

  @override
  List<Object?> get props => [vehicles, currentPage, hasMore];

  VehicleLoaded copyWith({
    List<VehicleModel>? vehicles,
    int? currentPage,
    bool? hasMore,
  }) {
    return VehicleLoaded(
      vehicles: vehicles ?? this.vehicles,
      currentPage: currentPage ?? this.currentPage,
      hasMore: hasMore ?? this.hasMore,
    );
  }
}

class VehicleDetailLoaded extends VehicleState {
  final VehicleModel vehicle;

  const VehicleDetailLoaded(this.vehicle);

  @override
  List<Object?> get props => [vehicle];
}

class VehicleError extends VehicleState {
  final String message;

  const VehicleError(this.message);

  @override
  List<Object?> get props => [message];
}

class VehicleActionSuccess extends VehicleState {
  final String message;

  const VehicleActionSuccess(this.message);

  @override
  List<Object?> get props => [message];
}
