import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/date_utils.dart';
import '../../domain/entities/installed_vehicle.dart';

class InstalledVehiclesTable extends StatelessWidget {
  final List<InstalledVehicle> vehicles;

  /// For paginated pages, the starting offset so S.No continues numbering.
  /// Row [i] shows serial number [startIndex + i + 1].
  final int startIndex;

  const InstalledVehiclesTable({
    super.key,
    required this.vehicles,
    this.startIndex = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          _buildHeader(),
          const Divider(height: 1, color: AppColors.border),
          Expanded(
            child: vehicles.isEmpty
                ? _buildEmptyState()
                : ListView.separated(
                    itemCount: vehicles.length,
                    separatorBuilder: (context, index) =>
                        const Divider(height: 1, color: AppColors.border),
                    itemBuilder: (context, index) => _buildRow(
                      vehicles[index],
                      startIndex + index + 1,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  // ── Header ────────────────────────────────────────────────────────────────

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Row(
        children: [
          _headerCell('#', flex: 1),
          _headerCell('Vehicle ID', flex: 2),
          _headerCell('Device ID', flex: 2),
          _headerCell('Status', flex: 2),
          _headerCell('Verification', flex: 3),
          _headerCell('Installed At', flex: 3),
          _headerCell('Last Data Received', flex: 3),
        ],
      ),
    );
  }

  Widget _headerCell(String text, {int flex = 1}) {
    return Expanded(
      flex: flex,
      child: Text(
        text,
        style: GoogleFonts.inter(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }

  // ── Body row ──────────────────────────────────────────────────────────────

  Widget _buildRow(InstalledVehicle vehicle, int serialNumber) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Row(
        children: [
          _cell(serialNumber.toString(), flex: 1),
          _cell(vehicle.vehicleCode, flex: 2),
          _cell(vehicle.deviceId, flex: 2),
          Expanded(flex: 2, child: _telemetryChip(vehicle.telemetryStatus)),
          Expanded(flex: 3, child: _verificationChip(vehicle.dataVerified)),
          _cell(_formatDate(vehicle.installedAt), flex: 3),
          _cell(_formatDate(vehicle.lastDataReceivedAt), flex: 3),
        ],
      ),
    );
  }

  Widget _cell(String text, {int flex = 1}) {
    return Expanded(
      flex: flex,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.inter(fontSize: 14, color: AppColors.textPrimary),
      ),
    );
  }

  // ── Status chip ───────────────────────────────────────────────────────────

  Widget _telemetryChip(TelemetryStatus status) {
    final Color color;
    final String label;

    switch (status) {
      case TelemetryStatus.running:
        color = AppColors.success;
        label = 'Running';
        break;
      case TelemetryStatus.idle:
        color = AppColors.warning;
        label = 'Idle';
        break;
      case TelemetryStatus.noData:
        color = AppColors.textSecondary;
        label = 'No data';
        break;
    }

    return _chip(label: label, color: color);
  }

  Widget _verificationChip(bool verified) {
    return verified
        ? _chip(label: 'Verified', color: AppColors.success)
        : _chip(label: 'Pending verification', color: AppColors.warning);
  }

  Widget _chip({required String label, required Color color}) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ),
    );
  }

  // ── Empty state ───────────────────────────────────────────────────────────

  Widget _buildEmptyState() {
    return Center(
      child: Text(
        'No installed vehicles yet.',
        style: GoogleFonts.inter(
          fontSize: 14,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  /// Formats a nullable DateTime using the project's display format
  /// (dd MMM yyyy, hh:mm a in IST). Returns '—' (em-dash) for null.
  String _formatDate(DateTime? dt) {
    if (dt == null) return '—';
    return AppDateUtils.formatDisplay(dt);
  }
}
