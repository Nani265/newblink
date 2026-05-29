import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../theme/app_colors.dart';

enum SuccessType { added, updated, deleted }

class SuccessDialog extends StatelessWidget {
  final SuccessType type;
  final String entityName; // e.g., "Fleet", "Vehicle", "Driver"
  final VoidCallback? onDismiss;
  final String? buttonText;

  const SuccessDialog({
    super.key,
    required this.type,
    required this.entityName,
    this.onDismiss,
    this.buttonText,
  });

  String get _title {
    switch (type) {
      case SuccessType.added:
        return 'Record added';
      case SuccessType.updated:
        return 'Record updated';
      case SuccessType.deleted:
        return 'Record deleted';
    }
  }

  String get _message {
    switch (type) {
      case SuccessType.added:
        return 'New $entityName record has been added successfully.';
      case SuccessType.updated:
        return '$entityName record has been updated successfully.';
      case SuccessType.deleted:
        return '$entityName record has been deleted successfully.';
    }
  }

  String get _defaultButtonText {
    return 'View ${entityName}s';
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 400,
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Success icon
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                LucideIcons.check,
                color: Colors.white,
                size: 32,
              ),
            ),
            const SizedBox(height: 24),
            // Title
            Text(
              _title,
              style: GoogleFonts.inter(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            // Message
            Text(
              _message,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 14,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 24),
            // Button
            SizedBox(
              width: 200,
              height: 44,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  onDismiss?.call();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(
                  buttonText ?? _defaultButtonText,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Future<void> show(
    BuildContext context, {
    required SuccessType type,
    required String entityName,
    VoidCallback? onDismiss,
    String? buttonText,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => SuccessDialog(
        type: type,
        entityName: entityName,
        onDismiss: onDismiss,
        buttonText: buttonText,
      ),
    );
  }
}
