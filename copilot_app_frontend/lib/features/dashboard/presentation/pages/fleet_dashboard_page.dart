import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/theme/app_colors.dart';
import '../bloc/dashboard_cubit.dart';
import '../bloc/dashboard_state.dart';
import '../widgets/aps_alerts_card.dart';
import '../widgets/aps_feed_card.dart';
import '../widgets/fleet_details_card.dart';
import '../widgets/stat_card.dart';
import '../widgets/top_performer_card.dart';
import '../widgets/vehicle_map_card.dart';

class FleetDashboardPage extends StatelessWidget {
  final int fleetId;
  final String fleetName;
  final VoidCallback? onBack;
  final void Function(String vehicleId)? onViewVehicle;
  final void Function(String driverId)? onViewDriver;

  const FleetDashboardPage({
    super.key,
    required this.fleetId,
    required this.fleetName,
    this.onBack,
    this.onViewVehicle,
    this.onViewDriver,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => sl<DashboardCubit>()..loadFleetOwnerDashboard(fleetId),
      child: FleetDashboardView(
        fleetId: fleetId,
        fleetName: fleetName,
        onBack: onBack,
        onViewVehicle: onViewVehicle,
        onViewDriver: onViewDriver,
      ),
    );
  }
}

class FleetDashboardView extends StatelessWidget {
  final int fleetId;
  final String fleetName;
  final VoidCallback? onBack;
  final void Function(String vehicleId)? onViewVehicle;
  final void Function(String driverId)? onViewDriver;

  const FleetDashboardView({
    super.key,
    required this.fleetId,
    required this.fleetName,
    this.onBack,
    this.onViewVehicle,
    this.onViewDriver,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.background,
      child: BlocBuilder<DashboardCubit, DashboardState>(
        builder: (context, state) {
          if (state.status == DashboardStatus.loading) {
            return const Center(
              child: CircularProgressIndicator(),
            );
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
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with back button and fleet name
          Row(
            children: [
              if (onBack != null)
                IconButton(
                  onPressed: onBack,
                  icon: const Icon(LucideIcons.arrowLeft),
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.cardBackground,
                    foregroundColor: AppColors.textPrimary,
                  ),
                ),
              if (onBack != null) const SizedBox(width: 12),
              Text(
                fleetName,
                style: GoogleFonts.inter(
                  fontSize: 24,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          // Stats row
          _buildStatsRow(state),
          const SizedBox(height: 24),
          // APS Alerts and Vehicle Map row (top)
          _buildApsAlertsAndMapRow(context, state),
          const SizedBox(height: 24),
          // Fleet Details and APS Feed row
          _buildFleetDetailsAndFeedRow(context, state),
          const SizedBox(height: 24),
          // Bottom row - Top Performers
          _buildBottomRow(context, state),
        ],
      ),
    );
  }

  Widget _buildStatsRow(DashboardState state) {
    final stats = state.stats;
    if (stats == null) return const SizedBox.shrink();

    return SizedBox(
      height: 120,
      child: Row(
        children: [
          Expanded(
            child: StatCard(
              title: 'Total Vehicles',
              value: stats.totalVehicles.toString(),
              indicatorColor: AppColors.total,
              svgIcon: 'assets/icons/total-vehicle.svg',
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: StatCard(
              title: 'Running Vehicles',
              value: stats.runningVehicles.toString(),
              indicatorColor: AppColors.running,
              svgIcon: 'assets/icons/running-vehicles.svg',
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: StatCard(
              title: 'Idle Vehicles',
              value: stats.idleVehicles.toString(),
              indicatorColor: AppColors.idle,
              svgIcon: 'assets/icons/idle-vehicles.svg',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildApsAlertsAndMapRow(BuildContext context, DashboardState state) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 1000;

        if (isWide) {
          return SizedBox(
            height: 450,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: state.apsAlerts != null
                      ? ApsAlertsCard(initialAlerts: state.apsAlerts!, ownerId: fleetId)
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
              height: 450,
              child: state.apsAlerts != null
                  ? ApsAlertsCard(initialAlerts: state.apsAlerts!, ownerId: fleetId)
                  : const SizedBox.shrink(),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 450,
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
        final isWide = constraints.maxWidth > 1000;

        if (isWide) {
          return SizedBox(
            height: 450,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: FleetDetailsCard(
                    fleetName: fleetName,
                    totalKilometers: state.stats?.totalKilometers ?? 0,
                    averageSpeed: state.stats?.averageSpeed ?? 0,
                    onDateFilterChanged: (filter) async {
                      await context.read<DashboardCubit>().changeFleetDetailsDateFilter(filter);
                    },
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: ApsFeedCard(ownerId: fleetId),
                ),
              ],
            ),
          );
        }

        return Column(
          children: [
            SizedBox(
              height: 450,
              child: FleetDetailsCard(
                fleetName: fleetName,
                totalKilometers: state.stats?.totalKilometers ?? 0,
                averageSpeed: state.stats?.averageSpeed ?? 0,
                onDateFilterChanged: (filter) async {
                  await context.read<DashboardCubit>().changeFleetDetailsDateFilter(filter);
                },
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 450,
              child: ApsFeedCard(ownerId: fleetId),
            ),
          ],
        );
      },
    );
  }

  Widget _buildBottomRow(BuildContext context, DashboardState state) {
    final cubit = context.read<DashboardCubit>();
    
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 800;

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
                          kilometersDriven:
                              state.topVehicle!.totalKilometersDriven,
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
                          kilometersDriven:
                              state.topDriver!.totalKilometersDriven,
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
