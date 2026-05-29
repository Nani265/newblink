import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/bloc/auth_cubit.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../widgets/driver_aps_alerts_card.dart';
import '../widgets/driver_aps_feed_card.dart';
import '../widgets/driver_trip_logs_card.dart';
import '../../data/models/driver_detail_model.dart';
import '../bloc/driver_detail_cubit.dart';

class DriverDetailPage extends StatelessWidget {
  final String? driverId;

  const DriverDetailPage({super.key, this.driverId});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) {
        final cubit = sl<DriverDetailCubit>();
        if (driverId != null) {
          cubit.loadDriverDetail(int.tryParse(driverId!) ?? 0);
        }
        return cubit;
      },
      child: const DriverDetailView(),
    );
  }
}

class DriverDetailView extends StatelessWidget {
  const DriverDetailView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: BlocBuilder<DriverDetailCubit, DriverDetailState>(
        builder: (context, state) {
          if (state is DriverDetailLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state is DriverDetailError) {
            return Center(
              child: Text(
                state.message,
                style: GoogleFonts.inter(color: AppColors.error),
              ),
            );
          }

          if (state is DriverDetailLoaded) {
            final vehicleId = state.liveStatus?.vehicleId;
            return SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  _buildTopSection(state.driver, vehicleId),
                  const SizedBox(height: 24),
                  _buildBottomSection(context, state.driver),
                ],
              ),
            );
          }

          return const SizedBox.shrink();
        },
      ),
    );
  }

  Widget _buildTopSection(DriverDetailModel driver, int? vehicleId) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 700;
        if (isNarrow) {
          return Column(
            children: [
              _buildDriverInfoCard(driver),
              const SizedBox(height: 24),
              _buildTripLogsCard(driver.id, vehicleId),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 2, child: _buildDriverInfoCard(driver)),
            const SizedBox(width: 24),
            Expanded(flex: 2, child: _buildTripLogsCard(driver.id, vehicleId)),
          ],
        );
      },
    );
  }

  Widget _buildDriverInfoCard(DriverDetailModel driver) {
    final photoColumn = Column(
      children: [
        Container(
          height: 120,
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: AppColors.background,
          ),
          child: driver.image != null && driver.image!.isNotEmpty
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    driver.image!,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => _buildPlaceholderImage(),
                  ),
                )
              : _buildPlaceholderImage(),
        ),
        const SizedBox(height: 8),
        Text('Driver Photo', style: GoogleFonts.inter(fontSize: 11, color: AppColors.textSecondary)),
        const SizedBox(height: 12),
        Container(
          height: 120,
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: AppColors.background,
          ),
          child: driver.licenceImage != null && driver.licenceImage!.isNotEmpty
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    driver.licenceImage!,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => _buildLicencePlaceholder(),
                  ),
                )
              : _buildLicencePlaceholder(),
        ),
        const SizedBox(height: 8),
        Text('Licence Image', style: GoogleFonts.inter(fontSize: 11, color: AppColors.textSecondary)),
      ],
    );

    final infoGrid = BlocBuilder<DriverDetailCubit, DriverDetailState>(
      builder: (context, state) {
        String driverStatus = 'Idle';
        if (state is DriverDetailLoaded && state.liveStatus != null) {
          driverStatus = state.liveStatus!.statusLabel;
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(child: _buildInfoItem('Driver ID', driver.id.toString())),
              Expanded(child: _buildInfoItem('Phone', driver.phone)),
            ]),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: _buildInfoItem('Driver Name', driver.name)),
              Expanded(child: _buildInfoItem('APS Score', '${driver.apsScore.toStringAsFixed(2)}/5')),
            ]),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: _buildInfoItem('Total Alerts', '${driver.totalAlerts}')),
              Expanded(child: _buildInfoItem('Licence No.', driver.licenceNumber ?? 'N/A')),
            ]),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: _buildInfoItem('Joined', _formatDate(driver.createdAt))),
              Expanded(child: _buildDriverStatusItem('Status', driverStatus)),
            ]),
          ],
        );
      },
    );

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 420;
          if (isNarrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                infoGrid,
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(child: photoColumn),
                  ],
                ),
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: infoGrid),
              const SizedBox(width: 24),
              SizedBox(width: 140, child: photoColumn),
            ],
          );
        },
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  Widget _buildPlaceholderImage() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.blue.shade700,
            Colors.purple.shade700,
          ],
        ),
      ),
      child: const Center(
        child: Icon(
          LucideIcons.user,
          size: 48,
          color: Colors.white,
        ),
      ),
    );
  }

  Widget _buildLicencePlaceholder() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: AppColors.border.withOpacity(0.3),
      ),
      child: const Center(
        child: Icon(
          LucideIcons.creditCard,
          size: 36,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }

  Widget _buildInfoItem(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildDriverStatusItem(String label, String value) {
    // Determine color based on driver status
    Color statusColor;
    switch (value) {
      case 'Active':
        statusColor = AppColors.success;
        break;
      case 'Idle':
        statusColor = AppColors.textSecondary;
        break;
      case 'Drowsy/Sleeping':
      case 'Rash Driving':
        statusColor = AppColors.error;
        break;
      case 'Fatigued':
      case 'Over Speeding':
      case 'No Face':
        statusColor = const Color(0xFFFF9F43); // Orange for warnings
        break;
      default:
        statusColor = AppColors.textPrimary;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: statusColor,
          ),
        ),
      ],
    );
  }

  Widget _buildTripLogsCard(int driverId, int? vehicleId) {
    if (vehicleId == null) {
      return Container(
        height: 300,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Trip Logs',
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const Spacer(),
            Center(
              child: Column(
                children: [
                  Icon(
                    LucideIcons.mapPin,
                    size: 48,
                    color: AppColors.textSecondary.withOpacity(0.5),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'No vehicle assigned',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Trip logs will appear once the driver is assigned to a vehicle',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppColors.textSecondary.withOpacity(0.7),
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            const Spacer(),
          ],
        ),
      );
    }
    return SizedBox(
      height: 300,
      child: DriverTripLogsCard(driverId: driverId, vehicleId: vehicleId),
    );
  }

  Widget _buildBottomSection(BuildContext context, DriverDetailModel driver) {
    final authState = context.read<AuthCubit>().state;
    final isFleetOwner = authState is AuthAuthenticated && authState.user.isFleetOwner;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: DriverApsFeedCard(
            driverId: driver.id,
            useDetailedLayout: isFleetOwner,
          ),
        ),
        const SizedBox(width: 24),
        Expanded(
          flex: 1,
          child: DriverApsAlertsCard(
            driverId: driver.id,
            initialSleeping: driver.sleepingCount,
            initialYawning: driver.yawningCount,
            initialRashDriving: driver.rashDrivingCount,
            initialOverspeed: driver.overSpeedingCount,
            initialNoFace: driver.noFaceCount,
          ),
        ),
      ],
    );
  }
}
