import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../di/injection_container.dart';
import '../services/alert_service.dart';
import '../services/websocket_service.dart';
import '../theme/app_colors.dart';

class RecentAlertsPanel extends StatefulWidget {
  final VoidCallback onClose;
  final void Function(AlertItem alert)? onViewAlert;

  const RecentAlertsPanel({
    super.key,
    required this.onClose,
    this.onViewAlert,
  });

  @override
  State<RecentAlertsPanel> createState() => _RecentAlertsPanelState();
}

class _RecentAlertsPanelState extends State<RecentAlertsPanel> with SingleTickerProviderStateMixin {
  List<AlertItem> _alerts = [];
  late final AlertService _alertService;
  late final WebSocketService _wsService;
  StreamSubscription<List<AlertItem>>? _alertSubscription;
  String _selectedFilter = 'all'; // 'all', 'critical', 'warning'
  Timer? _refreshTimer;
  late AnimationController _animationController;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _alertService = sl<AlertService>();
    _wsService = sl<WebSocketService>();
    _alerts = _alertService.currentAlerts;
    _alertSubscription = _alertService.alerts.listen((alerts) {
      setState(() {
        _alerts = alerts;
      });
    });
    
    // Refresh timer for "time ago" updates
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });

    // Slide animation
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(1.0, 0.0),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOutCubic,
    ));
    _animationController.forward();
  }

  @override
  void dispose() {
    _alertSubscription?.cancel();
    _refreshTimer?.cancel();
    _animationController.dispose();
    super.dispose();
  }

  void _removeAlert(String id) {
    _alertService.dismissAlert(id);
  }

  List<AlertItem> get _filteredAlerts {
    switch (_selectedFilter) {
      case 'critical':
        return _alerts.where((a) => a.type == AlertType.superCritical).toList();
      case 'warning':
        return _alerts.where((a) => a.type == AlertType.critical || a.type == AlertType.generic).toList();
      default:
        return _alerts;
    }
  }

  String _getTimeAgo(DateTime timestamp) {
    final now = DateTime.now();
    final diff = now.difference(timestamp);
    
    if (diff.inSeconds < 60) {
      return 'Just now';
    } else if (diff.inMinutes < 60) {
      return '${diff.inMinutes}m ago';
    } else if (diff.inHours < 24) {
      return '${diff.inHours}h ago';
    } else if (diff.inDays < 7) {
      return '${diff.inDays}d ago';
    } else {
      return '${timestamp.day}/${timestamp.month}';
    }
  }

  IconData _getAlertIcon(AlertType type, String? driverStatus) {
    // Choose icon based on driver status if available
    final status = driverStatus?.toLowerCase() ?? '';
    if (status.contains('sleep')) {
      return LucideIcons.moon;
    } else if (status.contains('yawn')) {
      return LucideIcons.coffee;
    } else if (status.contains('speed') || status.contains('rash')) {
      return LucideIcons.gauge;
    } else if (status.contains('noface') || status.contains('no face')) {
      return LucideIcons.userX;
    } else if (status.contains('distract')) {
      return LucideIcons.smartphone;
    } else if (status.contains('deviceinactive') || status.contains('inactive')) {
      return LucideIcons.wifiOff;
    }
    
    // Default icons by type
    switch (type) {
      case AlertType.superCritical:
        return LucideIcons.alertOctagon;
      case AlertType.critical:
        return LucideIcons.alertTriangle;
      case AlertType.deviceInactive12h:
        return LucideIcons.clock;
      case AlertType.deviceInactive24h:
        return LucideIcons.wifiOff;
      case AlertType.deviceInactive48h:
        return LucideIcons.alertOctagon;
      case AlertType.generic:
        return LucideIcons.info;
    }
  }

  String _getAlertTitle(AlertItem alert) {
    if (alert.isDeviceAlert) {
      switch (alert.type) {
        case AlertType.deviceInactive12h:
          return 'Device Inactive (12h)';
        case AlertType.deviceInactive24h:
          return 'Device Inactive (24h)';
        case AlertType.deviceInactive48h:
          return 'Device Inactive (48h)';
        default:
          return 'Device Inactive';
      }
    }
    return alert.driverStatus ?? _getAlertTypeLabel(alert.type);
  }

  String _getAlertTypeLabel(AlertType type) {
    switch (type) {
      case AlertType.superCritical:
        return 'Critical Alert';
      case AlertType.critical:
        return 'Warning';
      case AlertType.deviceInactive12h:
        return 'Device Inactive (12h)';
      case AlertType.deviceInactive24h:
        return 'Device Inactive (24h)';
      case AlertType.deviceInactive48h:
        return 'Device Inactive (48h)';
      case AlertType.generic:
        return 'Info';
    }
  }

  @override
  Widget build(BuildContext context) {
    final filteredAlerts = _filteredAlerts;
    final criticalCount = _alerts.where((a) => a.type == AlertType.superCritical).length;
    final warningCount = _alerts.where((a) => a.type == AlertType.critical || a.type == AlertType.generic).length;

    return SlideTransition(
      position: _slideAnimation,
      child: Container(
        width: 380,
        height: double.infinity,
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.15),
              blurRadius: 20,
              offset: const Offset(-4, 0),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: AppColors.border, width: 1),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              LucideIcons.bell,
                              size: 20,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Recent Alerts',
                                style: GoogleFonts.inter(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  _buildConnectionIndicator(),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${_alerts.length} alerts',
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          if (_alerts.isNotEmpty)
                            Tooltip(
                              message: 'Clear all',
                              child: InkWell(
                                onTap: () => _alertService.clearAll(),
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  padding: const EdgeInsets.all(8),
                                  child: Icon(
                                    LucideIcons.trash2,
                                    size: 18,
                                    color: AppColors.textSecondary.withValues(alpha: 0.7),
                                  ),
                                ),
                              ),
                            ),
                          const SizedBox(width: 4),
                          InkWell(
                            onTap: widget.onClose,
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppColors.background,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                LucideIcons.x,
                                size: 18,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // Filter tabs
                  _buildFilterTabs(criticalCount, warningCount),
                ],
              ),
            ),
            // Alerts list with smooth transition
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) {
                  return FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0.0, 0.05),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  );
                },
                child: filteredAlerts.isEmpty
                    ? _buildEmptyState()
                    : ListView.builder(
                        key: ValueKey(_selectedFilter),
                        padding: const EdgeInsets.all(16),
                        itemCount: filteredAlerts.length,
                        itemBuilder: (context, index) {
                          return TweenAnimationBuilder<double>(
                            key: ValueKey('${_selectedFilter}_${filteredAlerts[index].id}'),
                            tween: Tween(begin: 0.0, end: 1.0),
                            duration: Duration(milliseconds: 200 + (index * 50).clamp(0, 300)),
                            curve: Curves.easeOutCubic,
                            builder: (context, value, child) {
                              return Opacity(
                                opacity: value,
                                child: Transform.translate(
                                  offset: Offset(0, 20 * (1 - value)),
                                  child: child,
                                ),
                              );
                            },
                            child: _buildAlertItem(filteredAlerts[index]),
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterTabs(int criticalCount, int warningCount) {
    // Colors for each tab type
    const allColor = Color(0xFF6366F1);      // Indigo/Purple
    const criticalColor = Color(0xFFFF6B6B); // Red
    const warningColor = Color(0xFFFF9F43);  // Orange

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          _buildFilterTab('all', 'All', _alerts.length, allColor),
          const SizedBox(width: 4),
          _buildFilterTab('critical', 'Critical', criticalCount, criticalColor),
          const SizedBox(width: 4),
          _buildFilterTab('warning', 'Warning', warningCount, warningColor),
        ],
      ),
    );
  }

  Widget _buildFilterTab(String value, String label, int count, Color tabColor) {
    final isSelected = _selectedFilter == value;
    
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedFilter = value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: BoxDecoration(
            color: isSelected ? tabColor.withValues(alpha: 0.15) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? tabColor.withValues(alpha: 0.3) : Colors.transparent,
              width: 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 200),
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: isSelected ? tabColor : AppColors.textSecondary,
                ),
                child: Text(label),
              ),
              if (count > 0) ...[
                const SizedBox(width: 6),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: isSelected ? tabColor : AppColors.textSecondary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 200),
                    style: GoogleFonts.inter(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: isSelected ? Colors.white : AppColors.textSecondary,
                    ),
                    child: Text(count.toString()),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildConnectionIndicator() {
    return StreamBuilder<bool>(
      stream: _wsService.connectionStatus,
      initialData: _wsService.isConnected,
      builder: (context, snapshot) {
        final isConnected = snapshot.data ?? false;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: isConnected ? Colors.green.withValues(alpha: 0.1) : Colors.red.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: isConnected ? Colors.green : Colors.red,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                isConnected ? 'Live' : 'Offline',
                style: GoogleFonts.inter(
                  fontSize: 10,
                  color: isConnected ? Colors.green : Colors.red,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            LucideIcons.bellOff,
            size: 48,
            color: AppColors.textSecondary.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 16),
          Text(
            'No alerts yet',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Real-time alerts will appear here',
            style: GoogleFonts.inter(
              fontSize: 13,
              color: AppColors.textSecondary.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAlertItem(AlertItem alert) {
    return _AnimatedAlertItem(
      key: ValueKey(alert.id),
      alert: alert,
      onDismiss: () => _removeAlert(alert.id),
      onTap: () {
        // Navigate to APS feed event if it's a vehicle alert
        // Note: onDismiss is called separately to handle the removal
        if (!alert.isDeviceAlert && alert.vehicleId != null) {
          widget.onViewAlert?.call(alert);
        }
      },
      getAlertIcon: _getAlertIcon,
      getTimeAgo: _getTimeAgo,
      getAlertTitle: _getAlertTitle,
    );
  }
}

/// Animated alert item with fade-out and slide animation
class _AnimatedAlertItem extends StatefulWidget {
  final AlertItem alert;
  final VoidCallback onDismiss;
  final VoidCallback onTap;
  final IconData Function(AlertType, String?) getAlertIcon;
  final String Function(DateTime) getTimeAgo;
  final String Function(AlertItem) getAlertTitle;

  const _AnimatedAlertItem({
    super.key,
    required this.alert,
    required this.onDismiss,
    required this.onTap,
    required this.getAlertIcon,
    required this.getTimeAgo,
    required this.getAlertTitle,
  });

  @override
  State<_AnimatedAlertItem> createState() => _AnimatedAlertItemState();
}

class _AnimatedAlertItemState extends State<_AnimatedAlertItem>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _scaleAnimation;
  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );
    _slideAnimation = Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(0.3, 0.0),
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.95).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final alert = widget.alert;

    Color backgroundColor;
    Color borderColor;
    Color iconBgColor;

    switch (alert.type) {
      case AlertType.superCritical:
        backgroundColor = const Color(0xFFFFF5F5);
        borderColor = const Color(0xFFFF6B6B);
        iconBgColor = const Color(0xFFFFE8E8);
        break;
      case AlertType.critical:
        backgroundColor = const Color(0xFFFFF9F0);
        borderColor = const Color(0xFFFF9F43);
        iconBgColor = const Color(0xFFFFF4E8);
        break;
      case AlertType.deviceInactive12h:
        // Warning level - yellow/amber
        backgroundColor = const Color(0xFFFFFBE6);
        borderColor = const Color(0xFFFFB800);
        iconBgColor = const Color(0xFFFFF3CC);
        break;
      case AlertType.deviceInactive24h:
        // Critical level - orange
        backgroundColor = const Color(0xFFFFF5F0);
        borderColor = const Color(0xFFFF7A45);
        iconBgColor = const Color(0xFFFFE8E0);
        break;
      case AlertType.deviceInactive48h:
        // Severe level - red
        backgroundColor = const Color(0xFFFFF5F5);
        borderColor = const Color(0xFFFF4D4F);
        iconBgColor = const Color(0xFFFFE8E8);
        break;
      case AlertType.generic:
        backgroundColor = const Color(0xFFF0FFF4);
        borderColor = const Color(0xFF4CAF50);
        iconBgColor = const Color(0xFFE8FFE8);
        break;
    }

    final icon = widget.getAlertIcon(alert.type, alert.driverStatus);
    final timeAgo = widget.getTimeAgo(alert.timestamp);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return FadeTransition(
          opacity: _fadeAnimation,
          child: SlideTransition(
            position: _slideAnimation,
            child: ScaleTransition(
              scale: _scaleAnimation,
              child: child,
            ),
          ),
        );
      },
      child: _buildAlertCard(alert, backgroundColor, borderColor, iconBgColor, icon, timeAgo),
    );
  }

  Widget _buildAlertCard(AlertItem alert, Color backgroundColor, Color borderColor, Color iconBgColor, IconData icon, String timeAgo) {
    return Dismissible(
      key: Key(alert.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => widget.onDismiss(),
      background: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: Colors.red.shade400,
          borderRadius: BorderRadius.circular(12),
        ),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: const Icon(LucideIcons.trash2, color: Colors.white, size: 20),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor.withValues(alpha: 0.2)),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              // Dismiss the alert immediately for responsive feedback
              widget.onDismiss();
              // Navigate to vehicle if it's a vehicle alert
              if (!alert.isDeviceAlert && alert.vehicleId != null) {
                widget.onTap();
              }
            },
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildIconBadge(alert, iconBgColor, borderColor, icon),
                  const SizedBox(width: 12),
                  Expanded(child: _buildContent(alert, borderColor, timeAgo)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildIconBadge(AlertItem alert, Color iconBgColor, Color borderColor, IconData icon) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: iconBgColor,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 20, color: borderColor),
        ),
        if (alert.occurrenceCount > 1)
          Positioned(
            right: -6,
            top: -6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: borderColor,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${alert.occurrenceCount}x',
                style: GoogleFonts.inter(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildContent(AlertItem alert, Color borderColor, String timeAgo) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                widget.getAlertTitle(alert),
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            Text(
              timeAgo,
              style: GoogleFonts.inter(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          alert.message,
          style: GoogleFonts.inter(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        if (alert.isDeviceAlert && alert.deviceId != null) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(LucideIcons.cpu, size: 12, color: AppColors.textSecondary.withValues(alpha: 0.7)),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  'Device: ${alert.deviceId}',
                  style: GoogleFonts.inter(fontSize: 11, color: AppColors.textSecondary.withValues(alpha: 0.8)),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ] else if (alert.vehicleName != null || alert.vehicleId != null) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(LucideIcons.truck, size: 12, color: AppColors.textSecondary.withValues(alpha: 0.7)),
              const SizedBox(width: 4),
              Text(
                alert.vehicleName ?? 'Vehicle #${alert.vehicleId}',
                style: GoogleFonts.inter(fontSize: 11, color: AppColors.textSecondary.withValues(alpha: 0.8)),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: borderColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'View',
                  style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w600, color: borderColor),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
