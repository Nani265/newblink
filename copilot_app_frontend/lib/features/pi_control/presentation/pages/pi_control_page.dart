import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../data/datasources/ota_remote_datasource.dart';
import '../../data/datasources/pi_control_remote_datasource.dart';
import '../../domain/entities/pi_device.dart';
import '../bloc/ota_bloc.dart';
import '../bloc/pi_control_cubit.dart';
import '../bloc/pi_control_state.dart';
import '../widgets/command_panel.dart';
import '../widgets/device_status_card.dart';
import '../widgets/ota_dashboard_widget.dart';

class PiControlPage extends StatefulWidget {
  const PiControlPage({super.key});

  @override
  State<PiControlPage> createState() => _PiControlPageState();
}

class _PiControlPageState extends State<PiControlPage> with SingleTickerProviderStateMixin {
  final _searchController = TextEditingController();
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    context.read<PiControlCubit>().loadDevices();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.background,
      child: Column(
        children: [
          _buildHeader(),
          _buildTabBar(),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildDevicesTab(),
                _buildOTADashboardTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar() {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: TabBar(
        controller: _tabController,
        labelColor: AppColors.primary,
        unselectedLabelColor: AppColors.textSecondary,
        indicatorColor: AppColors.primary,
        indicatorWeight: 2,
        labelStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600),
        unselectedLabelStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w500),
        tabs: [
          Tab(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(LucideIcons.cpu, size: 16),
                const SizedBox(width: 8),
                const Text('Devices'),
              ],
            ),
          ),
          Tab(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(LucideIcons.upload, size: 16),
                const SizedBox(width: 8),
                const Text('Update Center'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDevicesTab() {
    return BlocBuilder<PiControlCubit, PiControlState>(
      builder: (context, state) {
        if (state is PiControlLoading) {
          return const Center(child: CircularProgressIndicator());
        }

        if (state is PiControlError) {
          return _buildError(state.message);
        }

        if (state is PiControlLoaded) {
          return _buildContent(state);
        }

        return const SizedBox.shrink();
      },
    );
  }

  Widget _buildOTADashboardTab() {
    return BlocBuilder<PiControlCubit, PiControlState>(
      builder: (context, state) {
        final devices = state is PiControlLoaded ? state.devices.toList() : <PiDevice>[];
        return BlocProvider(
          create: (_) => OTABloc(
            OTARemoteDataSource(ApiClient.instance),
            PiControlRemoteDataSourceImpl(ApiClient.instance),
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: OTADashboardWidget(devices: devices),
          ),
        );
      },
    );
  }


  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: AppColors.border),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              LucideIcons.cpu,
              color: AppColors.primary,
              size: 24,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pi Device Control',
                  style: GoogleFonts.inter(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  'Monitor and control Raspberry Pi devices',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          // MQTT Status indicator
          BlocBuilder<PiControlCubit, PiControlState>(
            builder: (context, state) {
              final mqttConnected = state is PiControlLoaded ? state.mqttConnected : false;
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: mqttConnected
                      ? AppColors.success.withValues(alpha: 0.1)
                      : AppColors.error.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: mqttConnected ? AppColors.success : AppColors.error,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      mqttConnected ? 'MQTT Connected' : 'MQTT Disconnected',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: mqttConnected ? AppColors.success : AppColors.error,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(width: 12),
          // Refresh button
          IconButton(
            onPressed: () => context.read<PiControlCubit>().refreshDevices(),
            icon: Icon(LucideIcons.refreshCw, size: 20),
            tooltip: 'Refresh',
          ),
        ],
      ),
    );
  }

  Widget _buildContent(PiControlLoaded state) {
    if (state.devices.isEmpty) {
      return _buildEmptyState();
    }

    final filteredDevices = state.filteredDevices;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Devices list
        Expanded(
          flex: 2,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header row
                Row(
                  children: [
                    Text(
                      'Devices',
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${state.devices.length}',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    const Spacer(),
                    // Search box
                    SizedBox(
                      width: 200,
                      height: 36,
                      child: TextField(
                        controller: _searchController,
                        onChanged: (value) {
                          context.read<PiControlCubit>().setSearchQuery(value);
                        },
                        decoration: InputDecoration(
                          hintText: 'Search devices...',
                          hintStyle: GoogleFonts.inter(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                          prefixIcon: Icon(
                            LucideIcons.search,
                            size: 16,
                            color: AppColors.textSecondary,
                          ),
                          suffixIcon: state.searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: Icon(LucideIcons.x, size: 14),
                                  onPressed: () {
                                    _searchController.clear();
                                    context.read<PiControlCubit>().setSearchQuery('');
                                  },
                                )
                              : null,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: AppColors.border),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: AppColors.border),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: AppColors.primary),
                          ),
                          filled: true,
                          fillColor: Colors.white,
                        ),
                        style: GoogleFonts.inter(fontSize: 13),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Filter chips
                Row(
                  children: [
                    _FilterChip(
                      label: 'All',
                      count: state.devices.length,
                      isSelected: state.filter == DeviceFilter.all,
                      onTap: () => context.read<PiControlCubit>().setFilter(DeviceFilter.all),
                    ),
                    const SizedBox(width: 8),
                    _FilterChip(
                      label: 'Online',
                      count: state.onlineCount,
                      isSelected: state.filter == DeviceFilter.online,
                      color: AppColors.success,
                      onTap: () => context.read<PiControlCubit>().setFilter(DeviceFilter.online),
                    ),
                    const SizedBox(width: 8),
                    _FilterChip(
                      label: 'Offline',
                      count: state.offlineCount,
                      isSelected: state.filter == DeviceFilter.offline,
                      color: AppColors.textSecondary,
                      onTap: () => context.read<PiControlCubit>().setFilter(DeviceFilter.offline),
                    ),
                    const SizedBox(width: 8),
                    _FilterChip(
                      label: 'Alerts',
                      count: state.alertCount,
                      isSelected: state.filter == DeviceFilter.alerts,
                      color: AppColors.error,
                      onTap: () => context.read<PiControlCubit>().setFilter(DeviceFilter.alerts),
                    ),
                    const Spacer(),
                    if (filteredDevices.length != state.devices.length)
                      Text(
                        'Showing ${filteredDevices.length} of ${state.devices.length}',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: filteredDevices.isEmpty
                      ? _buildNoResults()
                      : GridView.builder(
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            crossAxisSpacing: 16,
                            mainAxisSpacing: 16,
                            childAspectRatio: 1.3,
                          ),
                          itemCount: filteredDevices.length,
                          itemBuilder: (context, index) {
                            final device = filteredDevices[index];
                            return DeviceStatusCard(
                              device: device,
                              isSelected: state.selectedDeviceId == device.id,
                              onTap: () {
                                context.read<PiControlCubit>().selectDevice(device.id);
                              },
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
        // Command panel (right side)
        if (state.selectedDevice != null)
          SizedBox(
            width: 380,
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: const BoxDecoration(
                border: Border(
                  left: BorderSide(color: AppColors.border),
                ),
              ),
              child: CommandPanel(
              device: state.selectedDevice!,
              sendingCommand: state.sendingCommand,
              commandMessage: state.commandMessage,
              commandSuccess: state.commandSuccess,
              commandResponse: state.commandResponse,
              commandHistory: state.commandHistory,
              systemMetrics: state.systemMetrics,
              onSendCommand: (command, {Map<String, dynamic>? params}) {
                context.read<PiControlCubit>().sendCommand(command, params: params);
              },
              onClose: () {
                context.read<PiControlCubit>().clearSelection();
              },
            ),
            ),
          ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            LucideIcons.cpu,
            size: 64,
            color: AppColors.textSecondary.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 16),
          Text(
            'No Pi Devices Found',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Pi devices will appear here once they connect',
            style: GoogleFonts.inter(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildError(String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            LucideIcons.alertTriangle,
            size: 48,
            color: AppColors.error,
          ),
          const SizedBox(height: 16),
          Text(
            'Error loading devices',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            style: GoogleFonts.inter(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () => context.read<PiControlCubit>().loadDevices(),
            icon: Icon(LucideIcons.refreshCw, size: 16),
            label: Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildNoResults() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            LucideIcons.searchX,
            size: 48,
            color: AppColors.textSecondary.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 16),
          Text(
            'No devices match your filter',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () {
              _searchController.clear();
              context.read<PiControlCubit>().setSearchQuery('');
              context.read<PiControlCubit>().setFilter(DeviceFilter.all);
            },
            child: Text('Clear filters'),
          ),
        ],
      ),
    );
  }
}

/// Filter chip widget
class _FilterChip extends StatelessWidget {
  final String label;
  final int count;
  final bool isSelected;
  final Color? color;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.count,
    required this.isSelected,
    this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final chipColor = color ?? AppColors.primary;
    
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected
                ? chipColor.withValues(alpha: 0.15)
                : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? chipColor : AppColors.border,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: isSelected ? chipColor : AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: isSelected
                      ? chipColor.withValues(alpha: 0.2)
                      : AppColors.background,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$count',
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: isSelected ? chipColor : AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
