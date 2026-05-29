import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';

/// Reusable footer widget with logo and copyright text
class AppFooter extends StatelessWidget {
  const AppFooter({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        // border: Border(
        //   top: BorderSide(color: AppColors.border, width: 1),
        // ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 500;
          if (isNarrow) {
            return Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.asset(
                  'assets/images/logo-footer.png',
                  height: 20,
                  fit: BoxFit.contain,
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: Text(
                  'Copyright 2026 © Quivive Automata Private Limited',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.instrumentSans(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                  ),
                ),
              ],
            );
          }
          return Row(
            children: [
              Image.asset(
                'assets/images/logo-footer.png',
                height: 28,
                fit: BoxFit.contain,
              ),
              const Spacer(),
              Text(
                'Copyright 2026 © Quivive Automata Private Limited',
                style: GoogleFonts.instrumentSans(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
