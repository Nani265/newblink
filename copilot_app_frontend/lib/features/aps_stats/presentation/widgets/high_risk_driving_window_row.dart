import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/aps_stats.dart';

class HighRiskDrivingWindowRow extends StatelessWidget {
  final RiskTimeframe data;
  final Color highColor;
  final Color lowColor;
  final Color trackColor;

  const HighRiskDrivingWindowRow({
    super.key,
    required this.data,
    required this.highColor,
    required this.lowColor,
    required this.trackColor,
  });

  static String assetForTimeframe(String label) {
    switch (label) {
      case '22:00-02:00 AM':
        return 'assets/icons/night.svg';
      case '02:00-06:00 AM':
        return 'assets/icons/sun-rise.svg';
      default:
        return 'assets/icons/day.svg';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isHigh = data.riskLevel == RiskLevel.high;
    final fillColor = isHigh ? highColor : lowColor;
    final percentage = data.percentage.clamp(0, 100);
    final eventsLabel = NumberFormat.decimalPattern().format(data.value);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.08),
            shape: BoxShape.circle,
          ),
          padding: const EdgeInsets.all(10),
          child: SvgPicture.asset(
            assetForTimeframe(data.timeframe),
            width: 20,
            height: 20,
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 150,
          child: Text(
            data.timeframe,
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: Stack(
                  children: [
                    Container(height: 10, color: trackColor),
                    FractionallySizedBox(
                      widthFactor: percentage / 100.0,
                      child: Container(height: 10, color: fillColor),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '$eventsLabel events',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  Text(
                    '$percentage%',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Container(
          width: 90,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: fillColor.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            isHigh ? 'High Risk' : 'Low Risk',
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: fillColor,
            ),
          ),
        ),
      ],
    );
  }
}
