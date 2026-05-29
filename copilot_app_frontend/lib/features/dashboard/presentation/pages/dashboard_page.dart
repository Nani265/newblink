import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive.dart';
import '../bloc/dashboard_cubit.dart';
import '../bloc/dashboard_state.dart';
import '../widgets/aps_alerts_card.dart';
import '../widgets/aps_feed_card.dart';
import '../widgets/fleet_details_card.dart';
import '../widgets/stat_card.dart';
import '../widgets/top_performer_card.dart';
import '../widgets/vehicle_map_card.dart';

class DashboardPage extends StatelessWidget {
  final void Function(String vehicleId)? onViewVehicle;
  final void Function(String driverId)? onViewDriver;
  final bool isFleetOwner;
  final String? fleetName;
  final String? fleetImage;

  const DashboardPage({
    super.key,
    this.onViewVehicle,
    this.onViewDriver,
    this.isFleetOwner = false,
    this.fleetName,
    this.fleetImage,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) {
        final cubit = sl<DashboardCubit>();
        if (isFleetOwner) {
          cubit.loadFleetDashboardData();
        } else {
          cubit.loadDashboardData();
        }
        return cubit;
      },
      child: DashboardView(
        onViewVehicle: onViewVehicle,
        onViewDriver: onViewDriver,
        fleetName: fleetName,
        fleetImage: fleetImage,
      ),
    );
  }
}

class DashboardView extends StatelessWidget {
  final void Function(String vehicleId)? onViewVehicle;
  final void Function(String driverId)? onViewDriver;
  final String? fleetName;
  final String? fleetImage;

  const DashboardView({
    super.key,
    this.onViewVehicle,
    this.onViewDriver,
    this.fleetName,
    this.fleetImage,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.background,
      child: BlocBuilder<DashboardCubit, DashboardState>(
        builder: (context, state) {
          if (state.status == DashboardStatus.loading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state.status == DashboardStatus.error) {
            return Center(
              child: Text(
                state.errorMessage ?? 'An error occurred',
                style: GoogleFonts.inter(color: AppColors.error),
              ),
            );
          }

          return _buildDashboardContent(context, state);
        },
      ),
    );
  }

  Widget _buildDashboardContent(BuildContext context, DashboardState state) {
    final padding = Responsive.contentPadding(context);
    return SingleChildScrollView(
      padding: padding,
      child: Column(
        children: [
          _buildStatsRow(state),
          const SizedBox(height: 24),
          _buildFleetDetailsAndFeedRow(context, state),
          const SizedBox(height: 24),
          _buildApsAlertsAndMapRow(context, state),
          const SizedBox(height: 24),
          _buildBottomRow(context, state),
        ],
      ),
    );
  }

