import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';
import '../services/barcode_api_service.dart';

// Conditional imports for web vs native
import 'barcode_scanner_web.dart' if (dart.library.io) 'barcode_scanner_native.dart' as scanner_impl;

/// Barcode Scanner Dialog - Works on Web (Chrome, Safari) and Mobile (iOS, Android)
class BarcodeScannerDialog {
  /// Opens camera and returns the scanned result
  static Future<ScanResult?> scan(
    BuildContext context, {
    String title = 'Scan QR Code',
    String? subtitle,
    bool validateWithBackend = true,
    String? scanContext,
  }) async {
    return showDialog<ScanResult>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _ScannerDialog(
        title: title,
        subtitle: subtitle,
        validateWithBackend: validateWithBackend,
        scanContext: scanContext,
      ),
    );
  }

  /// Legacy method - returns just the identifier string
  static Future<String?> show(
    BuildContext context, {
    String title = 'Scan QR Code',
    String? subtitle,
    bool validateWithBackend = true,
    String? scanContext,
  }) async {
    final result = await scan(
      context,
      title: title,
      subtitle: subtitle,
      validateWithBackend: validateWithBackend,
      scanContext: scanContext,
    );
    return result?.identifier;
  }
}

/// Scanner Dialog Widget
class _ScannerDialog extends StatefulWidget {
  final String title;
  final String? subtitle;
  final bool validateWithBackend;
  final String? scanContext;

  const _ScannerDialog({
    required this.title,
    this.subtitle,
    required this.validateWithBackend,
    this.scanContext,
  });

  @override
  State<_ScannerDialog> createState() => _ScannerDialogState();
}

class _ScannerDialogState extends State<_ScannerDialog> with SingleTickerProviderStateMixin {
  final String _scannerId = 'qr-scanner-${DateTime.now().millisecondsSinceEpoch}';
  bool _isStarting = true;
  bool _isProcessing = false;
  String? _errorMessage;
  bool _scanSuccess = false;
  
  // Animation for scan line
  late AnimationController _scanLineController;
  late Animation<double> _scanLineAnimation;

