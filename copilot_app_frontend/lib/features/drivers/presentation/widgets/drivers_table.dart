import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/driver_model.dart';

class DriversTable extends StatelessWidget {
  final List<DriverModel> drivers;
  final int startIndex;
  final Map<int, String> driverStatuses;
  final bool isAdmin;
  final Function(DriverModel)? onViewDriver;
  final Function(DriverModel)? onEditDriver;
  final Function(DriverModel)? onDeleteDriver;
  final Function(DriverModel)? onTransferDriver;

  const DriversTable({
    super.key,
    required this.drivers,
    required this.startIndex,
    this.driverStatuses = const {},
    this.isAdmin = false,
    this.onViewDriver,
    this.onEditDriver,
    this.onDeleteDriver,
    this.onTransferDriver,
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
      itemCount: drivers.length,
      itemBuilder: (context, index) {
        final driver = drivers[index];
        final status =
            driverStatuses[driver.id] ?? (driver.isActive ? 'Active' : 'Idle');
        return _DriverCardItem(
          driver: driver,
          serialNumber: startIndex + index + 1,
          status: status,
          isAdmin: isAdmin,
          onView: onViewDriver,
          onEdit: onEditDriver,
          onDelete: onDeleteDriver,
          onTransfer: onTransferDriver,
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
              itemCount: drivers.length,
              separatorBuilder: (context, index) =>
                  const Divider(height: 1, color: AppColors.border),
              itemBuilder: (context, index) =>
                  _buildRow(context, drivers[index], startIndex + index + 1),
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
          _buildHeaderCell('Driver ID', flex: 2),
          _buildHeaderCell('License Number', flex: 3),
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

  Widget _buildRow(BuildContext context, DriverModel driver, int serialNumber) {
    final driverStatus =
        driverStatuses[driver.id] ?? (driver.isActive ? 'Active' : 'Idle');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Row(
        children: [
          _buildCell(serialNumber.toString(), flex: 1),
          _buildCell(driver.name, flex: 2),
          _buildCell(driver.licenceNumber ?? '-', flex: 3),
          Expanded(flex: 2, child: _buildDriverStatusBadge(driverStatus)),
          Expanded(flex: 2, child: _buildScoreBadge(driver.apsScore)),
          Expanded(flex: 2, child: _buildActions(context, driver)),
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

  Widget _buildDriverStatusBadge(String status) {
    Color backgroundColor;
    Color textColor;
    String displayText;
    switch (status) {
      case 'Active':
        backgroundColor = AppColors.success.withValues(alpha: 0.1);
        textColor = AppColors.success;
        displayText = 'Active';
        break;
      case 'Sleeping':
        backgroundColor = AppColors.error.withValues(alpha: 0.1);
        textColor = AppColors.error;
        displayText = 'Sleeping';
        break;
      case 'Yawning':
        backgroundColor = const Color(0xFFFF9F43).withValues(alpha: 0.1);
        textColor = const Color(0xFFFF9F43);
        displayText = 'Fatigued';
        break;
      case 'NoFace':
        backgroundColor = const Color(0xFFFF9F43).withValues(alpha: 0.1);
        textColor = const Color(0xFFFF9F43);
        displayText = 'No Face';
        break;
      case 'OverSpeeding':
        backgroundColor = const Color(0xFFFF9F43).withValues(alpha: 0.1);
        textColor = const Color(0xFFFF9F43);
        displayText = 'Speeding';
        break;
      case 'RashDriving':
        backgroundColor = AppColors.error.withValues(alpha: 0.1);
        textColor = AppColors.error;
        displayText = 'Rash';
        break;
      case 'Idle':
      default:
        backgroundColor = AppColors.textSecondary.withValues(alpha: 0.1);
        textColor = AppColors.textSecondary;
        displayText = 'Idle';
    }
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Container(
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
              displayText,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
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

  Widget _buildActions(BuildContext context, DriverModel driver) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _buildIconButton(LucideIcons.eye, () => onViewDriver?.call(driver)),
          const SizedBox(width: 8),
          _buildIconButton(LucideIcons.edit, () => onEditDriver?.call(driver)),
          const SizedBox(width: 8),
          _buildIconButton(
              LucideIcons.trash2, () => onDeleteDriver?.call(driver)),
          if (isAdmin) ...[
            const SizedBox(width: 8),
            _buildIconButton(LucideIcons.arrowRightLeft,
                () => onTransferDriver?.call(driver)),
          ],
        ],
      ),
    );
  }

  Widget _buildIconButton(IconData icon, VoidCallback onTap) {
    return InkWell(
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
  }
}

// ── Mobile expandable card ────────────────────────────────────────────────────

class _DriverCardItem extends StatefulWidget {
  final DriverModel driver;
  final int serialNumber;
  final String status;
  final bool isAdmin;
  final Function(DriverModel)? onView;
  final Function(DriverModel)? onEdit;
  final Function(DriverModel)? onDelete;
  final Function(DriverModel)? onTransfer;

  const _DriverCardItem({
    required this.driver,
    required this.serialNumber,
    required this.status,
    required this.isAdmin,
    this.onView,
    this.onEdit,
    this.onDelete,
    this.onTransfer,
  });

  @override
  State<_DriverCardItem> createState() => _DriverCardItemState();
}

class _DriverCardItemState extends State<_DriverCardItem> {
  bool _expanded = false;

  ({Color bg, Color text, String label}) _statusInfo(String status) {
    switch (status) {
      case 'Active':
        return (bg: AppColors.success.withValues(alpha: 0.1), text: AppColors.success, label: 'Active');
      case 'Sleeping':
        return (bg: AppColors.error.withValues(alpha: 0.1), text: AppColors.error, label: 'Sleeping');
      case 'Yawning':
        return (bg: const Color(0xFFFF9F43).withValues(alpha: 0.1), text: const Color(0xFFFF9F43), label: 'Fatigued');
      case 'NoFace':
        return (bg: const Color(0xFFFF9F43).withValues(alpha: 0.1), text: const Color(0xFFFF9F43), label: 'No Face');
      case 'OverSpeeding':
        return (bg: const Color(0xFFFF9F43).withValues(alpha: 0.1), text: const Color(0xFFFF9F43), label: 'Speeding');
      case 'RashDriving':
        return (bg: AppColors.error.withValues(alpha: 0.1), text: AppColors.error, label: 'Rash');
      default:
        return (bg: AppColors.textSecondary.withValues(alpha: 0.1), text: AppColors.textSecondary, label: 'Idle');
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.driver;
    final si = _statusInfo(widget.status);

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
                            d.name,
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            d.licenceNumber ?? '-',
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
                        color: si.bg,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: si.text,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            si.label,
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: si.text,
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
                                d.apsScore.toStringAsFixed(
                                    d.apsScore.truncateToDouble() == d.apsScore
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
                          () => widget.onView?.call(d)),
                      const SizedBox(width: 6),
                      _actionBtn(LucideIcons.edit, 'Edit',
                          () => widget.onEdit?.call(d)),
                      const SizedBox(width: 6),
                      _actionBtn(LucideIcons.trash2, 'Delete',
                          () => widget.onDelete?.call(d),
                          destructive: true),
                      if (widget.isAdmin) ...[
                        const SizedBox(width: 6),
                        _actionBtn(LucideIcons.arrowRightLeft, 'Transfer',
                            () => widget.onTransfer?.call(d)),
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
