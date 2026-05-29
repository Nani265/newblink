import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/bloc/auth_cubit.dart';
import '../widgets/api_forwarding_tab.dart';
import '../widgets/device_settings_tab.dart';
import '../widgets/help_tab.dart';
import '../widgets/my_devices_tab.dart';
import '../widgets/profile_tab.dart';
import '../widgets/security_tab.dart';
import '../widgets/subscription_tab.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late List<String> _tabs;
  late List<Widget> _tabViews;
  bool _isAdmin = false;
  bool _isSales = false;

  @override
  void initState() {
    super.initState();
    _checkAdminStatus();
  }

  void _checkAdminStatus() {
    final authCubit = context.read<AuthCubit>();
    final user = authCubit.currentUser;
    _isAdmin = user?.role == 'admin';
    _isSales = user?.role == 'sales';

    // Build tabs based on role
    _tabs = [
      'Profile',
      if (!_isSales) 'Device Settings',
      if (!_isAdmin && !_isSales) 'My Devices',
      if (_isAdmin) 'Subscription',
      if (_isAdmin) 'API Forwarding',
      if (_isAdmin) 'Security',
      'Help',
    ];

    _tabViews = [
      const ProfileTab(),
      if (!_isSales) const DeviceSettingsTab(),
      if (!_isAdmin && !_isSales) const MyDevicesTab(),
      if (_isAdmin) const SubscriptionTab(),
      if (_isAdmin) const ApiForwardingTab(),
      if (_isAdmin) const SecurityTab(),
      const HelpTab(),
    ];

    _tabController = TabController(length: _tabs.length, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.background,
      child: Column(
        children: [
          _buildTabBar(),
          Expanded(
            child: Container(
              margin: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.cardBackground,
                borderRadius: BorderRadius.circular(16),
              ),
              child: TabBarView(
                controller: _tabController,
                children: _tabViews,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar() {
    return Container(
      color: AppColors.surface,
      child: TabBar(
        controller: _tabController,
        isScrollable: true,
        labelColor: AppColors.primary,
        unselectedLabelColor: AppColors.textSecondary,
        labelStyle: GoogleFonts.inter(
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        unselectedLabelStyle: GoogleFonts.inter(
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        indicatorColor: AppColors.primary,
        indicatorWeight: 2,
        tabAlignment: TabAlignment.start,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        tabs: _tabs.map((tab) {
          // Add icon for API Forwarding tab
          if (tab == 'API Forwarding') {
            return Tab(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.share2, size: 14),
                  const SizedBox(width: 6),
                  Text(tab),
                ],
              ),
            );
          }
          // Add lock icon for Security tab
          if (tab == 'Security') {
            return Tab(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.shield, size: 14),
                  const SizedBox(width: 6),
                  Text(tab),
                ],
              ),
            );
          }
          return Tab(text: tab);
        }).toList(),
      ),
    );
  }
}
