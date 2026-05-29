import 'package:equatable/equatable.dart';

import '../../domain/entities/installed_vehicle.dart';

enum InstalledVehiclesStatus { initial, loading, loaded, error }

class InstalledVehiclesState extends Equatable {
  final InstalledVehiclesStatus status;
  final List<InstalledVehicle> items;
  final int page;
  final int limit;
  final int total;
  final String search;
  final String? errorMessage;

  const InstalledVehiclesState({
    this.status = InstalledVehiclesStatus.initial,
    this.items = const [],
    this.page = 1,
    this.limit = 20,
    this.total = 0,
    this.search = '',
    this.errorMessage,
  });

  InstalledVehiclesState copyWith({
    InstalledVehiclesStatus? status,
    List<InstalledVehicle>? items,
    int? page,
    int? limit,
    int? total,
    String? search,
    String? errorMessage,
    bool clearError = false,
  }) =>
      InstalledVehiclesState(
        status: status ?? this.status,
        items: items ?? this.items,
        page: page ?? this.page,
        limit: limit ?? this.limit,
        total: total ?? this.total,
        search: search ?? this.search,
        errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      );

  int get totalPages => total == 0 ? 1 : ((total + limit - 1) ~/ limit);

  @override
  List<Object?> get props =>
      [status, items, page, limit, total, search, errorMessage];
}
