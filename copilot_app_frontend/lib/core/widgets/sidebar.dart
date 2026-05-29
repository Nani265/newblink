import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../features/auth/presentation/bloc/auth_cubit.dart';
import '../../features/auth/presentation/bloc/auth_state.dart';
import '../theme/app_colors.dart';
import '../utils/responsive.dart';

class SidebarItem {
  final String title;
  final String? svgIcon;
  final IconData? icon;
  final String route;

  const SidebarItem({
    required this.title,
    this.svgIcon,
    this.icon,
    required this.route,
  });
}

class Sidebar extends StatelessWidget {
  final int selectedIndex;
  final Function(int) onItemSelected;

  /// When true, renders a compact icon-only sidebar (64px wide).
  final bool compact;

  const Sidebar({
    super.key,
    required this.selectedIndex,
    required this.onItemSelected,
    this.compact = false,
  });

  static const List<SidebarItem> items = [
    SidebarItem(title: 'Dashboard', svgIcon: 'assets/icons/dashboard.svg', route: '/dashboard'),
    SidebarItem(title: 'Vehicles', svgIcon: 'assets/icons/vehicles.svg', route: '/vehicles'),
    SidebarItem(title: 'Trip Logs', svgIcon: 'assets/icons/trip-logs.svg', route: '/trip-logs'),
    SidebarItem(title: 'APS Stats', svgIcon: 'assets/icons/aps-stats.svg', route: '/aps-stats'),
    SidebarItem(title: 'Drivers', svgIcon: 'assets/icons/drivers.svg', route: '/drivers'),
    SidebarItem(title: 'Settings', svgIcon: 'assets/icons/settings.svg', route: '/settings'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: compact ? Responsive.sidebarCompactWidth : Responsive.sidebarFullWidth,
      decoration: const BoxDecoration(
        color: AppColors.sidebarBackground,
        border: Border(
          right: BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      child: Column(
        children: [
          _buildLogo(),
          SizedBox(height: compact ? 16 : 24),
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 12),
              itemCount: items.length,
              itemBuilder: (context, index) => _buildMenuItem(index),
            ),
          ),
          _buildUserProfile(context),
        ],
      ),
    );
  }

  Widget _buildLogo() {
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

  Widget _buildMenuItem(int index) {
    final item = items[index];
    final isSelected = selectedIndex == index;

    if (compact) {
      return Container(
        margin: const EdgeInsets.only(bottom: 4),
        child: Tooltip(
          message: item.title,
          preferBelow: false,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => onItemSelected(index),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: _buildIcon(item, isSelected),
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
          onTap: () => onItemSelected(index),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: isSelected ? AppColors.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                _buildIcon(item, isSelected),
                const SizedBox(width: 12),
                Text(
                  item.title,
                  style: GoogleFonts.instrumentSans(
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

  Widget _buildIcon(SidebarItem item, bool isSelected) {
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

  Widget _buildUserProfile(BuildContext context) {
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
                      color: AppColors.surface,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.border, width: 1),
                    ),
                    child: Center(
                      child: Text(
                        initials,
                        style: GoogleFonts.instrumentSans(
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
                      onTap: () => _showLogoutDialog(context),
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
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          margin: const EdgeInsets.fromLTRB(12, 8, 12, 16),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.border, width: 1),
                ),
                child: Center(
                  child: Text(
                    initials,
                    style: GoogleFonts.instrumentSans(
                      fontSize: 16,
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
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      userName,
                      style: GoogleFonts.instrumentSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      userEmail,
                      style: GoogleFonts.instrumentSans(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => _showLogoutDialog(context),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Icon(
                      LucideIcons.logOut,
                      size: 20,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          'Logout',
          style: GoogleFonts.instrumentSans(fontWeight: FontWeight.w600),
        ),
        content: Text(
          'Are you sure you want to logout?',
          style: GoogleFonts.instrumentSans(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(
              'Cancel',
              style: GoogleFonts.instrumentSans(color: AppColors.textSecondary),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              context.read<AuthCubit>().logout();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            child: Text('Logout', style: GoogleFonts.instrumentSans()),
          ),
        ],
      ),
    );
  }

  String _getInitials(String name) {
    if (name.isEmpty) return 'U';
    final parts = name.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name[0].toUpperCase();
  }
}