  Widget _buildStatsRow(DashboardState state) {
    final stats = state.stats;
    if (stats == null) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        // Stack cards vertically on very narrow content areas (mobile)
        final isMobile = constraints.maxWidth < 480;

        final cards = [
          StatCard(
            title: 'Total Vehicles',
            value: stats.totalVehicles.toString(),
            indicatorColor: AppColors.total,
            svgIcon: 'assets/icons/total-vehicle.svg',
          ),
          StatCard(
            title: 'Running Vehicles',
            value: stats.runningVehicles.toString(),
            indicatorColor: AppColors.running,
            svgIcon: 'assets/icons/running-vehicles.svg',
          ),
          StatCard(
            title: 'Idle Vehicles',
            value: stats.idleVehicles.toString(),
            indicatorColor: AppColors.idle,
            svgIcon: 'assets/icons/idle-vehicles.svg',
          ),
        ];

        if (isMobile) {
          return Column(
            children: [
              SizedBox(height: 112, child: cards[0]),
              const SizedBox(height: 12),
              SizedBox(height: 112, child: cards[1]),
              const SizedBox(height: 12),
              SizedBox(height: 112, child: cards[2]),
            ],
          );
        }

        return SizedBox(
          height: 120,
          child: Row(
            children: [
              Expanded(child: cards[0]),
              const SizedBox(width: 16),
              Expanded(child: cards[1]),
              const SizedBox(width: 16),
              Expanded(child: cards[2]),
            ],
          ),
        );
      },
    );
  }

  Widget _buildApsAlertsAndMapRow(BuildContext context, DashboardState state) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 900;

        if (isWide) {
          return SizedBox(
            height: 450,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: state.apsAlerts != null
                      ? ApsAlertsCard(initialAlerts: state.apsAlerts!)
                      : const SizedBox.shrink(),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: VehicleMapCard(
                    locations: state.vehicleLocations,
                    onVehicleTap: onViewVehicle,
                  ),
                ),
              ],
            ),
          );
        }

        return Column(
          children: [
            SizedBox(
              height: 400,
              child: state.apsAlerts != null
                  ? ApsAlertsCard(initialAlerts: state.apsAlerts!)
                  : const SizedBox.shrink(),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 400,
              child: VehicleMapCard(
                locations: state.vehicleLocations,
                onVehicleTap: onViewVehicle,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildFleetDetailsAndFeedRow(BuildContext context, DashboardState state) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 900;

        if (isWide) {
          return SizedBox(
            height: 450,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: FleetDetailsCard(
                    fleetName: fleetName ?? 'Fleet',
                    fleetImage: fleetImage,
                    totalKilometers: state.stats?.totalKilometers ?? 0,
                    averageSpeed: state.stats?.averageSpeed ?? 0,
                    onDateFilterChanged: (filter) async {
                      await context.read<DashboardCubit>().changeFleetDetailsDateFilter(filter);
                    },
                  ),
                ),
                const SizedBox(width: 16),
                const Expanded(child: ApsFeedCard()),
              ],
            ),
          );
        }

        return Column(
          children: [
            SizedBox(
              height: 460,
              child: FleetDetailsCard(
                fleetName: fleetName ?? 'Fleet',
                fleetImage: fleetImage,
                totalKilometers: state.stats?.totalKilometers ?? 0,
                averageSpeed: state.stats?.averageSpeed ?? 0,
                onDateFilterChanged: (filter) async {
                  await context.read<DashboardCubit>().changeFleetDetailsDateFilter(filter);
                },
              ),
            ),
            const SizedBox(height: 16),
            const SizedBox(height: 400, child: ApsFeedCard()),
          ],
        );
      },
    );
  }

  Widget _buildBottomRow(BuildContext context, DashboardState state) {
    final cubit = context.read<DashboardCubit>();

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 700;

        if (isWide) {
          return SizedBox(
            height: 200,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: state.topVehicle != null
                      ? TopPerformerCard(
                          type: PerformerType.vehicle,
                          id: state.topVehicle!.vehicleId,
                          identifier: state.topVehicle!.vehicleNumber,
                          score: state.topVehicle!.apsScore,
                          kilometersDriven: state.topVehicle!.totalKilometersDriven,
                          imageUrl: state.topVehicle!.imageUrl,
                          dateFilter: state.topVehicleDateFilter,
                          isLoading: state.isTopVehicleLoading,
                          onDateFilterChanged: (filter) {
                            cubit.changeTopVehicleDateFilter(filter);
                          },
                          onTap: onViewVehicle == null
                              ? null
                              : () => onViewVehicle!(state.topVehicle!.vehicleId),
                        )
                      : const SizedBox.shrink(),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: state.topDriver != null
                      ? TopPerformerCard(
                          type: PerformerType.driver,
                          id: state.topDriver!.driverId,
                          identifier: state.topDriver!.driverLicenseNumber,
                          score: state.topDriver!.apsScore,
                          kilometersDriven: state.topDriver!.totalKilometersDriven,
                          imageUrl: state.topDriver!.imageUrl,
                          dateFilter: state.topDriverDateFilter,
                          isLoading: state.isTopDriverLoading,
                          onDateFilterChanged: (filter) {
                            cubit.changeTopDriverDateFilter(filter);
                          },
                          onTap: onViewDriver == null
                              ? null
                              : () => onViewDriver!(state.topDriver!.driverId),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          );
        }

        return Column(
          children: [
            SizedBox(
              height: 200,
              child: state.topVehicle != null
                  ? TopPerformerCard(
                      type: PerformerType.vehicle,
                      id: state.topVehicle!.vehicleId,
                      identifier: state.topVehicle!.vehicleNumber,
                      score: state.topVehicle!.apsScore,
                      kilometersDriven: state.topVehicle!.totalKilometersDriven,
                      imageUrl: state.topVehicle!.imageUrl,
                      dateFilter: state.topVehicleDateFilter,
                      isLoading: state.isTopVehicleLoading,
                      onDateFilterChanged: (filter) {
                        cubit.changeTopVehicleDateFilter(filter);
                      },
                      onTap: onViewVehicle == null
                          ? null
                          : () => onViewVehicle!(state.topVehicle!.vehicleId),
                    )
                  : const SizedBox.shrink(),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 200,
              child: state.topDriver != null
                  ? TopPerformerCard(
                      type: PerformerType.driver,
                      id: state.topDriver!.driverId,
                      identifier: state.topDriver!.driverLicenseNumber,
                      score: state.topDriver!.apsScore,
                      kilometersDriven: state.topDriver!.totalKilometersDriven,
                      imageUrl: state.topDriver!.imageUrl,
                      dateFilter: state.topDriverDateFilter,
                      isLoading: state.isTopDriverLoading,
                      onDateFilterChanged: (filter) {
                        cubit.changeTopDriverDateFilter(filter);
                      },
                      onTap: onViewDriver == null
                          ? null
                          : () => onViewDriver!(state.topDriver!.driverId),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        );
      },
    );
  }
}
