import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../di/injection_container.dart';
import '../network/api_client.dart';
import '../services/alert_service.dart';
import '../services/browser_notification_service.dart';
import '../services/websocket_service.dart';
import '../theme/app_colors.dart';
import '../utils/responsive.dart';
import '../widgets/app_footer.dart';
import '../widgets/fullscreen_image_viewer.dart';
import '../widgets/recent_alerts_panel.dart';
import '../../features/auth/presentation/bloc/auth_cubit.dart';
import '../../features/auth/presentation/bloc/auth_state.dart';
import '../../features/devices/presentation/bloc/device_cubit.dart';
import '../../features/devices/presentation/pages/devices_page.dart';
import '../../features/dashboard/presentation/pages/fleet_dashboard_page.dart';
import '../../features/fleets/presentation/pages/fleets_page.dart';
import '../../features/settings/presentation/pages/settings_page.dart';
import '../../features/vehicles/presentation/pages/vehicle_detail_page.dart';
import '../../features/vehicles/presentation/pages/vehicles_page.dart';
import '../../features/manufacturing/presentation/pages/manufacturing_page.dart';
import '../../features/sales/presentation/pages/sales_page.dart';
import '../../features/installation/presentation/pages/installation_page.dart';
import '../../features/team/presentation/pages/team_page.dart';
import '../../features/pi_control/presentation/bloc/pi_control_cubit.dart';
import '../../features/pi_control/presentation/pages/pi_control_page.dart';
import '../../features/trip_report/presentation/pages/trip_report_page.dart';
import '../../features/driver_trip_report/presentation/pages/driver_trip_report_page.dart';
import '../../features/drivers/presentation/pages/drivers_page.dart';
import '../../features/drivers/presentation/pages/driver_detail_page.dart';
import '../../features/api_forwarding_monitor/presentation/pages/api_forwarding_monitor_page.dart';
import 'app_router.dart';

/// Admin sidebar items
class AdminSidebarItem {
  final String title;
  final String? svgIcon;
  final IconData? icon;
  final String route;

  /// List of roles that can see this item. Empty list means all roles can see it.
  /// If null, only admin can see it.
  final List<String>? allowedRoles;

  const AdminSidebarItem({
    required this.title,
    this.svgIcon,
    this.icon,
    required this.route,
    this.allowedRoles,
  });
}

/// AdminShellPage - Shell with URL-based routing for admin
class AdminShellPage extends StatefulWidget {
  final String currentLocation;
  final Widget child;

  const AdminShellPage({
    super.key,
    required this.currentLocation,
    required this.child,
  });

  @override
  State<AdminShellPage> createState() => _AdminShellPageState();
}

