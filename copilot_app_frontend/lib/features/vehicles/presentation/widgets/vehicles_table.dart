import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/vehicle_model.dart';
import '../bloc/vehicles_state.dart';

class VehiclesTable extends StatelessWidget {
  final List<VehicleModel> vehicles;
  final int startIndex;
  final Map<int, VehicleStatusInfo> vehicleStatuses;
  final Function(VehicleModel)? onViewVehicle;
  final Function(VehicleModel)? onEditVehicle;
  final Function(VehicleModel)? onDeleteVehicle;
  final Function(VehicleModel)? onAssignFleetOwner;
  final bool isAdmin;

  const VehiclesTable({
    super.key,
    required this.vehicles,
    required this.startIndex,
    this.vehicleStatuses = const {},
    this.onViewVehicle,
    this.onEditVehicle,
    this.onDeleteVehicle,
    this.onAssignFleetOwner,
    this.isAdmin = false,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 600) {
          return _buildCardList();
        }
        return _buildTable(context);
      },
    );
  }

  // ── Mobile card list ──────────────────────────────────────────────────────

  Widget _buildCardList() {
    return ListView.builder(
      padding: EdgeInsets.zero,
      itemCount: vehicles.length,
      itemBuilder: (context, index) {
        final vehicle = vehicles[index];
        final statusInfo = vehicleStatuses[vehicle.id];
        final isRunning = statusInfo?.isRunning ?? (vehicle.isActive == 1);
        return _VehicleCardItem(
          vehicle: vehicle,
          serialNumber: startIndex + index + 1,
          isRunning: isRunning,
          isAdmin: isAdmin,
          onView: onViewVehicle,
          onEdit: onEditVehicle,
          onDelete: onDeleteVehicle,
          onAssign: onAssignFleetOwner,
        );
      },
    );
  }

  // ── Desktop table ─────────────────────────────────────────────────────────

  Widget _buildTable(BuildContext context) {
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
            child: ListView.separated(
              itemCount: vehicles.length,
              separatorBuilder: (context, index) =>
                  const Divider(height: 1, color: AppColors.border),
              itemBuilder: (context, index) =>
                  _buildRow(context, vehicles[index], startIndex + index + 1),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Row(
        children: [
          _buildHeaderCell('S.No', flex: 1),
          _buildHeaderCell('Vehicle ID', flex: 2),
          _buildHeaderCell('Vehicle Number', flex: 2),
          _buildHeaderCell('Status', flex: 2),
          _buildHeaderCell('APS Score', flex: 2),
          _buildHeaderCell('Actions', flex: 2, alignment: TextAlign.center),
        ],
      ),
    );
  }

  Widget _buildHeaderCell(String text,
      {int flex = 1, TextAlign alignment = TextAlign.left}) {
    return Expanded(
      flex: flex,
      child: Text(
        text,
        textAlign: alignment,
        style: GoogleFonts.inter(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }

  Widget _buildRow(BuildContext context, VehicleModel vehicle, int serialNumber) {
    final statusInfo = vehicleStatuses[vehicle.id];
    final isRunning = statusInfo?.isRunning ?? (vehicle.isActive == 1);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Row(
        children: [
          _buildCell(serialNumber.toString(), flex: 1),
          _buildCell(
              vehicle.vehicleCode.isNotEmpty
                  ? vehicle.vehicleCode
                  : vehicle.id.toString(),
              flex: 2),
          _buildCell(
              vehicle.plateNumber.isNotEmpty
                  ? vehicle.plateNumber
                  : vehicle.vehicleName,
              flex: 2),
          Expanded(flex: 2, child: _buildStatusBadge(isRunning)),
          Expanded(flex: 2, child: _buildScoreBadge(vehicle.apsScore)),
          Expanded(flex: 2, child: _buildActions(context, vehicle)),
        ],
      ),
    );
  }

  Widget _buildCell(String text, {int flex = 1}) {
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

  Widget _buildStatusBadge(bool isActive) {
    final backgroundColor = isActive
        ? AppColors.success.withValues(alpha: 0.1)
        : AppColors.error.withValues(alpha: 0.1);
    final textColor = isActive ? AppColors.success : AppColors.error;
    final text = isActive ? 'Running' : 'Idle';
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration:
                    BoxDecoration(color: textColor, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Text(
                text,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: textColor,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildScoreBadge(double score) {
    return Row(
      children: [
        Text(
          score.toStringAsFixed(
              score.truncateToDouble() == score ? 1 : 2),
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(width: 2),
        const Icon(Icons.star, size: 14, color: AppColors.warning),
      ],
    );
  }

  Widget _buildActions(BuildContext context, VehicleModel vehicle) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _buildIconButton(LucideIcons.eye, () => onViewVehicle?.call(vehicle)),
          const SizedBox(width: 8),
          _buildIconButton(LucideIcons.edit, () => onEditVehicle?.call(vehicle)),
          const SizedBox(width: 8),
          _buildIconButton(
              LucideIcons.trash2, () => onDeleteVehicle?.call(vehicle)),
          if (isAdmin) ...[
            const SizedBox(width: 8),
            _buildIconButton(LucideIcons.userPlus,
                () => onAssignFleetOwner?.call(vehicle),
                tooltip: 'Assign to Fleet Owner'),
          ],
        ],
      ),
    );
  }

  Widget _buildIconButton(IconData icon, VoidCallback onTap,
      {String? tooltip}) {
    final button = InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Icon(icon, size: 16, color: AppColors.textSecondary),
      ),
    );
    if (tooltip != null) return Tooltip(message: tooltip, child: button);
    return button;
  }
}

