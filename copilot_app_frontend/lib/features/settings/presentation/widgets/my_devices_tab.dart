import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../devices/domain/entities/device.dart' as entities;
import '../../../devices/presentation/bloc/device_cubit.dart';
import '../../../devices/presentation/bloc/device_state.dart';

/// Tab for fleet owners to view their assigned devices in Settings
class MyDevicesTab extends StatefulWidget {
  const MyDevicesTab({super.key});

  @override
  State<MyDevicesTab> createState() => _MyDevicesTabState();
}

class _MyDevicesTabState extends State<MyDevicesTab> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => sl<DeviceCubit>()..loadDevices(),
      child: Builder(
        builder: (context) {
          return Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(context),
                const SizedBox(height: 24),
                _buildSearchBar(context),
                const SizedBox(height: 24),
                Expanded(child: _buildDevicesList()),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            LucideIcons.cpu,
            color: AppColors.primary,
            size: 24,
          ),
        ),
        const SizedBox(width: 16),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'My Devices',
              style: GoogleFonts.inter(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'View all devices assigned to you',
              style: GoogleFonts.inter(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSearchBar(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: 'Search devices by ID...',
              hintStyle: GoogleFonts.inter(color: AppColors.textSecondary),
              prefixIcon: Icon(LucideIcons.search, color: AppColors.textSecondary, size: 20),
              filled: true,
              fillColor: AppColors.background,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onChanged: (value) {
              context.read<DeviceCubit>().searchDevices(value);
            },
          ),
        ),
        const SizedBox(width: 16),
        IconButton(
          onPressed: () => context.read<DeviceCubit>().loadDevices(),
          icon: const Icon(LucideIcons.refreshCw),
          tooltip: 'Refresh',
          style: IconButton.styleFrom(
            backgroundColor: AppColors.background,
            padding: const EdgeInsets.all(14),
          ),
        ),
      ],
    );
  }

  Widget _buildDevicesList() {
    return BlocBuilder<DeviceCubit, DeviceState>(
      builder: (context, state) {
        if (state.status == DeviceStatus.loading) {
          return const Center(child: CircularProgressIndicator());
        }

        if (state.status == DeviceStatus.failure) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(LucideIcons.alertCircle, size: 48, color: AppColors.error),
                const SizedBox(height: 16),
                Text(
                  state.errorMessage ?? 'Failed to load devices',
                  style: GoogleFonts.inter(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => context.read<DeviceCubit>().loadDevices(),
                  icon: const Icon(LucideIcons.refreshCw, size: 18),
                  label: const Text('Retry'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          );
        }

        if (state.devices.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(LucideIcons.cpu, size: 64, color: AppColors.textSecondary),
                const SizedBox(height: 16),
                Text(
                  'No devices assigned',
                  style: GoogleFonts.inter(
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Contact your administrator to get devices assigned',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          );
        }

        return LayoutBuilder(
          builder: (context, constraints) {
            final crossAxisCount = constraints.maxWidth < 400 ? 1 : constraints.maxWidth < 700 ? 2 : 3;
            return GridView.builder(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio: crossAxisCount == 1 ? 2.5 : 1.5,
              ),
              itemCount: state.devices.length,
              itemBuilder: (context, index) {
                final device = state.devices[index];
                return _buildDeviceCard(device);
              },
            );
          },
        );
      },
    );
  }

  Widget _buildDeviceCard(device) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _getDeviceTypeColor(device.deviceType).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  _getDeviceIcon(device.deviceType),
                  color: _getDeviceTypeColor(device.deviceType),
                  size: 24,
                ),
              ),
              const Spacer(),
              Flexible(child: _buildStatusBadge(device.state)),
            ],
          ),
          const Spacer(),
          Text(
            device.deviceId,
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            'Type: ${device.deviceType}',
            style: GoogleFonts.inter(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(LucideIcons.calendar, size: 14, color: AppColors.textSecondary),
              const SizedBox(width: 6),
              Text(
                DateFormat('MMM dd, yyyy').format(device.createdAt),
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Color _getDeviceTypeColor(String type) {
    switch (type.toUpperCase()) {
      case 'DC':
        return const Color(0xFF3B82F6);
      case 'GPS':
        return const Color(0xFF10B981);
      case 'CAM':
        return const Color(0xFFF59E0B);
      default:
        return const Color(0xFF64748B);
    }
  }

  IconData _getDeviceIcon(String type) {
    switch (type.toUpperCase()) {
      case 'DC':
        return LucideIcons.cpu;
      case 'GPS':
        return LucideIcons.mapPin;
      case 'CAM':
        return LucideIcons.camera;
      default:
        return LucideIcons.hardDrive;
    }
  }

  Widget _buildStatusBadge(entities.DeviceState state) {
    final stateInfo = _getStateInfo(state);
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerRight,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: stateInfo.color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: stateInfo.color,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              stateInfo.label,
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: stateInfo.color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  ({String label, Color color}) _getStateInfo(entities.DeviceState state) {
    switch (state) {
      case entities.DeviceState.manufactured:
        return (label: 'Manufactured', color: const Color(0xFF64748B));
      case entities.DeviceState.provisioned:
        return (label: 'Provisioned', color: const Color(0xFF0EA5E9));
      case entities.DeviceState.assigned:
        return (label: 'Assigned', color: const Color(0xFF8B5CF6));
      case entities.DeviceState.installed:
        return (label: 'Installed', color: const Color(0xFF6366F1));
      case entities.DeviceState.active:
        return (label: 'Active', color: const Color(0xFF10B981));
      case entities.DeviceState.suspended:
        return (label: 'Suspended', color: const Color(0xFFF59E0B));
      case entities.DeviceState.decommissioned:
        return (label: 'Decommissioned', color: const Color(0xFFEF4444));
      case entities.DeviceState.created:
        return (label: 'Created', color: const Color(0xFF94A3B8));
    }
  }
}
