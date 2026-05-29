import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../theme/app_colors.dart';

/// Non-web fallback when WebRTC viewer iframe is unavailable.
class LiveWebRtcViewer extends StatelessWidget {
  final String roomId;

  const LiveWebRtcViewer({super.key, this.roomId = 'default'});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: Colors.black,
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(LucideIcons.video, size: 48, color: Colors.white.withValues(alpha: 0.5)),
            const SizedBox(height: 12),
            Text(
              'Live stream requires Flutter web',
              style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}