// ── Mobile expandable card ────────────────────────────────────────────────────

class _VehicleCardItem extends StatefulWidget {
  final VehicleModel vehicle;
  final int serialNumber;
  final bool isRunning;
  final bool isAdmin;
  final Function(VehicleModel)? onView;
  final Function(VehicleModel)? onEdit;
  final Function(VehicleModel)? onDelete;
  final Function(VehicleModel)? onAssign;

  const _VehicleCardItem({
    required this.vehicle,
    required this.serialNumber,
    required this.isRunning,
    required this.isAdmin,
    this.onView,
    this.onEdit,
    this.onDelete,
    this.onAssign,
  });

  @override
  State<_VehicleCardItem> createState() => _VehicleCardItemState();
}

class _VehicleCardItemState extends State<_VehicleCardItem> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final v = widget.vehicle;
    final vehicleId =
        v.vehicleCode.isNotEmpty ? v.vehicleCode : v.id.toString();
    final plateNumber =
        v.plateNumber.isNotEmpty ? v.plateNumber : v.vehicleName;
    final statusColor = widget.isRunning ? AppColors.success : AppColors.error;
    final statusText = widget.isRunning ? 'Running' : 'Idle';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: () => setState(() => _expanded = !_expanded),
          borderRadius: BorderRadius.circular(12),
          child: Column(
            children: [
              // ── Always-visible header row ──
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${widget.serialNumber}',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            vehicleId,
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            plateNumber,
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: statusColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            statusText,
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: statusColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    AnimatedRotation(
                      turns: _expanded ? 0.5 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: const Icon(LucideIcons.chevronDown,
                          size: 16, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              // ── Expanded detail row ──
              if (_expanded) ...[
                const Divider(height: 1, color: AppColors.border),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  child: Row(
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'APS Score',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Text(
                                v.apsScore.toStringAsFixed(
                                    v.apsScore.truncateToDouble() == v.apsScore
                                        ? 1
                                        : 2),
                                style: GoogleFonts.inter(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(width: 2),
                              const Icon(Icons.star,
                                  size: 14, color: AppColors.warning),
                            ],
                          ),
                        ],
                      ),
                      const Spacer(),
                      _actionBtn(LucideIcons.eye, 'View',
                          () => widget.onView?.call(v)),
                      const SizedBox(width: 6),
                      _actionBtn(LucideIcons.edit, 'Edit',
                          () => widget.onEdit?.call(v)),
                      const SizedBox(width: 6),
                      _actionBtn(LucideIcons.trash2, 'Delete',
                          () => widget.onDelete?.call(v),
                          destructive: true),
                      if (widget.isAdmin) ...[
                        const SizedBox(width: 6),
                        _actionBtn(LucideIcons.userPlus, 'Assign',
                            () => widget.onAssign?.call(v)),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _actionBtn(IconData icon, String label, VoidCallback onTap,
      {bool destructive = false}) {
    final color = destructive ? AppColors.error : AppColors.textSecondary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: destructive
              ? AppColors.error.withValues(alpha: 0.08)
              : AppColors.background,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: destructive
                ? AppColors.error.withValues(alpha: 0.3)
                : AppColors.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
