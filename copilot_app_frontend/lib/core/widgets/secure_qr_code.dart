import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../services/secure_barcode_service.dart';
import '../theme/app_colors.dart';

/// Secure QR Code Widget
/// Generates encrypted QR codes that only your system can read
class SecureQrCode extends StatefulWidget {
  final String type;
  final String identifier;
  final Map<String, dynamic>? meta;
  final int expiryMinutes;
  final double size;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final bool showExpiry;
  final bool showRefreshButton;
  final VoidCallback? onRefresh;

  const SecureQrCode({
    super.key,
    required this.type,
    required this.identifier,
    this.meta,
    this.expiryMinutes = 5,
    this.size = 200,
    this.backgroundColor,
    this.foregroundColor,
    this.showExpiry = true,
    this.showRefreshButton = true,
    this.onRefresh,
  });

  /// Create QR for device
  factory SecureQrCode.device({
    Key? key,
    required String deviceId,
    Map<String, dynamic>? meta,
    double size = 200,
    bool showExpiry = true,
  }) => SecureQrCode(
    key: key,
    type: 'device',
    identifier: deviceId,
    meta: meta,
    size: size,
    showExpiry: showExpiry,
  );

  /// Create QR for inventory
  factory SecureQrCode.inventory({
    Key? key,
    required String inventoryId,
    Map<String, dynamic>? meta,
    double size = 200,
    bool showExpiry = true,
  }) => SecureQrCode(
    key: key,
    type: 'inventory',
    identifier: inventoryId,
    meta: meta,
    size: size,
    showExpiry: showExpiry,
  );

  /// Create QR for manufacturing
  factory SecureQrCode.mfg({
    Key? key,
    required String mfgId,
    Map<String, dynamic>? meta,
    double size = 200,
    bool showExpiry = true,
  }) => SecureQrCode(
    key: key,
    type: 'mfg',
    identifier: mfgId,
    meta: meta,
    size: size,
    showExpiry: showExpiry,
  );

  @override
  State<SecureQrCode> createState() => _SecureQrCodeState();
}

class _SecureQrCodeState extends State<SecureQrCode> {
  String? _token;
  DateTime? _expiryTime;
  String? _error;
  int _rebuildKey = 0; // Force QrImageView rebuild

  @override
  void initState() {
    super.initState();
    _generateToken();
  }

