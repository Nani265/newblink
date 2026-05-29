import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/di/injection_container.dart';
import 'features/auth/presentation/bloc/auth_cubit.dart';
import 'features/auth/presentation/bloc/auth_state.dart';
import 'core/services/alert_service.dart';
import 'core/services/websocket_service.dart';
import 'core/theme/app_colors.dart';
import 'core/utils/responsive.dart';
import 'core/widgets/app_footer.dart';
import 'core/widgets/recent_alerts_panel.dart';
import 'core/widgets/sidebar.dart';
import 'features/aps_stats/presentation/pages/aps_stats_page.dart';
import 'features/dashboard/presentation/pages/dashboard_page.dart';
import 'features/drivers/presentation/pages/driver_detail_page.dart';
import 'features/drivers/presentation/pages/drivers_page.dart';
import 'features/vehicles/presentation/pages/vehicle_detail_page.dart';
import 'features/settings/presentation/pages/settings_page.dart';
import 'features/vehicles/presentation/pages/vehicles_page.dart';

/// FleetOwnerShell - Full dashboard for fleet owners (fleet@sapience.com)
/// Features: Dashboard, Vehicles, APS Stats, Drivers, Settings
class FleetOwnerShell extends StatefulWidget {
  const FleetOwnerShell({super.key});

  @override
  State<FleetOwnerShell> createState() => _FleetOwnerShellState();
}

class _FleetOwnerShellState extends State<FleetOwnerShell> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  int _selectedIndex = 0;
  String? _selectedVehicleId;
  bool _showVehicleDetail = false;
  String? _selectedDriverId;
  bool _showDriverDetail = false;
  bool _showAlertsPanel = false;
  int _unreadAlertCount = 0;
  late final AlertService _alertService;
  StreamSubscription<int>? _unreadCountSubscription;

  @override
  void initState() {
    super.initState();
    sl<WebSocketService>().connect();

    _alertService = sl<AlertService>();
    _unreadAlertCount = _alertService.currentUnreadCount;
    _unreadCountSubscription = _alertService.unreadCount.listen((count) {
      setState(() => _unreadAlertCount = count);
    });
  }

  @override
  void dispose() {
    _unreadCountSubscription?.cancel();
    super.dispose();
  }

  void _onNavItemSelected(int index) {
    setState(() {
      _selectedIndex = index;
      _showVehicleDetail = false;
      _selectedVehicleId = null;
      _showDriverDetail = false;
      _selectedDriverId = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = Responsive.of(context);
    final isMobile = screenSize == ScreenSize.mobile;
    final isTablet = screenSize == ScreenSize.tablet;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.background,
      drawer: isMobile ? _buildDrawer() : null,
      body: Stack(
        children: [
          Row(
            children: [
              if (!isMobile)
                Sidebar(
                  selectedIndex: _selectedIndex,
                  onItemSelected: _onNavItemSelected,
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
                onClose: () => setState(() => _showAlertsPanel = false),
                onViewAlert: (alert) {
                  setState(() => _showAlertsPanel = false);
                  if (alert.vehicleId != null) {
                    _navigateToVehicleDetail(alert.vehicleId!.toString());
                  }
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDrawer() {
    return Drawer(
      width: Responsive.sidebarFullWidth,
      child: SafeArea(
        child: Sidebar(
          selectedIndex: _selectedIndex,
          onItemSelected: (index) {
            _scaffoldKey.currentState?.closeDrawer();
            _onNavItemSelected(index);
          },
        ),
      ),
    );
  }

  Widget _buildGlobalHeader({required bool isMobile}) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 16 : 32,
        vertical: isMobile ? 12 : 20,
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
            ),
          ),
          InkWell(
            onTap: () => setState(() => _showAlertsPanel = !_showAlertsPanel),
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
                      constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                      child: Text(
                        _unreadAlertCount > 99 ? '99+' : _unreadAlertCount.toString(),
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

  String _getPageTitle() {
    if (_showVehicleDetail) return 'Vehicle';
    if (_showDriverDetail) return 'Driver';

    switch (_selectedIndex) {
      case 0: return 'Dashboard';
      case 1: return 'Vehicles';
      case 2: return 'APS Stats';
      case 3: return 'Drivers';
      case 4: return 'Settings';
      default: return 'Dashboard';
    }
  }

  void _navigateToVehicleDetail(String vehicleId) {
    setState(() {
      _selectedVehicleId = vehicleId;
      _showVehicleDetail = true;
    });
  }

  void _navigateToDriverDetail(String driverId) {
    setState(() {
      _selectedDriverId = driverId;
      _showDriverDetail = true;
    });
  }

  Widget _buildContent() {
    if (_showVehicleDetail && _selectedVehicleId != null) {
      return VehicleDetailPage(vehicleId: _selectedVehicleId);
    }

    if (_showDriverDetail && _selectedDriverId != null) {
      return DriverDetailPage(driverId: _selectedDriverId);
    }

    switch (_selectedIndex) {
      case 0:
        return BlocBuilder<AuthCubit, AuthState>(
          builder: (context, authState) {
            String? fleetName;
            String? fleetImage;
            if (authState is AuthAuthenticated) {
              fleetName = authState.user.fullName.isNotEmpty
                  ? authState.user.fullName
                  : authState.user.name;
              fleetImage = authState.user.fleetImage;
            }
            return DashboardPage(
              onViewVehicle: _navigateToVehicleDetail,
              onViewDriver: _navigateToDriverDetail,
              isFleetOwner: true,
              fleetName: fleetName,
              fleetImage: fleetImage,
            );
          },
        );
      case 1:
        return VehiclesPage(onViewVehicle: _navigateToVehicleDetail);
      case 2:
        return const ApsStatsPage();
      case 3:
        return DriversPage(onViewDriver: _navigateToDriverDetail);
      case 4:
        return const SettingsPage();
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
              onViewVehicle: _navigateToVehicleDetail,
              onViewDriver: _navigateToDriverDetail,
              fleetName: fleetName,
            );
          },
        );
    }
  }
}
