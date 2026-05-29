import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/date_utils.dart';
import '../../domain/entities/pi_device.dart';

class DeviceStatusCard extends StatelessWidget {
  final PiDevice device;
  final bool isSelected;
  final VoidCallback onTap;

  const DeviceStatusCard({
    super.key,
    required this.device,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isSelected 
                ? AppColors.primary.withValues(alpha: 0.06)
                : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected 
                  ? AppColors.primary 
                  : device.hasAlert 
                      ? (device.isCritical ? AppColors.error : AppColors.warning)
                      : AppColors.border,
              width: isSelected || device.hasAlert ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header row
              Row(
                children: [
                  // Status dot
                  _StatusDot(isOnline: device.isOnline),
                  const SizedBox(width: 10),
                  // Device ID
                  Expanded(
                    child: Text(
                      device.deviceId,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  // Alert or CPU icon
                  if (device.hasAlert)
                    Icon(
                      LucideIcons.alertTriangle,
                      size: 16,
                      color: device.isCritical ? AppColors.error : AppColors.warning,
                    )
                  else
                    Icon(
                      LucideIcons.cpu,
                      size: 16,
                      color: AppColors.textSecondary.withValues(alpha: 0.5),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              // Info row - different for online/offline
              if (device.isOnline) ...[
                _OnlineInfo(device: device),
              ] else ...[
                _OfflineInfo(device: device),
              ],
              // Metrics for online devices
              if (device.isOnline && device.metrics != null) ...[
                const SizedBox(height: 10),
                _MetricsRow(metrics: device.metrics!),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusDot extends StatelessWidget {
  final bool isOnline;

  const _StatusDot({required this.isOnline});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isOnline ? AppColors.success : Colors.grey.shade400,
        boxShadow: isOnline
            ? [
                BoxShadow(
                  color: AppColors.success.withValues(alpha: 0.4),
                  blurRadius: 4,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
    );
  }
}

class _OnlineInfo extends StatelessWidget {
  final PiDevice device;

  const _OnlineInfo({required this.device});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // IP Address
        Icon(LucideIcons.network, size: 12, color: AppColors.textSecondary),
        const SizedBox(width: 4),
        Text(
          device.network?.ipAddress ?? '-',
          style: GoogleFonts.inter(
            fontSize: 11,
            color: AppColors.textSecondary,
          ),
        ),
        const Spacer(),
        // DMS Services status
        if (device.dmsServices != null) ...[
          _ServiceDot(active: device.dmsServices!.facial.active, label: 'F'),
          const SizedBox(width: 4),
          _ServiceDot(active: device.dmsServices!.getGpsData.active, label: 'G'),
          const SizedBox(width: 4),
          _ServiceDot(active: device.dmsServices!.uploadImages.active, label: 'U'),
          const SizedBox(width: 6),
          Text(
            '${device.dmsServices!.runningCount}/3',
            style: GoogleFonts.inter(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: device.dmsServices!.allRunning 
                  ? AppColors.success 
                  : device.dmsServices!.anyRunning 
                      ? AppColors.warning 
                      : AppColors.textSecondary,
            ),
          ),
        ] else ...[
          Icon(
            LucideIcons.layers,
            size: 12,
            color: AppColors.textSecondary,
          ),
          const SizedBox(width: 4),
          Text(
            'No DMS',
            style: GoogleFonts.inter(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ],
    );
  }
}

class _OfflineInfo extends StatelessWidget {
  final PiDevice device;

  const _OfflineInfo({required this.device});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(LucideIcons.clock, size: 12, color: AppColors.textSecondary),
        const SizedBox(width: 4),
        Text(
          'Last Seen',
          style: GoogleFonts.inter(
            fontSize: 11,
            color: AppColors.textSecondary,
          ),
        ),
        const Spacer(),
        Text(
          AppDateUtils.formatDisplay(device.lastSeen),
          style: GoogleFonts.inter(
            fontSize: 11,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _MetricsRow extends StatelessWidget {
  final DeviceQuickMetrics metrics;

  const _MetricsRow({required this.metrics});

  Color _getColor(double value, {bool isTemp = false}) {
    if (isTemp) {
      if (value >= 80) return AppColors.error;
      if (value >= 70) return AppColors.warning;
      return AppColors.success;
    }
    if (value >= 90) return AppColors.error;
    if (value >= 70) return AppColors.warning;
    return AppColors.primary;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _Metric(
            label: 'CPU',
            value: '${metrics.cpuPercent.toStringAsFixed(0)}%',
            color: _getColor(metrics.cpuPercent),
          ),
          _Metric(
            label: 'Temp',
            value: '${metrics.cpuTemp.toStringAsFixed(0)}°',
            color: _getColor(metrics.cpuTemp, isTemp: true),
          ),
          _Metric(
            label: 'RAM',
            value: '${metrics.memPercent.toStringAsFixed(0)}%',
            color: _getColor(metrics.memPercent),
          ),
          _Metric(
            label: 'Disk',
            value: '${metrics.diskPercent.toStringAsFixed(0)}%',
            color: _getColor(metrics.diskPercent),
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _Metric({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: GoogleFonts.inter(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 9,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

/// Service status dot indicator with label
class _ServiceDot extends StatelessWidget {
  final bool active;
  final String label;

  const _ServiceDot({
    required this.active,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: _getTooltip(),
      child: Container(
        width: 18,
        height: 18,
        decoration: BoxDecoration(
          color: active 
              ? AppColors.success.withValues(alpha: 0.15) 
              : Colors.grey.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: active 
                ? AppColors.success.withValues(alpha: 0.4) 
                : Colors.grey.withValues(alpha: 0.4),
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: active ? AppColors.success : Colors.grey,
            ),
          ),
        ),
      ),
    );
  }

  String _getTooltip() {
    switch (label) {
      case 'F':
        return active ? 'Facial: Running' : 'Facial: Stopped';
      case 'G':
        return active ? 'GPS Data: Running' : 'GPS Data: Stopped';
      case 'U':
        return active ? 'Upload: Running' : 'Upload: Stopped';
      default:
        return active ? 'Running' : 'Stopped';
    }
  }
}
