import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';

enum PerformerType { vehicle, driver }

class TopPerformerCard extends StatelessWidget {
  final PerformerType type;
  final String id;
  final String identifier;
  final double score;
  final int kilometersDriven;
  final String? imageUrl;
  final String dateFilter;
  final void Function(String)? onDateFilterChanged;
  final VoidCallback? onTap;
  final bool isLoading;

  const TopPerformerCard({
    super.key,
    required this.type,
    required this.id,
    required this.identifier,
    required this.score,
    required this.kilometersDriven,
    this.imageUrl,
    this.dateFilter = 'week',
    this.onDateFilterChanged,
    this.onTap,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(16);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: AppColors.cardBackground,
        borderRadius: borderRadius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Stack(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeader(),
                    const SizedBox(height: 16),
                    Expanded(
                      child: Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: _buildDetails(),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            flex: 1,
                            child: _buildImage(),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (isLoading)
                  Positioned.fill(
                    child: Container(
                      color: AppColors.cardBackground.withValues(alpha: 0.8),
                      child: const Center(
                        child: SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          type == PerformerType.vehicle
              ? 'Top Performing Vehicle'
              : 'Top Performing Driver',
          style: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        _buildDateFilterDropdown(),
      ],
    );
  }

  Widget _buildDateFilterDropdown() {
    final displayText = dateFilter == 'month' ? 'This Month' : 'This Week';
    
    return PopupMenuButton<String>(
      offset: const Offset(0, 40),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      onSelected: (value) {
        onDateFilterChanged?.call(value);
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          value: 'week',
          child: Row(
            children: [
              Icon(
                dateFilter == 'week' ? Icons.check : null,
                size: 16,
                color: AppColors.primary,
              ),
              const SizedBox(width: 8),
              Text(
                'This Week',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: dateFilter == 'week' ? FontWeight.w600 : FontWeight.w400,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'month',
          child: Row(
            children: [
              Icon(
                dateFilter == 'month' ? Icons.check : null,
                size: 16,
                color: AppColors.primary,
              ),
              const SizedBox(width: 8),
              Text(
                'This Month',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: dateFilter == 'month' ? FontWeight.w600 : FontWeight.w400,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              displayText,
              style: GoogleFonts.inter(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.keyboard_arrow_down,
              size: 16,
              color: AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetails() {
    final idLabel = type == PerformerType.vehicle ? 'Vehicle ID' : 'Driver ID';
    final identifierLabel = type == PerformerType.vehicle
        ? 'Vehicle Number'
        : 'Driver License Number';
    final scoreLabel = 'APS Score';
    final scoreValue =
        type == PerformerType.vehicle ? '${score}/5' : '${score}/10';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: _buildDetailItem(idLabel, id),
            ),
            Expanded(
              child: _buildDetailItem(identifierLabel, identifier),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _buildDetailItem(scoreLabel, scoreValue),
            ),
            // Total Kms Driven hidden
            // Expanded(
            //   child: _buildDetailItem(
            //     'Total Kms Driven',
            //     '${_formatNumber(kilometersDriven)} kms',
            //   ),
            // ),
            const Expanded(child: SizedBox()),
          ],
        ),
      ],
    );
  }

  Widget _buildDetailItem(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 11,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _buildImage() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: AppColors.background,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: imageUrl != null && imageUrl!.isNotEmpty
            ? Image.network(
                imageUrl!,
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
                errorBuilder: (context, error, stackTrace) => Center(
                  child: Icon(
                    type == PerformerType.vehicle
                        ? LucideIcons.bus
                        : LucideIcons.user,
                    size: 48,
                    color: AppColors.textSecondary,
                  ),
                ),
              )
            : Center(
                child: Icon(
                  type == PerformerType.vehicle
                      ? LucideIcons.bus
                      : LucideIcons.user,
                  size: 48,
                  color: AppColors.textSecondary,
                ),
              ),
      ),
    );
  }

  String _formatNumber(int number) {
    if (number >= 1000) {
      return '${(number / 1000).toStringAsFixed(number % 1000 == 0 ? 0 : 1)},${(number % 1000).toString().padLeft(3, '0')}';
    }
    return number.toString();
  }
}
