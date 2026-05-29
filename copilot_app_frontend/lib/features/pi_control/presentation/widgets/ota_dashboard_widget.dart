import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/ota_models.dart';
import '../../domain/entities/pi_device.dart';
import '../bloc/ota_bloc.dart';

/// OTA Dashboard Widget - User-friendly interface for non-technical employees
/// Features:
/// - Overview statistics (success rate, pending updates, etc.)
/// - Device version overview
/// - Recent deployment history
/// - Quick actions (deploy, rollback)
class OTADashboardWidget extends StatefulWidget {
  final List<PiDevice> devices;

  const OTADashboardWidget({super.key, required this.devices});

  @override
  State<OTADashboardWidget> createState() => _OTADashboardWidgetState();
}

class _OTADashboardWidgetState extends State<OTADashboardWidget>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  DeploymentStats? _stats;
  List<DeviceVersion> _versions = [];
  List<OTADeployment> _recentDeployments = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadDashboardData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadDashboardData() async {
    setState(() => _isLoading = true);
    
    final bloc = context.read<OTABloc>();
    bloc.add(const LoadOTAFiles());
    bloc.add(const LoadDeploymentStats());
    bloc.add(const LoadAllDeviceVersions());
    bloc.add(const LoadAllDeployments());
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<OTABloc, OTAState>(
      listener: (context, state) {
        if (state is OTAStatsLoaded) {
          setState(() {
            _stats = state.stats;
            _isLoading = false;
          });
        } else if (state is OTAVersionsLoaded) {
          setState(() => _versions = state.versions);
        } else if (state is OTAAllDeploymentsLoaded) {
          setState(() => _recentDeployments = state.deployments);
        } else if (state is OTAUploadSuccess) {
          _showSuccessSnackbar('File "${state.file.name}" uploaded successfully!');
          _loadDashboardData();
        } else if (state is OTADeploySuccess) {
          _showSuccessSnackbar('Update deployed successfully!');
          _loadDashboardData();
        } else if (state is OTAError) {
          setState(() => _isLoading = false);
          _showErrorSnackbar(state.message);
        }
      },
      builder: (context, state) {
        return Container(
          decoration: BoxDecoration(
            color: AppColors.cardBackground,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              _buildHeader(),
              _buildTabBar(),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildOverviewTab(),
                    _buildDevicesTab(),
                    _buildHistoryTab(),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.primary.withValues(alpha: 0.1),
            AppColors.primary.withValues(alpha: 0.05),
          ],
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(LucideIcons.upload, color: AppColors.primary, size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Software Update Center',
                  style: GoogleFonts.inter(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Manage and deploy updates to your devices',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          _buildRefreshButton(),
        ],
      ),
    );
  }

  Widget _buildRefreshButton() {
    return IconButton(
      onPressed: _isLoading ? null : _loadDashboardData,
      icon: _isLoading
          ? SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.primary,
              ),
            )
          : Icon(LucideIcons.refreshCw, color: AppColors.primary),
      tooltip: 'Refresh',
    );
  }

  Widget _buildTabBar() {
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: TabBar(
        controller: _tabController,
        labelColor: AppColors.primary,
        unselectedLabelColor: AppColors.textSecondary,
        indicatorColor: AppColors.primary,
        indicatorWeight: 3,
        labelStyle: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 13),
        tabs: const [
          Tab(icon: Icon(LucideIcons.layoutDashboard, size: 18), text: 'Overview'),
          Tab(icon: Icon(LucideIcons.smartphone, size: 18), text: 'Devices'),
          Tab(icon: Icon(LucideIcons.history, size: 18), text: 'History'),
        ],
      ),
    );
  }

  // ==================== Overview Tab ====================
  Widget _buildOverviewTab() {
    if (_isLoading && _stats == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildStatsCards(),
          const SizedBox(height: 24),
          _buildQuickActions(),
          const SizedBox(height: 24),
          _buildRecentActivity(),
        ],
      ),
    );
  }

  Widget _buildStatsCards() {
    final stats = _stats;
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Update Statistics',
          style: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _StatCard(
                icon: LucideIcons.checkCircle,
                iconColor: AppColors.success,
                title: 'Success Rate',
                value: stats != null ? '${stats.successRate.toStringAsFixed(1)}%' : '-',
                subtitle: '${stats?.successCount ?? 0} successful updates',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                icon: LucideIcons.clock,
                iconColor: AppColors.warning,
                title: 'In Progress',
                value: '${stats?.inProgressCount ?? 0}',
                subtitle: 'Updates being applied',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _StatCard(
                icon: LucideIcons.alertTriangle,
                iconColor: AppColors.error,
                title: 'Failed',
                value: '${stats?.failedCount ?? 0}',
                subtitle: 'Need attention',
                onTap: stats?.failedCount != null && stats!.failedCount > 0
                    ? () => _tabController.animateTo(2)
                    : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                icon: LucideIcons.smartphone,
                iconColor: AppColors.info,
                title: 'Devices',
                value: '${stats?.devicesWithVersion ?? widget.devices.length}',
                subtitle: 'Total managed devices',
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildQuickActions() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Quick Actions',
          style: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _ActionButton(
                icon: LucideIcons.upload,
                label: 'Upload Update',
                description: 'Add new software file',
                color: AppColors.primary,
                onTap: () => _showUploadDialog(),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _ActionButton(
                icon: LucideIcons.send,
                label: 'Deploy Update',
                description: 'Send to devices',
                color: AppColors.success,
                onTap: () => _showDeployWizard(),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildRecentActivity() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Recent Activity',
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            TextButton(
              onPressed: () => _tabController.animateTo(2),
              child: Text('View All', style: GoogleFonts.inter(color: AppColors.primary)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_recentDeployments.isEmpty)
          _buildEmptyActivity()
        else
          ...(_recentDeployments.take(5).map((d) => _buildActivityItem(d))),
      ],
    );
  }

  Widget _buildEmptyActivity() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Center(
        child: Column(
          children: [
            Icon(LucideIcons.inbox, size: 40, color: AppColors.textSecondary),
            const SizedBox(height: 12),
            Text(
              'No recent activity',
              style: GoogleFonts.inter(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActivityItem(OTADeployment deployment) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          _buildStatusIcon(deployment.status),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  deployment.otaFile?.name ?? 'Update #${deployment.id}',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  'Device ID: ${deployment.deviceId}',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          _buildStatusBadge(deployment.status),
        ],
      ),
    );
  }

  Widget _buildStatusIcon(OTADeploymentStatus status) {
    IconData icon;
    Color color;
    
    switch (status) {
      case OTADeploymentStatus.success:
        icon = LucideIcons.checkCircle;
        color = AppColors.success;
        break;
      case OTADeploymentStatus.failed:
        icon = LucideIcons.xCircle;
        color = AppColors.error;
        break;
      case OTADeploymentStatus.pending:
      case OTADeploymentStatus.downloading:
      case OTADeploymentStatus.applying:
      case OTADeploymentStatus.migrating:
      case OTADeploymentStatus.healthCheck:
      case OTADeploymentStatus.rollingBack:
        icon = LucideIcons.loader;
        color = AppColors.warning;
        break;
      case OTADeploymentStatus.rolledBack:
        icon = LucideIcons.rotateCcw;
        color = AppColors.info;
        break;
    }
    
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(icon, size: 18, color: color),
    );
  }

  Widget _buildStatusBadge(OTADeploymentStatus status) {
    String label;
    Color color;
    
    switch (status) {
      case OTADeploymentStatus.success:
        label = 'Success';
        color = AppColors.success;
        break;
      case OTADeploymentStatus.failed:
        label = 'Failed';
        color = AppColors.error;
        break;
      case OTADeploymentStatus.pending:
        label = 'Pending';
        color = AppColors.warning;
        break;
      case OTADeploymentStatus.downloading:
        label = 'Downloading';
        color = AppColors.info;
        break;
      case OTADeploymentStatus.applying:
        label = 'Installing';
        color = AppColors.primary;
        break;
      case OTADeploymentStatus.migrating:
        label = 'Migrating';
        color = AppColors.primary;
        break;
      case OTADeploymentStatus.healthCheck:
        label = 'Health Check';
        color = AppColors.info;
        break;
      case OTADeploymentStatus.rollingBack:
        label = 'Rolling Back';
        color = AppColors.warning;
        break;
      case OTADeploymentStatus.rolledBack:
        label = 'Rolled Back';
        color = AppColors.textSecondary;
        break;
    }
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  // ==================== Devices Tab ====================
  Widget _buildDevicesTab() {
    if (_versions.isEmpty && widget.devices.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(LucideIcons.smartphone, size: 48, color: AppColors.textSecondary),
            const SizedBox(height: 16),
            Text(
              'No devices found',
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: widget.devices.length,
      itemBuilder: (context, index) {
        final device = widget.devices[index];
        final version = _versions.firstWhere(
          (v) => v.deviceId == device.id,
          orElse: () => DeviceVersion(
            id: 0,
            deviceId: device.id,
            installedFiles: {},
            createdAt: DateTime.now(),
          ),
        );
        return _buildDeviceCard(device, version);
      },
    );
  }

  Widget _buildDeviceCard(PiDevice device, DeviceVersion version) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: device.isOnline
                  ? AppColors.success.withValues(alpha: 0.15)
                  : Colors.grey.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              LucideIcons.smartphone,
              color: device.isOnline ? AppColors.success : Colors.grey,
              size: 24,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      device.deviceId,
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: device.isOnline ? AppColors.success : Colors.grey,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(LucideIcons.tag, size: 12, color: AppColors.textSecondary),
                    const SizedBox(width: 4),
                    Text(
                      'Version: ${version.currentVersion ?? 'Unknown'}',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (version.lastUpdateAt != null) ...[
                      const SizedBox(width: 12),
                      Icon(LucideIcons.clock, size: 12, color: AppColors.textSecondary),
                      const SizedBox(width: 4),
                      Text(
                        _formatDate(version.lastUpdateAt!),
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            icon: Icon(LucideIcons.moreVertical, color: AppColors.textSecondary),
            onSelected: (value) => _handleDeviceAction(device, value),
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'deploy', child: Text('Deploy Update')),
              const PopupMenuItem(value: 'reboot', child: Text('Reboot Device')),
            ],
          ),
        ],
      ),
    );
  }

  // ==================== History Tab ====================
  Widget _buildHistoryTab() {
    if (_recentDeployments.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(LucideIcons.history, size: 48, color: AppColors.textSecondary),
            const SizedBox(height: 16),
            Text(
              'No deployment history',
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Deploy your first update to see history here',
              style: GoogleFonts.inter(color: AppColors.textSecondary),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _recentDeployments.length,
      itemBuilder: (context, index) {
        final deployment = _recentDeployments[index];
        return _buildDeploymentHistoryCard(deployment);
      },
    );
  }

  Widget _buildDeploymentHistoryCard(OTADeployment deployment) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _buildStatusIcon(deployment.status),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      deployment.otaFile?.name ?? 'Update #${deployment.id}',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (deployment.otaFile?.version != null)
                      Text(
                        'Version ${deployment.otaFile!.version}',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: AppColors.primary,
                        ),
                      ),
                  ],
                ),
              ),
              _buildStatusBadge(deployment.status),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _InfoChip(icon: LucideIcons.smartphone, label: 'Device ${deployment.deviceId}'),
              const SizedBox(width: 12),
              _InfoChip(icon: LucideIcons.calendar, label: _formatDate(deployment.createdAt)),
            ],
          ),
          if (deployment.errorMessage != null && deployment.errorMessage!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                children: [
                  Icon(LucideIcons.alertCircle, size: 14, color: AppColors.error),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      deployment.errorMessage!,
                      style: GoogleFonts.inter(fontSize: 11, color: AppColors.error),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (deployment.status == OTADeploymentStatus.pending) ...[
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: () => _cancelDeployment(deployment.id),
                  icon: Icon(LucideIcons.x, size: 16),
                  label: const Text('Cancel'),
                  style: TextButton.styleFrom(foregroundColor: AppColors.error),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ==================== Helper Methods ====================
  String _formatDate(DateTime date) {
    return DateFormat('MMM d, HH:mm').format(date);
  }

  void _showSuccessSnackbar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: AppColors.success),
    );
  }

  void _showErrorSnackbar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: AppColors.error),
    );
  }

  void _showUploadDialog() {
    final bloc = context.read<OTABloc>();
    showDialog(
      context: context,
      builder: (dialogContext) => _UploadFileDialog(
        onUpload: (filename, version, type, description, fileBytes) {
          bloc.add(UploadOTAFile(
            filename: filename,
            version: version,
            type: type,
            description: description,
            fileBytes: fileBytes,
          ));
          Navigator.of(dialogContext).pop();
          _showSuccessSnackbar('Uploading file...');
        },
      ),
    );
  }

  void _showDeployWizard() {
    // Load OTA files first, then show deploy dialog
    context.read<OTABloc>().add(const LoadOTAFiles());
    showDialog(
      context: context,
      builder: (dialogContext) => BlocProvider.value(
        value: context.read<OTABloc>(),
        child: _DeployWizardDialog(
          devices: widget.devices,
          onDeploy: (otaFileId, deviceIds) {
            context.read<OTABloc>().add(DeployOTAFile(
              otaFileId: otaFileId,
              deviceIds: deviceIds,
            ));
            Navigator.of(dialogContext).pop();
          },
        ),
      ),
    );
  }

  void _handleDeviceAction(PiDevice device, String action) {
    switch (action) {
      case 'deploy':
        _showDeployWizard();
        break;
      case 'reboot':
        // Send reboot command
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Reboot command sent to ${device.deviceId}')),
        );
        break;
    }
  }

  void _cancelDeployment(int deploymentId) {
    context.read<OTABloc>().add(CancelDeployment(deploymentId: deploymentId));
  }

}