class _AdminShellPageState extends State<AdminShellPage> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _showAlertsPanel = false;
  int _unreadAlertCount = 0;
  late final AlertService _alertService;
  StreamSubscription<int>? _unreadCountSubscription;

  /// All sidebar items with role-based visibility
  /// allowedRoles: null = admin only, empty list = all roles, specific list = only those roles
  static const List<AdminSidebarItem> _allSidebarItems = [
    AdminSidebarItem(
      title: 'Fleets',
      svgIcon: 'assets/icons/dashboard.svg',
      route: '/fleets',
      allowedRoles: ['admin'],
    ),
    AdminSidebarItem(
      title: 'Vehicles',
      svgIcon: 'assets/icons/vehicles.svg',
      route: '/vehicles',
      allowedRoles: ['admin'],
    ),
    AdminSidebarItem(
      title: 'Devices',
      icon: LucideIcons.cpu,
      route: '/devices',
      allowedRoles: ['admin'],
    ),
    AdminSidebarItem(
      title: 'Pi Control',
      icon: LucideIcons.terminal,
      route: '/pi-control',
      allowedRoles: ['admin'],
    ),
    AdminSidebarItem(
      title: 'Drivers',
      svgIcon: 'assets/icons/drivers.svg',
      route: '/drivers',
      allowedRoles: ['admin'],
    ),
    AdminSidebarItem(
      title: 'Manufacturing',
      icon: LucideIcons.factory,
      route: '/manufacturing',
      allowedRoles: ['admin', 'manufacturer'],
    ),
    AdminSidebarItem(
      title: 'Sales',
      icon: LucideIcons.shoppingCart,
      route: '/sales',
      allowedRoles: ['admin', 'sales'],
    ),
    AdminSidebarItem(
      title: 'Installation',
      icon: LucideIcons.wrench,
      route: '/installation',
      allowedRoles: ['admin', 'installation'],
    ),
    AdminSidebarItem(
      title: 'API Forwarding',
      icon: LucideIcons.activity,
      route: '/api-forwarding-monitor',
      allowedRoles: ['admin'],
    ),
    AdminSidebarItem(
      title: 'Team',
      icon: LucideIcons.users,
      route: '/team',
      allowedRoles: ['admin'],
    ),
    AdminSidebarItem(
      title: 'Settings',
      svgIcon: 'assets/icons/settings.svg',
      route: '/settings',
      allowedRoles: ['admin', 'sales', 'installation'],
    ),
  ];

  @override
  void initState() {
    super.initState();
    sl<WebSocketService>().connect();

    // Initialize browser notifications with sound
    sl<BrowserNotificationService>();

    _alertService = sl<AlertService>();
    _unreadAlertCount = _alertService.currentUnreadCount;
    _unreadCountSubscription = _alertService.unreadCount.listen((count) {
      setState(() {
        _unreadAlertCount = count;
      });
    });

    // Refresh user data on init to get latest role changes
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final oldRole = await context.read<AuthCubit>().refreshCurrentUser();
      if (oldRole != null && mounted) {
        // Role changed - redirect to the new role's default route
        final newRole = context.read<AuthCubit>().currentUser?.role ?? 'admin';
        final defaultRoute = _getDefaultRouteForRole(newRole);
        if (widget.currentLocation != defaultRoute) {
          context.go(defaultRoute);
        }
      }
    });
  }

  String _getDefaultRouteForRole(String role) {
    switch (role) {
      case 'manufacturer':
        return '/manufacturing';
      case 'installation':
        return '/installation';
      case 'sales':
        return '/sales';
      default:
        return '/dashboard';
    }
  }

  @override
  void dispose() {
    _unreadCountSubscription?.cancel();
    super.dispose();
  }

  /// Fetch and show the specific APS event for an alert
  Future<void> _showAlertApsEvent(AlertItem alert) async {
    if (alert.vehicleId == null) return;

    try {
      final apiClient = sl<ApiClient>();

      // Format the alert timestamp to search for images around that time
      final alertDate = DateFormat('yyyy-MM-dd').format(alert.timestamp);

      // Fetch images for this vehicle on the alert date
      final response = await apiClient.get(
        '/vehicle-images/${alert.vehicleId}',
        queryParameters: {
          'start_date': alertDate,
          'end_date': alertDate,
          'limit': '50',
          'page': '1',
        },
      );

      if (response['success'] == true && response['data'] != null) {
        final List<dynamic> images = response['data'];

        if (images.isEmpty) {
          // No images found, navigate to vehicle page instead
          if (mounted) {
            context.go('/vehicles/${alert.vehicleId}');
          }
          return;
        }

        // Find the image closest to the alert timestamp with matching driver_status
        final List<FeedItem> feedItems = [];
        int bestMatchIndex = 0;
        Duration bestMatchDiff = const Duration(days: 365);

        for (int i = 0; i < images.length; i++) {
          final img = images[i];
          final capturedAt = img['captured_at'] as String?;
          final driverStatus = img['driver_status'] as String?;

          final item = FeedItem(
            imageUrl: img['image_url'],
            thumbnailUrl: img['thumbnail_url'],
            time: _formatTime(capturedAt),
            speed: '${_parseSpeed(img['speed'])}Km/h',
            event: driverStatus ?? 'Unknown',
            dateTime: _formatDateTime(capturedAt),
            currentSpeed: '${_parseSpeed(img['speed'])} Km/h',
            vehicleName: img['vehicle_name'] ?? alert.vehicleName,
            plateNumber: img['plate_number'] ?? alert.plateNumber,
            capturedAt: capturedAt,
            isGIF: img['is_gif'] ?? false,
            frameCount: img['frame_count'] ?? 0,
            vehicleId: img['vehicle_id'] ?? alert.vehicleId,
            latitude: (img['latitude'] as num?)?.toDouble(),
            longitude: (img['longitude'] as num?)?.toDouble(),
          );
          feedItems.add(item);

          // Find best match by timestamp and driver status
          if (capturedAt != null) {
            try {
              final imgTime = DateTime.parse(capturedAt);
              final diff = imgTime.difference(alert.timestamp).abs();

              // Prefer matching driver status, then closest time
              final statusMatches = driverStatus == alert.driverStatus;
              final currentBestStatusMatches =
                  feedItems.length > 1 &&
                  feedItems[bestMatchIndex].event == alert.driverStatus;

              if (statusMatches && !currentBestStatusMatches) {
                // This one matches status, previous best didn't
                bestMatchIndex = i;
                bestMatchDiff = diff;
              } else if (statusMatches == currentBestStatusMatches &&
                  diff < bestMatchDiff) {
                // Same status match state, but closer in time
                bestMatchIndex = i;
                bestMatchDiff = diff;
              }
            } catch (_) {}
          }
        }

        // Show fullscreen viewer starting at the best match
        if (mounted && feedItems.isNotEmpty) {
          FullscreenImageViewer.show(
            context,
            items: feedItems,
            initialIndex: bestMatchIndex,
          );
        }
      } else {
        // API call failed, navigate to vehicle page
        if (mounted) {
          context.go('/vehicles/${alert.vehicleId}');
        }
      }
    } catch (e) {
      debugPrint('Error fetching APS event for alert: $e');
      // On error, navigate to vehicle page as fallback
      if (mounted) {
        context.go('/vehicles/${alert.vehicleId}');
      }
    }
  }

  String _formatTime(String? timestamp) {
    if (timestamp == null) return '';
    try {
      final dt = DateTime.parse(timestamp);
      return DateFormat('HH:mm:ss').format(dt);
    } catch (_) {
      return '';
    }
  }

  String _formatDateTime(String? timestamp) {
    if (timestamp == null) return '';
    try {
      final dt = DateTime.parse(timestamp);
      return DateFormat('yyyy-MM-dd HH:mm:ss').format(dt);
    } catch (_) {
      return '';
    }
  }

  String _parseSpeed(dynamic speed) {
    if (speed == null) return '0';
    if (speed is num) return speed.toStringAsFixed(0);
    return speed.toString();
  }

  /// Get sidebar items filtered by user role
  List<AdminSidebarItem> _getFilteredSidebarItems(String userRole) {
    return _allSidebarItems.where((item) {
      if (item.allowedRoles == null) return userRole == 'admin';
      if (item.allowedRoles!.isEmpty) return true;
      return item.allowedRoles!.contains(userRole);
    }).toList();
  }

  int _getSelectedIndex(List<AdminSidebarItem> filteredItems) {
    final location = widget.currentLocation;
    for (int i = 0; i < filteredItems.length; i++) {
      final route = filteredItems[i].route;
      if (location.startsWith(route)) return i;
    }
    return 0; // default to first item
  }

  String _getPageTitle() {
    final location = widget.currentLocation;
    if (location.startsWith('/trip-report')) return 'Vehicle Trip Report';
    if (location.startsWith('/driver-trip-report')) return 'Driver Trip Report';
    if (location.startsWith('/vehicles/')) return 'Vehicle';
    if (location.startsWith('/fleets/')) return 'Fleet Dashboard';
    if (location.startsWith('/drivers/')) return 'Driver';
    if (location.startsWith('/vehicles')) return 'Vehicles';
    if (location.startsWith('/devices')) return 'Devices';
    if (location.startsWith('/pi-control')) return 'Pi Device Control';
    if (location.startsWith('/drivers')) return 'Drivers';
    if (location.startsWith('/manufacturing')) return 'Manufacturing';
    if (location.startsWith('/sales')) return 'Sales';
    if (location.startsWith('/installation')) return 'Installation';
    if (location.startsWith('/api-forwarding-monitor'))
      return 'API Forwarding Monitor';
    if (location.startsWith('/team')) return 'Team Members';
    if (location.startsWith('/settings')) return 'Settings';
    return 'Fleets';
  }

  void _onSidebarItemSelected(int index, List<AdminSidebarItem> filteredItems) {
    // Close drawer if open on mobile
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      Navigator.of(context).pop();
    }
    if (index >= 0 && index < filteredItems.length) {
      context.go(filteredItems[index].route);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = Responsive.of(context);
    final isMobile = screenSize == ScreenSize.mobile;
    final isTablet = screenSize == ScreenSize.tablet;

    return BlocBuilder<AuthCubit, AuthState>(
      builder: (context, authState) {
        final userRole = authState is AuthAuthenticated
            ? authState.user.role
            : 'admin';
        final filteredItems = _getFilteredSidebarItems(userRole);

        return Scaffold(
          key: _scaffoldKey,
          backgroundColor: AppColors.background,
          drawer: isMobile
              ? Drawer(
                  width: Responsive.sidebarFullWidth,
                  child: _buildAdminSidebar(filteredItems, userRole),
                )
              : null,
          body: Stack(
            children: [
              Row(
                children: [
                  if (!isMobile)
                    _buildAdminSidebar(
                      filteredItems,
                      userRole,
                      compact: isTablet,
                    ),
                  Expanded(
                    child: Column(
                      children: [
                        _buildGlobalHeader(isMobile: isMobile),
                        Expanded(child: _buildContent()),
                        const AppFooter(),
                      ],
                    ),
                  ),
                ],
              ),
              if (_showAlertsPanel)
                Positioned(
                  right: 0,
                  top: 0,
                  bottom: 0,
                  child: RecentAlertsPanel(
                    onClose: () {
                      setState(() {
                        _showAlertsPanel = false;
                      });
                    },
                    onViewAlert: (alert) {
                      setState(() {
                        _showAlertsPanel = false;
                      });
                      _showAlertApsEvent(alert);
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAdminSidebar(
    List<AdminSidebarItem> filteredItems,
    String userRole, {
    bool compact = false,
  }) {
    return Container(
      width: compact
          ? Responsive.sidebarCompactWidth
          : Responsive.sidebarFullWidth,
      decoration: const BoxDecoration(
        color: AppColors.sidebarBackground,
        border: Border(right: BorderSide(color: AppColors.border, width: 1)),
      ),
      child: Column(
        children: [
          _buildLogo(compact: compact),
          SizedBox(height: compact ? 16 : 24),
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 12),
              itemCount: filteredItems.length,
              itemBuilder: (context, index) {
                return _buildMenuItem(index, filteredItems, compact: compact);
              },
            ),
          ),
          _buildUserProfile(compact: compact),
        ],
      ),
    );
  }

  Widget _buildLogo({bool compact = false}) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 16,
        vertical: compact ? 12 : 20,
      ),
      alignment: Alignment.center,
      child: compact
          ? SizedBox(
              width: 36,
              height: 36,
              child: ClipRect(
                child: Align(
                  alignment: Alignment.centerLeft,
                  widthFactor: 0.28,
                  child: SvgPicture.asset(
                    'assets/icons/logo.svg',
                    height: 36,
                    fit: BoxFit.fitHeight,
                  ),
                ),
              ),
            )
          : SvgPicture.asset(
              'assets/icons/logo.svg',
              height: 40,
              fit: BoxFit.contain,
            ),
    );
  }

  Widget _buildMenuItem(
    int index,
    List<AdminSidebarItem> filteredItems, {
    bool compact = false,
  }) {
    final item = filteredItems[index];
    final isSelected = _getSelectedIndex(filteredItems) == index;

    if (compact) {
      return Container(
        margin: const EdgeInsets.only(bottom: 4),
        child: Tooltip(
          message: item.title,
          preferBelow: false,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _onSidebarItemSelected(index, filteredItems),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: _buildItemIcon(item, isSelected),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _onSidebarItemSelected(index, filteredItems),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: isSelected ? AppColors.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                _buildItemIcon(item, isSelected),
                const SizedBox(width: 12),
                Text(
                  item.title,
                  style: GoogleFonts.instrumentSans(
                    fontSize: 14,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: isSelected
                        ? Colors.white
                        : AppColors.sidebarInactiveItem,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildItemIcon(AdminSidebarItem item, bool isSelected) {
    if (item.svgIcon != null) {
      return SvgPicture.asset(
        item.svgIcon!,
        width: 20,
        height: 20,
        colorFilter: ColorFilter.mode(
          isSelected ? Colors.white : AppColors.sidebarInactiveItem,
          BlendMode.srcIn,
        ),
      );
    } else if (item.icon != null) {
      return Icon(
        item.icon,
        size: 20,
        color: isSelected ? Colors.white : AppColors.sidebarInactiveItem,
      );
    }
    return const SizedBox.shrink();
  }

  Widget _buildUserProfile({bool compact = false}) {
    return BlocBuilder<AuthCubit, AuthState>(
      builder: (context, state) {
        String userName = 'Admin';
        String userEmail = 'admin@sapience.com';

        if (state is AuthAuthenticated) {
          userName = state.user.name;
          userEmail = state.user.email;
        }

        if (compact) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 16),
            child: Column(
              children: [
                Tooltip(
                  message: '$userName\n$userEmail',
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        _getInitials(userName),
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Tooltip(
                  message: 'Sign Out',
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => context.read<AuthCubit>().logout(),
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Icon(
                          LucideIcons.logOut,
                          size: 18,
                          color: AppColors.error,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        return Container(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Center(
                  child: Text(
                    _getInitials(userName),
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      userName,
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      userEmail,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(LucideIcons.logOut, size: 18),
                color: AppColors.textSecondary,
                onPressed: () {
                  context.read<AuthCubit>().logout();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  String _getInitials(String name) {
    final parts = name.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    } else if (parts.isNotEmpty && parts[0].isNotEmpty) {
      return parts[0][0].toUpperCase();
    }
    return 'U';
  }

  Widget _buildGlobalHeader({bool isMobile = false}) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 16 : 32,
        vertical: 20,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border, width: 1)),
      ),
      child: Row(
        children: [
          if (isMobile) ...[
            IconButton(
              icon: const Icon(Icons.menu, color: AppColors.textPrimary),
              onPressed: () => _scaffoldKey.currentState?.openDrawer(),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Text(
              _getPageTitle(),
              style: TextStyle(
                fontSize: isMobile ? 20 : 28,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          InkWell(
            onTap: () {
              setState(() {
                _showAlertsPanel = !_showAlertsPanel;
              });
            },
            child: Stack(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Icon(
                    Icons.notifications_outlined,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                if (_unreadAlertCount > 0)
                  Positioned(
                    right: 0,
                    top: 0,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 18,
                        minHeight: 18,
                      ),
                      child: Text(
                        _unreadAlertCount > 99
                            ? '99+'
                            : _unreadAlertCount.toString(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    final location = widget.currentLocation;

    // Trip report page
    if (location.startsWith('/trip-report/')) {
      final uri = Uri.parse(location);
      final parts = location.split('/');
      final vehicleIdStr = parts.length > 2 ? parts[2].split('?').first : '';
      final vehicleId = int.tryParse(vehicleIdStr) ?? 0;
      final date = uri.queryParameters['date'];
      return TripReportPage(vehicleId: vehicleId, initialDate: date);
    }

    // Driver trip report page
    if (location.startsWith('/driver-trip-report/')) {
      final uri = Uri.parse(location);
      final parts = location.split('/');
      final driverIdStr = parts.length > 2 ? parts[2].split('?').first : '';
      final driverId = int.tryParse(driverIdStr) ?? 0;
      final date = uri.queryParameters['date'];
      return DriverTripReportPage(driverId: driverId, initialDate: date);
    }

    // Vehicle detail page
    if (location.startsWith('/vehicles/')) {
      final vehicleId = location.split('/').last;
      return VehicleDetailPage(
        key: ValueKey('vehicle-detail-$vehicleId'),
        vehicleId: vehicleId,
      );
    }

    // Fleet dashboard page
    if (location.startsWith('/fleets/')) {
      final fleetId = location.split('/').last;
      return FleetDashboardPage(
        fleetId: int.tryParse(fleetId) ?? 0,
        fleetName: 'Fleet Dashboard',
        onBack: () => context.go(AppRoutes.fleets),
        onViewVehicle: (vehicleId) => context.go('/vehicles/$vehicleId'),
        onViewDriver: (driverId) => context.go('/drivers/$driverId'),
      );
    }

    // Route-based content rendering
    if (location.startsWith('/fleets')) {
      return FleetsPage(
        onViewFleet: (fleetId, fleetName) => context.go('/fleets/$fleetId'),
      );
    }
    if (location.startsWith('/vehicles')) {
      return VehiclesPage(
        onViewVehicle: (vehicleId) => context.go('/vehicles/$vehicleId'),
      );
    }
    if (location.startsWith('/devices')) {
      return BlocProvider(
        create: (context) => sl<DeviceCubit>(),
        child: const DevicesPage(),
      );
    }
    if (location.startsWith('/pi-control')) {
      return BlocProvider(
        create: (context) => sl<PiControlCubit>(),
        child: const PiControlPage(),
      );
    }
    // Driver detail page
    if (location.startsWith('/drivers/')) {
      final driverId = location.split('/').last;
      return DriverDetailPage(
        key: ValueKey('driver-detail-$driverId'),
        driverId: driverId,
      );
    }
    if (location.startsWith('/drivers')) {
      return DriversPage(
        onViewDriver: (driverId) => context.go('/drivers/$driverId'),
      );
    }
    if (location.startsWith('/manufacturing')) {
      return const ManufacturingPage();
    }
    if (location.startsWith('/sales')) {
      return const SalesPage();
    }
    if (location.startsWith('/installation')) {
      return const InstallationPage();
    }
    if (location.startsWith('/api-forwarding-monitor')) {
      return const ApiForwardingMonitorPage();
    }
    if (location.startsWith('/team')) {
      return const TeamPage();
    }
    if (location.startsWith('/settings')) {
      return const SettingsPage();
    }

    // Default: show first available page based on user role
    return FleetsPage(
      onViewFleet: (fleetId, fleetName) => context.go('/fleets/$fleetId'),
    );
  }
}