  @override
  void didUpdateWidget(SecureQrCode oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.identifier != widget.identifier ||
        oldWidget.type != widget.type) {
      _generateToken();
    }
  }

  Future<void> _generateToken() async {
    try {
      // Always ensure service is initialized (it handles its own state)
      await SecureBarcode.initialize();
      
      // Check if widget is still mounted
      if (!mounted) {
        debugPrint('SecureQrCode: Widget unmounted, skipping setState');
        return;
      }
      
      // Check if service is ready
      if (!SecureBarcode.instance.isReady) {
        debugPrint('SecureQrCode: Service not ready after initialization');
        setState(() {
          _error = 'Encryption service not ready';
          _token = null;
        });
        return;
      }

      final token = SecureBarcode.createToken(
        type: widget.type,
        identifier: widget.identifier,
        meta: widget.meta,
        expiryMinutes: widget.expiryMinutes,
      );

      if (mounted) {
        setState(() {
          _token = token;
          _expiryTime = DateTime.now().add(Duration(minutes: widget.expiryMinutes));
          _error = null;
          _rebuildKey++; // Force QrImageView to rebuild
        });
      }
    } catch (e) {
      debugPrint('SecureQrCode: Error generating token: $e');
      if (mounted) {
        setState(() {
          _error = e.toString();
          _token = null;
        });
      }
    }
  }

  void _refresh() {
    _generateToken();
    widget.onRefresh?.call();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return _buildErrorView();
    }

    if (_token == null) {
      return _buildLoadingView();
    }

    // Compact mode for small sizes (no padding/shadow)
    final isCompact = widget.size <= 100;
    
    if (isCompact) {
      return SizedBox(
        width: widget.size,
        height: widget.size,
        child: QrImageView(
          key: ValueKey('qr_${widget.identifier}_$_rebuildKey'),
          data: _token!,
          version: QrVersions.auto,
          size: widget.size,
          backgroundColor: widget.backgroundColor ?? Colors.white,
          eyeStyle: QrEyeStyle(
            eyeShape: QrEyeShape.square,
            color: widget.foregroundColor ?? AppColors.primary,
          ),
          dataModuleStyle: QrDataModuleStyle(
            dataModuleShape: QrDataModuleShape.square,
            color: widget.foregroundColor ?? Colors.black87,
          ),
          errorCorrectionLevel: QrErrorCorrectLevel.M,
        ),
      );
    }
    
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // QR Code
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: widget.backgroundColor ?? Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: QrImageView(
            key: ValueKey('qr_full_${widget.identifier}_$_rebuildKey'),
            data: _token!,
            version: QrVersions.auto,
            size: widget.size,
            backgroundColor: widget.backgroundColor ?? Colors.white,
            eyeStyle: QrEyeStyle(
              eyeShape: QrEyeShape.square,
              color: widget.foregroundColor ?? AppColors.primary,
            ),
            dataModuleStyle: QrDataModuleStyle(
              dataModuleShape: QrDataModuleShape.square,
              color: widget.foregroundColor ?? Colors.black87,
            ),
            errorCorrectionLevel: QrErrorCorrectLevel.M,
          ),
        ),

        if (widget.showExpiry || widget.showRefreshButton) ...[
          const SizedBox(height: 12),
          _buildFooter(),
        ],
      ],
    );
  }

  Widget _buildFooter() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.showExpiry && _expiryTime != null) ...[
          _ExpiryCountdown(
            expiryTime: _expiryTime!,
            onExpired: _refresh,
          ),
        ],
        if (widget.showRefreshButton) ...[
          const SizedBox(width: 12),
          IconButton(
            onPressed: _refresh,
            icon: const Icon(LucideIcons.refreshCw, size: 18),
            tooltip: 'Refresh QR Code',
            style: IconButton.styleFrom(
              backgroundColor: AppColors.primary.withOpacity(0.1),
              foregroundColor: AppColors.primary,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildLoadingView() {
    final isCompact = widget.size <= 100;
    return Container(
      width: widget.size,
      height: widget.size,
      color: Colors.grey[200],
      child: Center(
        child: SizedBox(
          width: isCompact ? 20 : 40,
          height: isCompact ? 20 : 40,
          child: const CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }

  Widget _buildErrorView() {
    final isCompact = widget.size <= 100;
    
    if (isCompact) {
      return SizedBox(
        width: widget.size,
        height: widget.size,
        child: Center(
          child: Icon(
            LucideIcons.alertCircle,
            color: AppColors.error,
            size: widget.size * 0.5,
          ),
        ),
      );
    }
    
    return Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        color: AppColors.error.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(LucideIcons.alertCircle, color: AppColors.error, size: 48),
          const SizedBox(height: 12),
          Text(
            'Failed to generate QR',
            style: TextStyle(color: AppColors.error),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: _generateToken,
            icon: const Icon(LucideIcons.refreshCw, size: 16),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

/// Countdown widget showing time until QR expiry
class _ExpiryCountdown extends StatefulWidget {
  final DateTime expiryTime;
  final VoidCallback onExpired;

  const _ExpiryCountdown({
    required this.expiryTime,
    required this.onExpired,
  });

  @override
  State<_ExpiryCountdown> createState() => _ExpiryCountdownState();
}

class _ExpiryCountdownState extends State<_ExpiryCountdown> {
  late Duration _remaining;

  @override
  void initState() {
    super.initState();
    _updateRemaining();
    _startTimer();
  }

  @override
  void didUpdateWidget(_ExpiryCountdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.expiryTime != widget.expiryTime) {
      _updateRemaining();
    }
  }

  void _updateRemaining() {
    final now = DateTime.now();
    _remaining = widget.expiryTime.difference(now);
    if (_remaining.isNegative) {
      _remaining = Duration.zero;
    }
  }

  void _startTimer() {
    Future.delayed(const Duration(seconds: 1), () {
      if (!mounted) return;
      
      setState(() {
        _updateRemaining();
      });

      if (_remaining <= Duration.zero) {
        widget.onExpired();
      } else {
        _startTimer();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final minutes = _remaining.inMinutes;
    final seconds = _remaining.inSeconds % 60;
    final isLow = _remaining.inSeconds < 60;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: isLow 
            ? AppColors.warning.withOpacity(0.1)
            : AppColors.textSecondary.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            LucideIcons.clock,
            size: 14,
            color: isLow ? AppColors.warning : AppColors.textSecondary,
          ),
          const SizedBox(width: 6),
          Text(
            '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              fontFamily: 'monospace',
              color: isLow ? AppColors.warning : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Dialog to display a secure QR code
class SecureQrDialog extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String type;
  final String identifier;
  final Map<String, dynamic>? meta;
  final int expiryMinutes;

  const SecureQrDialog({
    super.key,
    required this.title,
    this.subtitle,
    required this.type,
    required this.identifier,
    this.meta,
    this.expiryMinutes = 5,
  });

  static Future<void> show(
    BuildContext context, {
    required String title,
    String? subtitle,
    required String type,
    required String identifier,
    Map<String, dynamic>? meta,
    int expiryMinutes = 5,
  }) {
    return showDialog(
      context: context,
      builder: (context) => SecureQrDialog(
        title: title,
        subtitle: subtitle,
        type: type,
        identifier: identifier,
        meta: meta,
        expiryMinutes: expiryMinutes,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(LucideIcons.qrCode, color: AppColors.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(LucideIcons.x),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // QR Code
            SecureQrCode(
              type: type,
              identifier: identifier,
              meta: meta,
              expiryMinutes: expiryMinutes,
              size: 250,
            ),

            const SizedBox(height: 16),

            // Identifier display
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _getTypeIcon(type),
                    size: 16,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    identifier,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 8),

            // Security notice
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  LucideIcons.shield,
                  size: 12,
                  color: Colors.green,
                ),
                const SizedBox(width: 4),
                Text(
                  'Encrypted • System-only readable',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  IconData _getTypeIcon(String type) {
    switch (type) {
      case 'device':
        return LucideIcons.smartphone;
      case 'inventory':
        return LucideIcons.package;
      case 'mfg':
        return LucideIcons.factory;
      default:
        return LucideIcons.qrCode;
    }
  }
}
