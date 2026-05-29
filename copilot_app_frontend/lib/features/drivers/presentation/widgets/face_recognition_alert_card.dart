import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:timeago/timeago.dart' as timeago;

import '../../../../core/theme/app_colors.dart';
import '../../data/models/face_recognition_models.dart';

class FaceRecognitionAlertCard extends StatelessWidget {
  final FaceRecognitionAlertModel alert;
  final VoidCallback? onMarkAsRead;
  final VoidCallback? onResolve;
  final VoidCallback? onTap;

  const FaceRecognitionAlertCard({
    super.key,
    required this.alert,
    this.onMarkAsRead,
    this.onResolve,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: alert.isRead ? AppColors.cardBackground : AppColors.primary.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: alert.isRead ? AppColors.border : AppColors.primary.withValues(alpha: 0.3),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _buildAlertIcon(),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              alert.alertTypeDisplay,
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: _getAlertColor(),
                              ),
                            ),
                          ),
                          if (!alert.isRead)
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      if (alert.vehicle != null)
                        Text(
                          '${alert.vehicle!.vehicleName} (${alert.vehicle!.plateNumber})',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              alert.message,
              style: GoogleFonts.inter(
                fontSize: 13,
                color: AppColors.textPrimary,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (alert.imageUrl != null) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  alert.imageUrl!,
                  height: 120,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    height: 120,
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Center(
                      child: Icon(LucideIcons.imageOff, color: AppColors.textSecondary),
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(
                  LucideIcons.clock,
                  size: 12,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 4),
                Text(
                  timeago.format(alert.createdAt),
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
                const Spacer(),
                if (!alert.isResolved) ...[
                  if (!alert.isRead && onMarkAsRead != null)
                    TextButton.icon(
                      onPressed: onMarkAsRead,
                      icon: const Icon(LucideIcons.check, size: 14),
                      label: Text('Mark Read', style: GoogleFonts.inter(fontSize: 11)),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.textSecondary,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  if (onResolve != null)
                    TextButton.icon(
                      onPressed: onResolve,
                      icon: const Icon(LucideIcons.checkCircle, size: 14),
                      label: Text('Resolve', style: GoogleFonts.inter(fontSize: 11)),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.success,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                ] else
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(LucideIcons.checkCircle2, size: 12, color: AppColors.success),
                        const SizedBox(width: 4),
                        Text(
                          'Resolved',
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                            color: AppColors.success,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAlertIcon() {
    IconData icon;
    Color bgColor;
    Color iconColor;

    switch (alert.alertType) {
      case 'mismatch':
        icon = LucideIcons.userX;
        bgColor = AppColors.error.withValues(alpha: 0.1);
        iconColor = AppColors.error;
        break;
      case 'no_match':
        icon = LucideIcons.helpCircle;
        bgColor = AppColors.warning.withValues(alpha: 0.1);
        iconColor = AppColors.warning;
        break;
      case 'no_face':
        icon = LucideIcons.eyeOff;
        bgColor = AppColors.textSecondary.withValues(alpha: 0.1);
        iconColor = AppColors.textSecondary;
        break;
      case 'unknown_face':
        icon = LucideIcons.userX;
        bgColor = AppColors.warning.withValues(alpha: 0.1);
        iconColor = AppColors.warning;
        break;
      default:
        icon = LucideIcons.alertTriangle;
        bgColor = AppColors.warning.withValues(alpha: 0.1);
        iconColor = AppColors.warning;
    }

    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(icon, size: 20, color: iconColor),
    );
  }

  Color _getAlertColor() {
    switch (alert.alertType) {
      case 'mismatch':
        return AppColors.error;
      case 'no_match':
        return AppColors.warning;
      case 'no_face':
        return AppColors.textSecondary;
      default:
        return AppColors.warning;
    }
  }
}