  @override
  void initState() {
    super.initState();
    _scanLineController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);
    _scanLineAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _scanLineController, curve: Curves.easeInOut),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startScanner();
    });
  }

  @override
  void dispose() {
    _scanLineController.dispose();
    scanner_impl.stopScanner(_scannerId);
    super.dispose();
  }

  Future<void> _startScanner() async {
    setState(() {
      _isStarting = true;
      _errorMessage = null;
    });

    try {
      await scanner_impl.startScanner(
        _scannerId,
        onSuccess: _onQrScanned,
        onError: _onErrorWithRetry,
      );
      if (mounted) {
        setState(() => _isStarting = false);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isStarting = false;
          _errorMessage = e.toString();
        });
      }
    }
  }
  
  void _onErrorWithRetry(String error) {
    // Don't auto-retry - show error immediately so user can click "Try Again"
    // This ensures the browser permission prompt appears on manual retry
    _onError(error);
  }

  void _onQrScanned(String code) async {
    if (_isProcessing) return;
    
    debugPrint('BarcodeScannerDialog: Scanned code: $code');

    setState(() {
      _isProcessing = true;
      _scanSuccess = true;
    });
    
    // Brief pause to show success feedback
    await Future.delayed(const Duration(milliseconds: 300));
    await scanner_impl.stopScanner(_scannerId);

    // Validate with backend if encrypted (use validate, not scan, to allow re-scanning)
    if (widget.validateWithBackend && code.startsWith('v1.')) {
      try {
        final apiService = BarcodeApiService();
        final response = await apiService.validateToken(code);

        if (mounted) {
          Navigator.of(context).pop(ScanResult(
            rawValue: code,
            identifier: response.identifier,
            type: response.type,
            meta: response.meta,
            isEncrypted: true,
            valid: response.valid,
            error: response.error,
          ));
        }
      } catch (e) {
        if (mounted) {
          Navigator.of(context).pop(ScanResult(
            rawValue: code,
            identifier: code,
            isEncrypted: true,
            valid: false,
            error: 'Validation failed: $e',
          ));
        }
      }
    } else {
      debugPrint('BarcodeScannerDialog: Returning identifier: $code');
      if (mounted) {
        Navigator.of(context).pop(ScanResult(
          rawValue: code,
          identifier: code,
          isEncrypted: false,
          valid: true,
        ));
      }
    }
  }

  void _onError(String error) {
    if (mounted) {
      setState(() {
        _isStarting = false;
        _errorMessage = error;
      });
    }
  }

  void _showManualEntry() async {
    await scanner_impl.stopScanner(_scannerId);

    if (!mounted) return;

    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Enter ID Manually'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Enter barcode or ID',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (value) => Navigator.pop(ctx, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Submit'),
          ),
        ],
      ),
    );

    if (result != null && result.isNotEmpty && mounted) {
      _onQrScanned(result);
    } else if (mounted) {
      _startScanner();
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final isSmallScreen = screenSize.width < 600;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.all(isSmallScreen ? 8 : 24),
      child: Container(
        width: isSmallScreen ? double.maxFinite : 500,
        height: isSmallScreen ? screenSize.height * 0.8 : 600,
        decoration: BoxDecoration(
          color: Colors.black,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            // Header
            _buildHeader(),
            
            // Scanner view
            Expanded(
              child: _isProcessing
                  ? _buildProcessingView()
                  : _errorMessage != null
                      ? _buildErrorView()
                      : _buildScannerView(),
            ),
            
            // Footer
            _buildFooter(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.grey[900]!, Colors.grey[800]!],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
      ),
      child: Row(
        children: [
          // Close button
          Material(
            color: Colors.white.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              onTap: () => Navigator.of(context).pop(),
              borderRadius: BorderRadius.circular(10),
              child: const Padding(
                padding: EdgeInsets.all(10),
                child: Icon(LucideIcons.x, color: Colors.white, size: 20),
              ),
            ),
          ),
          const SizedBox(width: 12),
          // Title
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.title,
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (widget.subtitle != null)
                  Text(
                    widget.subtitle!,
                    style: GoogleFonts.inter(
                      color: Colors.white60,
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
          ),
          // Manual entry button
          Material(
            color: AppColors.primary.withOpacity(0.2),
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              onTap: _showManualEntry,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(LucideIcons.keyboard, color: Colors.white, size: 16),
                    const SizedBox(width: 6),
                    Text(
                      'Manual',
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScannerView() {
    return Stack(
      children: [
        // Scanner element
        Positioned.fill(
          child: ClipRRect(
            borderRadius: BorderRadius.zero,
            child: scanner_impl.buildScannerView(_scannerId),
          ),
        ),
        
        // Scan overlay with frame
        if (!_isStarting)
          Positioned.fill(
            child: _buildScanOverlay(),
          ),
        
        // Loading overlay
        if (_isStarting)
          Container(
            color: Colors.black,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 3,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Initializing camera...',
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Please allow camera access if prompted',
                    style: GoogleFonts.inter(
                      color: Colors.white54,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
  
  Widget _buildScanOverlay() {
    const frameSize = 280.0;
    const cornerLength = 30.0;
    const cornerWidth = 4.0;
    final frameColor = _scanSuccess ? AppColors.success : AppColors.primary;
    
    return LayoutBuilder(
      builder: (context, constraints) {
        final centerX = constraints.maxWidth / 2;
        final centerY = constraints.maxHeight / 2;
        
        return Stack(
          children: [
            // Dark overlay with transparent center
            CustomPaint(
              size: Size(constraints.maxWidth, constraints.maxHeight),
              painter: _ScanOverlayPainter(
                frameSize: frameSize,
                overlayColor: Colors.black.withOpacity(0.6),
              ),
            ),
            
            // Scan frame corners
            Positioned(
              left: centerX - frameSize / 2,
              top: centerY - frameSize / 2,
              child: SizedBox(
                width: frameSize,
                height: frameSize,
                child: Stack(
                  children: [
                    // Top-left corner
                    Positioned(
                      left: 0,
                      top: 0,
                      child: _buildCorner(cornerLength, cornerWidth, frameColor, topLeft: true),
                    ),
                    // Top-right corner
                    Positioned(
                      right: 0,
                      top: 0,
                      child: _buildCorner(cornerLength, cornerWidth, frameColor, topRight: true),
                    ),
                    // Bottom-left corner
                    Positioned(
                      left: 0,
                      bottom: 0,
                      child: _buildCorner(cornerLength, cornerWidth, frameColor, bottomLeft: true),
                    ),
                    // Bottom-right corner
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: _buildCorner(cornerLength, cornerWidth, frameColor, bottomRight: true),
                    ),
                    
                    // Animated scan line
                    if (!_scanSuccess)
                      AnimatedBuilder(
                        animation: _scanLineAnimation,
                        builder: (context, child) {
                          return Positioned(
                            left: 10,
                            right: 10,
                            top: 10 + (frameSize - 20) * _scanLineAnimation.value,
                            child: Container(
                              height: 2,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.transparent,
                                    frameColor.withOpacity(0.8),
                                    frameColor,
                                    frameColor.withOpacity(0.8),
                                    Colors.transparent,
                                  ],
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: frameColor.withOpacity(0.5),
                                    blurRadius: 8,
                                    spreadRadius: 2,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    
                    // Success checkmark
                    if (_scanSuccess)
                      Center(
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppColors.success,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.success.withOpacity(0.4),
                                blurRadius: 20,
                                spreadRadius: 5,
                              ),
                            ],
                          ),
                          child: const Icon(
                            LucideIcons.check,
                            color: Colors.white,
                            size: 40,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            
            // Instruction text below frame
            Positioned(
              left: 0,
              right: 0,
              top: centerY + frameSize / 2 + 24,
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.6),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _scanSuccess ? LucideIcons.checkCircle2 : LucideIcons.scanLine,
                          color: _scanSuccess ? AppColors.success : Colors.white,
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _scanSuccess ? 'Code detected!' : 'Position barcode inside frame',
                          style: GoogleFonts.inter(
                            color: _scanSuccess ? AppColors.success : Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
  
  Widget _buildCorner(double length, double width, Color color, {
    bool topLeft = false,
    bool topRight = false,
    bool bottomLeft = false,
    bool bottomRight = false,
  }) {
    return SizedBox(
      width: length,
      height: length,
      child: CustomPaint(
        painter: _CornerPainter(
          color: color,
          strokeWidth: width,
          topLeft: topLeft,
          topRight: topRight,
          bottomLeft: bottomLeft,
          bottomRight: bottomRight,
        ),
      ),
    );
  }

  Widget _buildProcessingView() {
    return Container(
      color: Colors.black,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Success checkmark with glow
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.success,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.success.withOpacity(0.4),
                    blurRadius: 30,
                    spreadRadius: 10,
                  ),
                ],
              ),
              child: const Icon(
                LucideIcons.check,
                color: Colors.white,
                size: 48,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Code Scanned!',
              style: GoogleFonts.inter(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white.withOpacity(0.7),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  'Validating...',
                  style: GoogleFonts.inter(
                    color: Colors.white70,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorView() {
    return Container(
      color: Colors.black,
      padding: const EdgeInsets.all(32),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(LucideIcons.cameraOff, color: Colors.orange, size: 48),
            const SizedBox(height: 16),
            Text(
              'Camera Error',
              style: GoogleFonts.inter(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage ?? 'Unknown error',
              style: GoogleFonts.inter(color: Colors.white70, fontSize: 14),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _startScanner,
              icon: const Icon(LucideIcons.refreshCw),
              label: const Text('Try Again'),
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: _showManualEntry,
              icon: const Icon(LucideIcons.keyboard),
              label: const Text('Enter Manually'),
              style: TextButton.styleFrom(foregroundColor: Colors.white70),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFooter() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.grey[900],
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Tip icon
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: AppColors.info.withOpacity(0.2),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(LucideIcons.lightbulb, color: AppColors.info, size: 14),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              'Hold steady • Ensure good lighting • Avoid glare',
              style: GoogleFonts.inter(
                color: Colors.white60,
                fontSize: 12,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}

/// Result of barcode scan
class ScanResult {
  final String rawValue;
  final String? identifier;
  final String? type;
  final Map<String, dynamic>? meta;
  final bool isEncrypted;
  final bool valid;
  final String? error;
  final bool isManualEntry;

  ScanResult({
    required this.rawValue,
    this.identifier,
    this.type,
    this.meta,
    required this.isEncrypted,
    required this.valid,
    this.error,
    this.isManualEntry = false,
  });

  bool get isMfg => type == 'mfg';
  bool get isAsset => type == 'asset';
}

/// Text field with scan button
class BarcodeTextField extends StatelessWidget {
  final TextEditingController controller;
  final String? labelText;
  final String? hintText;
  final bool enabled;
  final String scannerTitle;
  final String? scannerSubtitle;
  final ValueChanged<String>? onScanned;

  const BarcodeTextField({
    super.key,
    required this.controller,
    this.labelText,
    this.hintText,
    this.enabled = true,
    this.scannerTitle = 'Scan Barcode',
    this.scannerSubtitle,
    this.onScanned,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      enabled: enabled,
      decoration: InputDecoration(
        labelText: labelText,
        hintText: hintText,
        suffixIcon: IconButton(
          icon: Icon(LucideIcons.scan, color: AppColors.primary),
          tooltip: 'Scan barcode',
          onPressed: enabled ? () => _openScanner(context) : null,
        ),
      ),
    );
  }

  Future<void> _openScanner(BuildContext context) async {
    final result = await BarcodeScannerDialog.show(
      context,
      title: scannerTitle,
      subtitle: scannerSubtitle,
    );

    if (result != null) {
      controller.text = result;
      onScanned?.call(result);
    }
  }
}

/// Custom painter for scan overlay with transparent center
class _ScanOverlayPainter extends CustomPainter {
  final double frameSize;
  final Color overlayColor;

  _ScanOverlayPainter({
    required this.frameSize,
    required this.overlayColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = overlayColor;
    
    final centerX = size.width / 2;
    final centerY = size.height / 2;
    final halfFrame = frameSize / 2;
    
    // Draw overlay with hole in center
    final path = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
      ..addRRect(RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(centerX, centerY), width: frameSize, height: frameSize),
        const Radius.circular(12),
      ))
      ..fillType = PathFillType.evenOdd;
    
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Custom painter for corner brackets
class _CornerPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final bool topLeft;
  final bool topRight;
  final bool bottomLeft;
  final bool bottomRight;

  _CornerPainter({
    required this.color,
    required this.strokeWidth,
    this.topLeft = false,
    this.topRight = false,
    this.bottomLeft = false,
    this.bottomRight = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path();
    
    if (topLeft) {
      path.moveTo(0, size.height);
      path.lineTo(0, 0);
      path.lineTo(size.width, 0);
    } else if (topRight) {
      path.moveTo(0, 0);
      path.lineTo(size.width, 0);
      path.lineTo(size.width, size.height);
    } else if (bottomLeft) {
      path.moveTo(0, 0);
      path.lineTo(0, size.height);
      path.lineTo(size.width, size.height);
    } else if (bottomRight) {
      path.moveTo(0, size.height);
      path.lineTo(size.width, size.height);
      path.lineTo(size.width, 0);
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
