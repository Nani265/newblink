import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'core/di/injection_container.dart';
import 'core/theme/app_colors.dart';
import 'core/utils/responsive.dart';
import 'core/widgets/app_footer.dart';
import 'features/auth/presentation/bloc/auth_cubit.dart';
import 'features/auth/presentation/bloc/auth_state.dart';
import 'features/dashboard/presentation/pages/fleet_dashboard_page.dart';
import 'features/devices/presentation/bloc/device_cubit.dart';
import 'features/devices/presentation/pages/devices_page.dart';
import 'features/drivers/presentation/pages/driver_detail_page.dart';
import 'features/fleets/presentation/pages/fleets_page.dart';
import 'features/vehicles/presentation/pages/vehicles_page.dart';
import 'features/vehicles/presentation/pages/vehicle_detail_page.dart';
import 'features/settings/presentation/pages/settings_page.dart';
import 'features/manufacturing/presentation/pages/manufacturing_page.dart';
import 'features/sales/presentation/pages/sales_page.dart';
import 'features/installation/presentation/pages/installation_page.dart';
import 'features/team/presentation/pages/team_page.dart';
import 'features/pi_control/presentation/bloc/pi_control_cubit.dart';
import 'features/pi_control/presentation/pages/pi_control_page.dart';

/// AdminShell - Dashboard for admins (admin@sapience.com)
/// Features: Fleets, Vehicles, Assign Device, Settings
class AdminShell extends StatefulWidget {
  const AdminShell({super.key});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  int _selectedIndex = 0;
  int? _selectedFleetId;
  String? _selectedFleetName;
  String? _selectedVehicleId;
  bool _showVehicleDetail = false;
  String? _selectedDriverId;
  bool _showDriverDetail = false;

  static const List<AdminMenuItem> _menuItems = [
    AdminMenuItem(title: 'Fleets', svgIcon: 'assets/icons/dashboard.svg'),
    AdminMenuItem(title: 'Vehicles', svgIcon: 'assets/icons/vehicles.svg'),
    AdminMenuItem(title: 'Assign Device', icon: LucideIcons.cpu),
    AdminMenuItem(title: 'Pi Control', icon: LucideIcons.terminal),
    AdminMenuItem(title: 'Manufacturing', icon: LucideIcons.factory),
    AdminMenuItem(title: 'Sales', icon: LucideIcons.shoppingCart),
    AdminMenuItem(title: 'Installation', icon: LucideIcons.wrench),
    AdminMenuItem(title: 'Team', icon: LucideIcons.users),
    AdminMenuItem(title: 'Settings', svgIcon: 'assets/icons/settings.svg'),
  ];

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
      appBar: isMobile ? _buildAppBar() : null,
      drawer: isMobile ? _buildDrawer() : null,
      body: Row(
        children: [
          if (!isMobile) _buildSidebar(compact: isTablet),
          Expanded(
            child: Column(
              children: [
                Expanded(child: _buildContent()),
                const AppFooter(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: AppColors.surface,
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.menu, color: AppColors.textPrimary),
        onPressed: () => _scaffoldKey.currentState?.openDrawer(),
      ),
      title: Text(
        _menuItems[_selectedIndex].title,
        style: GoogleFonts.inter(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
      ),
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(1),
        child: Divider(height: 1, color: AppColors.border),
      ),
    );
  }

  Widget _buildDrawer() {
    return Drawer(
      width: Responsive.sidebarFullWidth,
      child: SafeArea(
        child: _buildSidebar(compact: false, isDrawer: true),
      ),
    );
  }

  Widget _buildSidebar({bool compact = false, bool isDrawer = false}) {
    return Container(
      width: compact ? Responsive.sidebarCompactWidth : Responsive.sidebarFullWidth,
      decoration: BoxDecoration(
        color: AppColors.sidebarBackground,
        border: isDrawer
            ? null
            : const Border(right: BorderSide(color: AppColors.border, width: 1)),
      ),
      child: Column(
        children: [
          // Logo
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 8 : 16,
              vertical: compact ? 16 : 24,
            ),
            alignment: Alignment.center,
            child: SvgPicture.asset(
              'assets/icons/logo.svg',
              height: compact ? 30 : 50,
              fit: BoxFit.contain,
            ),
          ),
          // Menu items
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 16),
              itemCount: _menuItems.length,
              itemBuilder: (context, index) => _buildMenuItem(index, compact: compact),
            ),
          ),
          // User profile
          _buildUserProfile(compact: compact),
        ],
      ),
    );
  }

  Widget _buildMenuItem(int index, {bool compact = false}) {
    final item = _menuItems[index];
    final isSelected = _selectedIndex == index;

    if (compact) {
      return Container(
        margin: const EdgeInsets.only(bottom: 4),
        child: Tooltip(
          message: item.title,
          preferBelow: false,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _onNavItemSelected(index),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: _buildMenuIcon(item, isSelected),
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
          onTap: () => _onNavItemSelected(index),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: isSelected ? AppColors.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                _buildMenuIcon(item, isSelected),
                const SizedBox(width: 12),
                Text(
                  item.title,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: isSelected ? Colors.white : AppColors.sidebarInactiveItem,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMenuIcon(AdminMenuItem item, bool isSelected) {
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
        String userName = 'User';
        String userEmail = 'user@example.com';
        String initials = 'U';

        if (state is AuthAuthenticated) {
          userName = state.user.fullName.isNotEmpty ? state.user.fullName : state.user.name;
          userEmail = state.user.email;
          initials = _getInitials(userName);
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
                        initials,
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
                        child: Icon(LucideIcons.logOut, size: 18, color: AppColors.error),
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
          child: Column(
            children: [
              Row(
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
                        initials,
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
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => context.read<AuthCubit>().logout(),
                  icon: const Icon(LucideIcons.logOut, size: 16),
                  label: Text(
                    'Sign Out',
                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.error,
                    side: const BorderSide(color: AppColors.error),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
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
        if (_selectedFleetId != null) {
          return FleetDashboardPage(
            fleetId: _selectedFleetId!,
            fleetName: _selectedFleetName ?? 'Fleet Dashboard',
            onBack: () => setState(() {
              _selectedFleetId = null;
              _selectedFleetName = null;
            }),
            onViewVehicle: _navigateToVehicleDetail,
            onViewDriver: _navigateToDriverDetail,
          );
        }
        return FleetsPage(
          onViewFleet: (fleetId, fleetName) => setState(() {
            _selectedFleetId = fleetId;
            _selectedFleetName = fleetName;
          }),
        );
      case 1:
        return VehiclesPage(onViewVehicle: _navigateToVehicleDetail);
      case 2:
        return BlocProvider(
          create: (context) => sl<DeviceCubit>(),
          child: const DevicesPage(),
        );
      case 3:
        return BlocProvider(
          create: (context) => sl<PiControlCubit>(),
          child: const PiControlPage(),
        );
      case 4:
        return const ManufacturingPage();
      case 5:
        return const SalesPage();
      case 6:
        return const InstallationPage();
      case 7:
        return const TeamPage();
      case 8:
        return const SettingsPage();
      default:
        return FleetsPage(
          onViewFleet: (fleetId, fleetName) => setState(() {
            _selectedFleetId = fleetId;
            _selectedFleetName = fleetName;
          }),
        );
    }
  }
}

class AdminMenuItem {
  final String title;
  final String? svgIcon;
  final IconData? icon;

  const AdminMenuItem({
    required this.title,
    this.svgIcon,
    this.icon,
  });
}