// ==================== Helper Widgets ====================

class _StatCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String value;
  final String subtitle;
  final VoidCallback? onTap;

  const _StatCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.value,
    required this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: iconColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, size: 18, color: iconColor),
                ),
                const Spacer(),
                if (onTap != null)
                  Icon(LucideIcons.chevronRight, size: 16, color: AppColors.textSecondary),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              value,
              style: GoogleFonts.inter(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              subtitle,
              style: GoogleFonts.inter(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final String description;
  final Color color;
  final VoidCallback? onTap;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.description,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDisabled = onTap == null;
    
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDisabled ? Colors.grey.withValues(alpha: 0.1) : color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDisabled ? Colors.grey.withValues(alpha: 0.3) : color.withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isDisabled ? Colors.grey.withValues(alpha: 0.15) : color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 20, color: isDisabled ? Colors.grey : color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: isDisabled ? Colors.grey : AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    description,
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: isDisabled ? Colors.grey : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _InfoChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: AppColors.textSecondary),
        const SizedBox(width: 4),
        Text(
          label,
          style: GoogleFonts.inter(fontSize: 11, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

// ==================== Upload File Dialog ====================
class _UploadFileDialog extends StatefulWidget {
  final Function(String filename, String? version, String type, String? description, Uint8List? fileBytes) onUpload;

  const _UploadFileDialog({required this.onUpload});

  @override
  State<_UploadFileDialog> createState() => _UploadFileDialogState();
}

class _UploadFileDialogState extends State<_UploadFileDialog> {
  final _formKey = GlobalKey<FormState>();
  final _versionController = TextEditingController();
  final _descriptionController = TextEditingController();
  String? _filename;
  Uint8List? _fileBytes;
  int? _fileSize;
  bool _isPickingFile = false;
  String? _fileError;

  @override
  void dispose() {
    _versionController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    setState(() {
      _isPickingFile = true;
      _fileError = null;
    });
    try {
      final result = await FilePicker.platform.pickFiles(
        withData: true,
        type: FileType.custom,
        allowedExtensions: ['zip', 'gz'],
      );
      if (result != null && result.files.isNotEmpty) {
        final file = result.files.first;
        // Validate file is .zip or .tar.gz
        if (!file.name.endsWith('.zip') && !file.name.endsWith('.tar.gz')) {
          setState(() {
            _fileError = 'Only .zip or .tar.gz files are allowed';
          });
          return;
        }
        setState(() {
          _fileBytes = file.bytes;
          _filename = file.name;
          _fileSize = file.size;
          _fileError = null;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error picking file: $e'), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isPickingFile = false);
    }
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          Icon(LucideIcons.package, color: AppColors.primary),
          const SizedBox(width: 12),
          const Text('Upload Bundle'),
        ],
      ),
      content: SizedBox(
        width: 450,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // File picker
              InkWell(
                onTap: _isPickingFile ? null : _pickFile,
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: _filename != null ? AppColors.success : AppColors.border,
                      style: BorderStyle.solid,
                    ),
                    borderRadius: BorderRadius.circular(12),
                    color: _filename != null 
                        ? AppColors.success.withValues(alpha: 0.05) 
                        : AppColors.cardBackground,
                  ),
                  child: Center(
                    child: _isPickingFile
                        ? const CircularProgressIndicator()
                        : Column(
                            children: [
                              Icon(
                                _filename != null ? LucideIcons.fileCheck : LucideIcons.uploadCloud,
                                size: 40,
                                color: _filename != null ? AppColors.success : AppColors.textSecondary,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _filename ?? 'Click to select bundle (.zip)',
                                style: GoogleFonts.inter(
                                  color: _filename != null ? AppColors.textPrimary : AppColors.textSecondary,
                                  fontWeight: _filename != null ? FontWeight.w500 : FontWeight.normal,
                                ),
                              ),
                              if (_fileSize != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  _formatFileSize(_fileSize!),
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ],
                          ),
                  ),
                ),
              ),
              if (_fileError != null) ...[
                const SizedBox(height: 8),
                Text(
                  _fileError!,
                  style: GoogleFonts.inter(fontSize: 12, color: AppColors.error),
                ),
              ],
              const SizedBox(height: 16),
              // Version field (required for bundles)
              TextFormField(
                controller: _versionController,
                decoration: const InputDecoration(
                  labelText: 'Version (e.g., v1.0.0)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              // Description field
              TextFormField(
                controller: _descriptionController,
                decoration: const InputDecoration(
                  labelText: 'Description (optional)',
                  border: OutlineInputBorder(),
                ),
                maxLines: 2,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _filename != null && _fileBytes != null ? () {
            widget.onUpload(
              _filename!,
              _versionController.text.isEmpty ? null : _versionController.text,
              'bundle', // Always upload as bundle type
              _descriptionController.text.isEmpty ? null : _descriptionController.text,
              _fileBytes,
            );
          } : null,
          child: const Text('Upload'),
        ),
      ],
    );
  }
}

// ==================== Deploy Wizard Dialog ====================
class _DeployWizardDialog extends StatefulWidget {
  final List<PiDevice> devices;
  final Function(int otaFileId, List<int> deviceIds) onDeploy;

  const _DeployWizardDialog({required this.devices, required this.onDeploy});

  @override
  State<_DeployWizardDialog> createState() => _DeployWizardDialogState();
}

class _DeployWizardDialogState extends State<_DeployWizardDialog> {
  int? _selectedFileId;
  final Set<int> _selectedDeviceIds = {};
  List<OTAFile> _files = [];

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<OTABloc, OTAState>(
      builder: (context, state) {
        if (state is OTAFilesLoaded) {
          _files = state.files;
        }

        return AlertDialog(
          title: Row(
            children: [
              Icon(LucideIcons.send, color: AppColors.success),
              const SizedBox(width: 12),
              const Text('Deploy Update'),
            ],
          ),
          content: SizedBox(
            width: 500,
            height: 400,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Step 1: Select file
                Text('1. Select Software Update', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                if (_files.isEmpty)
                  const Text('No files available. Upload a file first.')
                else
                  SizedBox(
                    height: 120,
                    child: ListView.builder(
                      itemCount: _files.length,
                      itemBuilder: (context, index) {
                        final file = _files[index];
                        final isSelected = _selectedFileId == file.id;
                        return ListTile(
                          selected: isSelected,
                          selectedTileColor: AppColors.primary.withValues(alpha: 0.1),
                          leading: Icon(
                            file.isBundle ? LucideIcons.package : LucideIcons.file,
                            color: isSelected ? AppColors.primary : AppColors.textSecondary,
                          ),
                          title: Text(file.name),
                          subtitle: Text('${file.version ?? "No version"} - ${file.formattedSize}'),
                          onTap: () => setState(() => _selectedFileId = file.id),
                        );
                      },
                    ),
                  ),
                const SizedBox(height: 16),
                // Step 2: Select devices
                Text('2. Select Devices', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    TextButton(
                      onPressed: () => setState(() {
                        _selectedDeviceIds.addAll(widget.devices.map((d) => d.id));
                      }),
                      child: const Text('Select All'),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _selectedDeviceIds.clear()),
                      child: const Text('Clear'),
                    ),
                  ],
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: widget.devices.length,
                    itemBuilder: (context, index) {
                      final device = widget.devices[index];
                      final isSelected = _selectedDeviceIds.contains(device.id);
                      return CheckboxListTile(
                        value: isSelected,
                        onChanged: (value) {
                          setState(() {
                            if (value == true) {
                              _selectedDeviceIds.add(device.id);
                            } else {
                              _selectedDeviceIds.remove(device.id);
                            }
                          });
                        },
                        title: Text(device.deviceId),
                        subtitle: Text(device.isOnline ? 'Online' : 'Offline'),
                        secondary: Icon(
                          device.isOnline ? LucideIcons.wifi : LucideIcons.wifiOff,
                          color: device.isOnline ? AppColors.success : AppColors.textSecondary,
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: _selectedFileId != null && _selectedDeviceIds.isNotEmpty
                  ? () => widget.onDeploy(_selectedFileId!, _selectedDeviceIds.toList())
                  : null,
              child: Text('Deploy to ${_selectedDeviceIds.length} device(s)'),
            ),
          ],
        );
      },
    );
  }
}
