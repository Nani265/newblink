import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../features/auth/presentation/bloc/auth_cubit.dart';
import '../../features/auth/presentation/bloc/auth_state.dart';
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
import '../widgets/sidebar.dart';
import '../../features/aps_stats/presentation/pages/aps_stats_page.dart';
import '../../features/dashboard/presentation/pages/dashboard_page.dart';
import '../../features/drivers/presentation/pages/driver_detail_page.dart';
import '../../features/drivers/presentation/pages/drivers_page.dart';
import '../../features/drivers/presentation/pages/face_recognition_alerts_page.dart';
import '../../features/vehicles/presentation/pages/vehicle_detail_page.dart';
import '../../features/settings/presentation/pages/settings_page.dart';
import '../../features/vehicles/presentation/pages/vehicles_page.dart';
import '../../features/trip_report/presentation/pages/trip_report_page.dart';
import '../../features/driver_trip_report/presentation/pages/driver_trip_report_page.dart';
import '../../features/trip_logs/presentation/pages/trip_logs_page.dart';
import 'app_router.dart';

/// FleetOwnerShellPage - Shell with URL-based routing
class FleetOwnerShellPage extends StatefulWidget {
  final String currentLocation;
  final Widget child;

  const FleetOwnerShellPage({
    super.key,
    required this.currentLocation,
    required this.child,
  });

  @override
  State<FleetOwnerShellPage> createState() => _FleetOwnerShellPageState();
}

class _FleetOwnerShellPageState extends State<FleetOwnerShellPage> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _showAlertsPanel = false;
  int _unreadAlertCount = 0;
  late final AlertService _alertService;
  StreamSubscription<int>? _unreadCountSubscription;

  @override
  void initState() {
    super.initState();
    // Connect to WebSocket when app shell loads
    sl<WebSocketService>().connect();

    // Initialize browser notifications with sound
    sl<BrowserNotificationService>();

    // Subscribe to alert count
    _alertService = sl<AlertService>();
    _unreadAlertCount = _alertService.currentUnreadCount;
    _unreadCountSubscription = _alertService.unreadCount.listen((count) {
      setState(() {
        _unreadAlertCount = count;
      });
    });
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

  int _getSelectedIndex() {
    final location = widget.currentLocation;
    if (location.startsWith('/trip-report'))
      return 1; // Keep vehicles selected for trip report
    if (location.startsWith('/driver-trip-report'))
      return 4; // Keep drivers selected for driver trip report
    if (location.startsWith('/vehicles')) return 1;
    if (location.startsWith('/trip-logs')) return 2;
    if (location.startsWith('/aps-stats')) return 3;
    if (location.startsWith('/drivers')) return 4;
    if (location.startsWith('/face-recognition-alerts')) return 6;
    if (location.startsWith('/settings')) return 5;
    return 0; // dashboard
  }

  String _getPageTitle() {
    final location = widget.currentLocation;
    if (location.startsWith('/trip-report')) return 'Vehicle Trip Report';
    if (location.startsWith('/driver-trip-report')) return 'Driver Trip Report';
    if (location.startsWith('/vehicles/')) return 'Vehicle';
    if (location.startsWith('/drivers/')) return 'Driver';
    if (location.startsWith('/vehicles')) return 'Vehicles';
    if (location.startsWith('/trip-logs')) return 'Trip Logs';
    if (location.startsWith('/aps-stats')) return 'APS Stats';
    if (location.startsWith('/drivers')) return 'Drivers';
    if (location.startsWith('/face-recognition-alerts'))
      return 'Face Recognition Alerts';
    if (location.startsWith('/settings')) return 'Settings';
    return 'Dashboard';
  }

  void _onSidebarItemSelected(int index) {
    switch (index) {
      case 0:
        context.go(AppRoutes.dashboard);
        break;
      case 1:
        context.go(AppRoutes.vehicles);
        break;
      case 2:
        context.go(AppRoutes.tripLogs);
        break;
      case 3:
        context.go(AppRoutes.apsStats);
        break;
      case 4:
        context.go(AppRoutes.drivers);
        break;
      case 5:
        context.go(AppRoutes.settings);
        break;
      case 6:
        context.go(AppRoutes.faceRecognitionAlerts);
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = Responsive.of(context);
    final isMobile = screenSize == ScreenSize.mobile;
    final isTablet = screenSize == ScreenSize.tablet;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.background,
      drawer: isMobile
          ? Drawer(
              width: Responsive.sidebarFullWidth,
              child: Sidebar(
                selectedIndex: _getSelectedIndex(),
                onItemSelected: (index) {
                  Navigator.of(context).pop();
                  _onSidebarItemSelected(index);
                },
              ),
            )
          : null,
      body: Stack(
        children: [
          Row(
            children: [
              if (!isMobile)
                Sidebar(
                  selectedIndex: _getSelectedIndex(),
                  onItemSelected: _onSidebarItemSelected,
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
          // Recent Alerts Panel overlay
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
                // Alert badge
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

    // Driver detail page
    if (location.startsWith('/drivers/')) {
      final driverId = location.split('/').last;
      return DriverDetailPage(
        key: ValueKey('driver-detail-$driverId'),
        driverId: driverId,
      );
    }

    // Main pages
    switch (_getSelectedIndex()) {
      case 0:
        return BlocBuilder<AuthCubit, AuthState>(
          builder: (context, authState) {
            String? fleetName;
            if (authState is AuthAuthenticated) {
              fleetName = authState.user.fullName.isNotEmpty
                  ? authState.user.fullName
                  : authState.user.name;
            }
            return DashboardPage(
              onViewVehicle: (vehicleId) => context.go('/vehicles/$vehicleId'),
              onViewDriver: (driverId) => context.go('/drivers/$driverId'),
              isFleetOwner: true,
              fleetName: fleetName,
            );
          },
        );
      case 1:
        return VehiclesPage(
          onViewVehicle: (vehicleId) => context.go('/vehicles/$vehicleId'),
        );
      case 2:
        return const TripLogsPage();
      case 3:
        // Parse vehicle_id from query parameters if present
        final uri = Uri.parse(widget.currentLocation);
        final vehicleIdStr = uri.queryParameters['vehicle_id'];
        final vehicleId = vehicleIdStr != null
            ? int.tryParse(vehicleIdStr)
            : null;
        return ApsStatsPage(initialVehicleId: vehicleId);
      case 4:
        return DriversPage(
          onViewDriver: (driverId) => context.go('/drivers/$driverId'),
        );
      case 5:
        return const SettingsPage();
      case 6:
        return const FaceRecognitionAlertsPage();
      default:
        return BlocBuilder<AuthCubit, AuthState>(
          builder: (context, authState) {
            String? fleetName;
            if (authState is AuthAuthenticated) {
              fleetName = authState.user.fullName.isNotEmpty
                  ? authState.user.fullName
                  : authState.user.name;
            }
            return DashboardPage(
              onViewVehicle: (vehicleId) => context.go('/vehicles/$vehicleId'),
              onViewDriver: (driverId) => context.go('/drivers/$driverId'),
              fleetName: fleetName,
            );
          },
        );
    }
  }
}
