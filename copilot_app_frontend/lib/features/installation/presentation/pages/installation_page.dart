import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/widgets/barcode_scanner_dialog.dart';
import '../../../../core/widgets/image_upload_widget.dart';
import '../../../../core/services/upload_service.dart';
import '../../../../core/services/secure_barcode_service.dart';
import '../../../../core/di/injection_container.dart';
import '../../installed_vehicles/presentation/widgets/installed_vehicles_tab.dart';

class InstallationPage extends StatefulWidget {
  const InstallationPage({super.key});

  @override
  State<InstallationPage> createState() => _InstallationPageState();
}

class _InstallationPageState extends State<InstallationPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoading = true;
  Map<String, dynamic> _stats = {};
  List<dynamic> _installations = [];
  List<dynamic> _pendingOrders = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);

    try {
      // Load dashboard stats
      final statsResponse = await ApiClient.instance.get('/installation/dashboard');
      if (statsResponse['success'] == true) {
        _stats = statsResponse['data'] ?? {};
      }

      // Load installations
      final installationsResponse = await ApiClient.instance.get('/installation');
      if (installationsResponse['success'] == true) {
        _installations = installationsResponse['data'] ?? [];
      }

      // Load pending orders
      final ordersResponse = await ApiClient.instance.get('/orders/pending');
      if (ordersResponse['success'] == true) {
        _pendingOrders = ordersResponse['data'] ?? [];
      }
    } catch (e) {
      debugPrint('Error loading installation data: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading data: $e'), backgroundColor: AppColors.error),
        );
      }
    }

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _buildHeader(),
        _buildTabBar(),
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : TabBarView(
                  controller: _tabController,
                  children: [
                    _buildDashboardTab(),
                    _buildOrdersTab(),
                    _buildInstallationsTab(),
                    const InstalledVehiclesTab(),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          bottom: BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Installation',
                style: GoogleFonts.inter(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Manage device installations and track progress',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          ElevatedButton.icon(
            onPressed: _showAssignDeviceDialog,
            icon: const Icon(LucideIcons.scanLine, size: 18),
            label: const Text('Assign Device'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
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
        labelColor: AppColors.primary,
        unselectedLabelColor: AppColors.textSecondary,
        indicatorColor: AppColors.primary,
        labelStyle: GoogleFonts.inter(fontWeight: FontWeight.w600),
        tabs: const [
          Tab(text: 'Dashboard'),
          Tab(text: 'Pending Orders'),
          Tab(text: 'Installations'),
          Tab(text: 'Installed Vehicles'),
        ],
      ),
    );
  }

  Widget _buildDashboardTab() {
    final readyToShip = _stats['ready_to_ship_count'] ?? 0;
    final pendingOrders = _stats['pending_orders_count'] ?? 0;
    final scheduled = _stats['scheduled_count'] ?? 0;
    final inProgress = _stats['in_progress_count'] ?? 0;
    final completedToday = _stats['completed_today_count'] ?? 0;
    final completedTotal = _stats['completed_total_count'] ?? 0;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Overview Section
          _buildOverviewSection(readyToShip, pendingOrders, scheduled, inProgress),
          const SizedBox(height: 24),
          // Completion Stats
          _buildCompletionStats(completedToday, completedTotal),
          const SizedBox(height: 32),
          // Installation Flow Section (Stage 4)
          _buildInstallationFlowSection(),
          const SizedBox(height: 32),
          // Quick Actions
          _buildQuickActions(),
          const SizedBox(height: 32),
          // Recent Activity
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _buildPendingOrdersCard()),
              const SizedBox(width: 24),
              Expanded(child: _buildRecentInstallationsCard()),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOverviewSection(int readyToShip, int pendingOrders, int scheduled, int inProgress) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF8B5CF6),
            Color(0xFF7C3AED),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF8B5CF6).withValues(alpha: 0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(LucideIcons.wrench, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Text(
                'Installation Pipeline',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: _buildPipelineStep(
                  'Ready to Ship',
                  readyToShip,
                  LucideIcons.truck,
                  isFirst: true,
                ),
              ),
              _buildPipelineArrow(),
              Expanded(
                child: _buildPipelineStep(
                  'Pending Orders',
                  pendingOrders,
                  LucideIcons.clock,
                ),
              ),
              _buildPipelineArrow(),
              Expanded(
                child: _buildPipelineStep(
                  'Scheduled',
                  scheduled,
                  LucideIcons.calendar,
                ),
              ),
              _buildPipelineArrow(),
              Expanded(
                child: _buildPipelineStep(
                  'In Progress',
                  inProgress,
                  LucideIcons.wrench,
                  isLast: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPipelineStep(String label, int value, IconData icon, {bool isFirst = false, bool isLast = false}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Icon(icon, color: Colors.white, size: 24),
          const SizedBox(height: 8),
          Text(
            '$value',
            style: GoogleFonts.inter(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 11,
              color: Colors.white.withValues(alpha: 0.8),
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildPipelineArrow() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Icon(
        LucideIcons.chevronRight,
        color: Colors.white.withValues(alpha: 0.5),
        size: 20,
      ),
    );
  }

  Widget _buildCompletionStats(int today, int total) {
    return Row(
      children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(LucideIcons.calendarCheck, color: AppColors.success, size: 28),
                ),
                const SizedBox(width: 20),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$today',
                      style: GoogleFonts.inter(
                        fontSize: 36,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      'Completed Today',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF8BC34A).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(LucideIcons.checkCircle, color: Color(0xFF8BC34A), size: 28),
                ),
                const SizedBox(width: 20),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$total',
                      style: GoogleFonts.inter(
                        fontSize: 36,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      'Total Completed',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInstallationFlowSection() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF8B5CF6).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(LucideIcons.workflow, color: Color(0xFF8B5CF6), size: 20),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Stage 4: Installation Flow',
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    'Device lifecycle from assignment to activation',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 24),
          
          // Flow Steps
          Row(
            children: [
              Expanded(child: _buildFlowStep(
                step: '1',
                title: 'Schedule',
                description: 'Set date, time & location\nAssign installer',
                icon: LucideIcons.calendarPlus,
                color: const Color(0xFF3B82F6),
                isFirst: true,
              )),
              _buildFlowConnector(),
              Expanded(child: _buildFlowStep(
                step: '2',
                title: 'In Progress',
                description: 'Installer arrives\nPhysical installation',
                icon: LucideIcons.wrench,
                color: const Color(0xFFF59E0B),
              )),
              _buildFlowConnector(),
              Expanded(child: _buildFlowStep(
                step: '3',
                title: 'Link Vehicle',
                description: 'Associate device\nwith vehicle',
                icon: LucideIcons.link,
                color: const Color(0xFF8B5CF6),
              )),
              _buildFlowConnector(),
              Expanded(child: _buildFlowStep(
                step: '4',
                title: 'Verify Data',
                description: 'Check telemetry\nGPS & driver status',
                icon: LucideIcons.checkSquare,
                color: const Color(0xFF06B6D4),
              )),
              _buildFlowConnector(),
              Expanded(child: _buildFlowStep(
                step: '5',
                title: 'Completed',
                description: 'Device INSTALLED\n→ ACTIVE',
                icon: LucideIcons.checkCircle,
                color: const Color(0xFF10B981),
                isLast: true,
              )),
            ],
          ),
          
          const SizedBox(height: 24),
          const Divider(color: AppColors.border),
          const SizedBox(height: 16),
          
          // Status Legend & Database Updates
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Status Flow
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Installation Status Flow',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _buildStatusChip('scheduled', const Color(0xFF3B82F6)),
                        const Icon(LucideIcons.arrowRight, size: 14, color: AppColors.textSecondary),
                        _buildStatusChip('in_progress', const Color(0xFFF59E0B)),
                        const Icon(LucideIcons.arrowRight, size: 14, color: AppColors.textSecondary),
                        _buildStatusChip('completed', const Color(0xFF10B981)),
                        Text(' / ', style: GoogleFonts.inter(color: AppColors.textSecondary)),
                        _buildStatusChip('failed', const Color(0xFFEF4444)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 32),
              // Post-Installation Updates
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Post-Installation Updates',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildUpdateItem(LucideIcons.database, 'installations.status', 'completed'),
                    const SizedBox(height: 6),
                    _buildUpdateItem(LucideIcons.checkSquare, 'installations.data_verified', 'true'),
                    const SizedBox(height: 6),
                    _buildUpdateItem(LucideIcons.package, 'inventory_items.status', 'installed'),
                    const SizedBox(height: 6),
                    _buildUpdateItem(LucideIcons.cpu, 'devices.state', 'installed → active'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFlowStep({
    required String step,
    required String title,
    required String description,
    required IconData icon,
    required Color color,
    bool isFirst = false,
    bool isLast = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Text(
                    step,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Icon(icon, color: color, size: 20),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            description,
            style: GoogleFonts.inter(
              fontSize: 11,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildFlowConnector() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        children: [
          Container(
            width: 24,
            height: 2,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.textSecondary.withOpacity(0.3),
                  AppColors.textSecondary.withOpacity(0.1),
                ],
              ),
            ),
          ),
          const Icon(LucideIcons.chevronRight, size: 16, color: AppColors.textSecondary),
        ],
      ),
    );
  }

  Widget _buildStatusChip(String status, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(
        status,
        style: GoogleFonts.robotoMono(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: color,
        ),
      ),
    );
  }

  Widget _buildUpdateItem(IconData icon, String field, String value) {
    return Row(
      children: [
        Icon(icon, size: 14, color: AppColors.textSecondary),
        const SizedBox(width: 8),
        Text(
          field,
          style: GoogleFonts.robotoMono(
            fontSize: 11,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          '=',
          style: GoogleFonts.robotoMono(
            fontSize: 11,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(width: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: AppColors.success.withOpacity(0.1),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            value,
            style: GoogleFonts.robotoMono(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: AppColors.success,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPendingOrdersCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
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
                      color: AppColors.warning.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(LucideIcons.clock, color: AppColors.warning, size: 18),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Pending Orders',
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              TextButton(
                onPressed: () => _tabController.animateTo(1),
                child: Text(
                  'View All',
                  style: GoogleFonts.inter(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_pendingOrders.isEmpty)
            _buildEmptyPlaceholder('No pending orders', LucideIcons.clock)
          else
            ...(_pendingOrders.take(3).map((order) => _PendingOrderItem(order: order)).toList()),
        ],
      ),
    );
  }

  Widget _buildRecentInstallationsCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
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
                      color: AppColors.success.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(LucideIcons.wrench, color: AppColors.success, size: 18),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Recent Installations',
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              TextButton(
                onPressed: () => _tabController.animateTo(2),
                child: Text(
                  'View All',
                  style: GoogleFonts.inter(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_installations.isEmpty)
            _buildEmptyPlaceholder('No installations yet', LucideIcons.wrench)
          else
            ...(_installations.take(3).map((inst) => _InstallationItem(installation: inst)).toList()),
        ],
      ),
    );
  }

  Widget _buildEmptyPlaceholder(String message, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Center(
        child: Column(
          children: [
            Icon(icon, size: 32, color: AppColors.textSecondary.withValues(alpha: 0.5)),
            const SizedBox(height: 8),
            Text(
              message,
              style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsGridOld() {
    return GridView.count(
      crossAxisCount: 6,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 16,
      crossAxisSpacing: 16,
      childAspectRatio: 1.5,
      children: [
        _StatCard(
          title: 'Ready to Ship',
          value: '${_stats['ready_to_ship_count'] ?? 0}',
          icon: LucideIcons.truck,
          color: AppColors.info,
        ),
        _StatCard(
          title: 'Pending Orders',
          value: '${_stats['pending_orders_count'] ?? 0}',
          icon: LucideIcons.clock,
          color: AppColors.warning,
        ),
        _StatCard(
          title: 'Scheduled',
          value: '${_stats['scheduled_count'] ?? 0}',
          icon: LucideIcons.calendar,
          color: const Color(0xFF9C27B0),
        ),
        _StatCard(
          title: 'In Progress',
          value: '${_stats['in_progress_count'] ?? 0}',
          icon: LucideIcons.wrench,
          color: const Color(0xFF00BCD4),
        ),
        _StatCard(
          title: 'Today',
          value: '${_stats['completed_today_count'] ?? 0}',
          icon: LucideIcons.calendarCheck,
          color: AppColors.success,
        ),
        _StatCard(
          title: 'Total Done',
          value: '${_stats['completed_total_count'] ?? 0}',
          icon: LucideIcons.checkCircle,
          color: const Color(0xFF8BC34A),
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
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            _QuickActionCard(
              title: 'Assign Device',
              subtitle: 'Scan & assign to fleet owner',
              icon: LucideIcons.scanLine,
              onTap: _showAssignDeviceDialog,
            ),
            _QuickActionCard(
              title: 'Create Vehicle',
              subtitle: 'Add dummy vehicle',
              icon: LucideIcons.car,
              onTap: _showCreateVehicleDialog,
            ),
            _QuickActionCard(
              title: 'Verify Data',
              subtitle: 'Check device data flow',
              icon: LucideIcons.checkCircle,
              onTap: _showVerifyDataDialog,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildOrdersTab() {
    if (_pendingOrders.isEmpty) {
      return _buildEmptyState(
        icon: LucideIcons.shoppingCart,
        title: 'No pending orders',
        subtitle: 'New orders will appear here',
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(24),
      itemCount: _pendingOrders.length,
      itemBuilder: (context, index) {
        final order = _pendingOrders[index];
        return _OrderCard(order: order);
      },
    );
  }

  Widget _buildInstallationsTab() {
    if (_installations.isEmpty) {
      return _buildEmptyState(
        icon: LucideIcons.wrench,
        title: 'No installations yet',
        subtitle: 'Assign devices to start installations',
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(24),
      itemCount: _installations.length,
      itemBuilder: (context, index) {
        final installation = _installations[index];
        return _InstallationCard(
          installation: installation,
          onAction: _loadData,
        );
      },
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, size: 48, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 24),
          Text(
            title,
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: GoogleFonts.inter(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  void _showAssignDeviceDialog() {
    showDialog(
      context: context,
      builder: (context) => _AssignDeviceDialog(onAssigned: _loadData),
    );
  }

  void _showCreateVehicleDialog() {
    showDialog(
      context: context,
      builder: (context) => _CreateVehicleDialog(onCreated: _loadData),
    );
  }

  void _showVerifyDataDialog() {
    showDialog(
      context: context,
      builder: (context) => _VerifyDataDialog(onVerified: _loadData),
    );
  }
}

class _PendingOrderItem extends StatelessWidget {
  final Map<String, dynamic> order;

  const _PendingOrderItem({required this.order});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Center(
              child: Icon(LucideIcons.package, size: 18, color: AppColors.warning),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Order #${order['id'] ?? ''}',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  '${order['quantity'] ?? 0} units',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'PENDING',
              style: GoogleFonts.inter(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: AppColors.warning,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InstallationItem extends StatelessWidget {
  final Map<String, dynamic> installation;

  const _InstallationItem({required this.installation});

  @override
  Widget build(BuildContext context) {
    final status = installation['status'] as String? ?? 'scheduled';
    final statusColor = _getStatusColor(status);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Center(
              child: Icon(LucideIcons.wrench, size: 18, color: statusColor),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Installation #${installation['id'] ?? ''}',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  installation['device_id'] ?? 'No device',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              status.toUpperCase(),
              style: GoogleFonts.inter(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: statusColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'scheduled':
        return const Color(0xFF9C27B0);
      case 'in_progress':
        return const Color(0xFF00BCD4);
      case 'completed':
        return AppColors.success;
      case 'failed':
        return AppColors.error;
      default:
        return AppColors.textSecondary;
    }
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const Spacer(),
          Text(
            value,
            style: GoogleFonts.inter(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          Text(
            title,
            style: GoogleFonts.inter(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  const _QuickActionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 240,
          padding: const EdgeInsets.all(20),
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
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  final Map<String, dynamic> order;

  const _OrderCard({required this.order});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(20),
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
              color: AppColors.warning.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(LucideIcons.package, color: AppColors.warning, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  order['order_number'] ?? 'Unknown',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Fleet Owner: ${order['fleet_owner']?['email'] ?? 'N/A'}',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'Qty: ${order['quantity'] ?? 0}',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'PENDING',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.warning,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InstallationCard extends StatefulWidget {
  final Map<String, dynamic> installation;
  final VoidCallback onAction;

  const _InstallationCard({required this.installation, required this.onAction});

  @override
  State<_InstallationCard> createState() => _InstallationCardState();
}

class _InstallationCardState extends State<_InstallationCard> {
  bool _isUpdating = false;

  Color _getStatusColor(String? status) {
    switch (status) {
      case 'scheduled':
        return AppColors.info;
      case 'in_progress':
        return AppColors.warning;
      case 'completed':
        return AppColors.success;
      case 'failed':
        return AppColors.error;
      default:
        return AppColors.textSecondary;
    }
  }

  IconData _getStatusIcon(String? status) {
    switch (status) {
      case 'scheduled':
        return LucideIcons.calendar;
      case 'in_progress':
        return LucideIcons.wrench;
      case 'completed':
        return LucideIcons.checkCircle;
      case 'failed':
        return LucideIcons.xCircle;
      default:
        return LucideIcons.helpCircle;
    }
  }

  Future<void> _updateStatus(String newStatus) async {
    final installationId = widget.installation['id'];
    if (installationId == null) return;

    setState(() => _isUpdating = true);

    try {
      final response = await ApiClient.instance.patch(
        '/installation/$installationId/status',
        data: {'status': newStatus},
      );

      if (response['success'] == true) {
        widget.onAction();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Status updated to $newStatus'),
              backgroundColor: AppColors.success,
            ),
          );
        }
      } else {
        throw Exception(response['error'] ?? 'Failed to update status');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: AppColors.error),
        );
      }
    }

    if (mounted) setState(() => _isUpdating = false);
  }

  void _showStatusMenu() {
    final currentStatus = widget.installation['status'] as String?;
    final RenderBox button = context.findRenderObject() as RenderBox;
    final RenderBox overlay = Navigator.of(context).overlay!.context.findRenderObject() as RenderBox;
    final Offset position = button.localToGlobal(Offset(button.size.width - 150, button.size.height), ancestor: overlay);

    final statuses = [
      {'value': 'scheduled', 'label': 'Scheduled', 'icon': LucideIcons.calendar, 'color': AppColors.info},
      {'value': 'in_progress', 'label': 'In Progress', 'icon': LucideIcons.wrench, 'color': AppColors.warning},
      {'value': 'completed', 'label': 'Completed', 'icon': LucideIcons.checkCircle, 'color': AppColors.success},
      {'value': 'failed', 'label': 'Failed', 'icon': LucideIcons.xCircle, 'color': AppColors.error},
    ];

    showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(position.dx, position.dy, position.dx + 150, position.dy),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      items: statuses.map((s) {
        final isSelected = s['value'] == currentStatus;
        return PopupMenuItem<String>(
          value: s['value'] as String,
          enabled: !isSelected,
          child: Row(
            children: [
              Icon(s['icon'] as IconData, size: 16, color: isSelected ? AppColors.textSecondary : s['color'] as Color),
              const SizedBox(width: 10),
              Text(
                s['label'] as String,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                  color: isSelected ? AppColors.textSecondary : AppColors.textPrimary,
                ),
              ),
              if (isSelected) ...[
                const Spacer(),
                const Icon(LucideIcons.check, size: 14, color: AppColors.success),
              ],
            ],
          ),
        );
      }).toList(),
    ).then((selectedStatus) {
      if (selectedStatus != null && selectedStatus != currentStatus) {
        _updateStatus(selectedStatus);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final status = widget.installation['status'] as String?;
    final statusColor = _getStatusColor(status);
    final statusIcon = _getStatusIcon(status);
    final deviceId = widget.installation['device_id'] ?? 'Unknown';
    final fleetOwnerEmail = widget.installation['fleet_owner']?['email'] ?? 'N/A';
    final fleetOwnerName = widget.installation['fleet_owner']?['name'] ?? '';
    final vehiclePlate = widget.installation['vehicle']?['plate_number'];
    final scheduledAt = widget.installation['scheduled_at'];

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(20),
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
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(statusIcon, color: statusColor, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(LucideIcons.cpu, size: 14, color: AppColors.textSecondary),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            deviceId,
                            style: GoogleFonts.robotoMono(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(LucideIcons.user, size: 12, color: AppColors.textSecondary),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            fleetOwnerName.isNotEmpty ? '$fleetOwnerName ($fleetOwnerEmail)' : fleetOwnerEmail,
                            style: GoogleFonts.inter(fontSize: 12, color: AppColors.textSecondary),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    if (vehiclePlate != null) ...[
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          const Icon(LucideIcons.car, size: 12, color: AppColors.textSecondary),
                          const SizedBox(width: 6),
                          Text(
                            vehiclePlate,
                            style: GoogleFonts.inter(fontSize: 12, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              // Status badge with dropdown
              InkWell(
                onTap: _isUpdating ? null : _showStatusMenu,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: statusColor.withOpacity(0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_isUpdating)
                        SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(strokeWidth: 2, color: statusColor),
                        )
                      else
                        Text(
                          (status ?? 'unknown').replaceAll('_', ' ').toUpperCase(),
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: statusColor,
                          ),
                        ),
                      const SizedBox(width: 4),
                      Icon(LucideIcons.chevronDown, size: 14, color: statusColor),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (scheduledAt != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(LucideIcons.clock, size: 12, color: AppColors.textSecondary),
                      const SizedBox(width: 6),
                      Text(
                        'Scheduled: ${_formatDate(scheduledAt)}',
                        style: GoogleFonts.inter(fontSize: 11, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              if (widget.installation['location'] != null && (widget.installation['location'] as String).isNotEmpty) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(LucideIcons.mapPin, size: 12, color: AppColors.textSecondary),
                      const SizedBox(width: 6),
                      Text(
                        widget.installation['location'] as String,
                        style: GoogleFonts.inter(fontSize: 11, color: AppColors.textSecondary),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
              const Spacer(),
              // Schedule button - only show for scheduled or in_progress status
              if (status == 'scheduled' || status == 'in_progress')
                TextButton.icon(
                  onPressed: () => _showScheduleDialog(),
                  icon: const Icon(LucideIcons.calendarPlus, size: 14),
                  label: Text(scheduledAt != null ? 'Reschedule' : 'Schedule'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  void _showScheduleDialog() {
    final installationId = widget.installation['id'];
    final location = widget.installation['location'] as String?;
    final scheduledAtStr = widget.installation['scheduled_at'] as String?;
    DateTime? scheduledAt;
    if (scheduledAtStr != null) {
      try {
        scheduledAt = DateTime.parse(scheduledAtStr);
      } catch (_) {}
    }

    showDialog(
      context: context,
      builder: (context) => _ScheduleInstallationDialog(
        installationId: installationId is int ? installationId : int.tryParse(installationId.toString()) ?? 0,
        currentLocation: location,
        currentScheduledAt: scheduledAt,
        onScheduled: widget.onAction,
      ),
    );
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null) return 'N/A';
    try {
      final date = DateTime.parse(dateStr);
      // Convert to IST (Indian Standard Time)
      final istDate = AppDateUtils.toIST(date);
      return '${istDate.day}/${istDate.month}/${istDate.year} ${istDate.hour.toString().padLeft(2, '0')}:${istDate.minute.toString().padLeft(2, '0')} IST';
    } catch (e) {
      return dateStr;
    }
  }
}

// Assign Device Dialog
class _AssignDeviceDialog extends StatefulWidget {
  final VoidCallback onAssigned;

  const _AssignDeviceDialog({required this.onAssigned});

  @override
  State<_AssignDeviceDialog> createState() => _AssignDeviceDialogState();
}

class _AssignDeviceDialogState extends State<_AssignDeviceDialog> {
  final _deviceIdController = TextEditingController();
  final _emailController = TextEditingController();
  final _deviceFocusNode = FocusNode();
  final _emailFocusNode = FocusNode();
  
  bool _isLoading = false;
  bool _isSearchingDevices = false;
  bool _isSearchingOwners = false;
  bool _showDeviceList = false;
  bool _showOwnerList = false;
  
  List<dynamic> _deviceSuggestions = [];
  List<dynamic> _ownerSuggestions = [];
  
  String? _selectedDeviceId;
  String? _selectedOwnerEmail;
  String? _selectedOwnerName;

  @override
  void initState() {
    super.initState();
    _deviceFocusNode.addListener(_onDeviceFocusChange);
    _emailFocusNode.addListener(_onEmailFocusChange);
    _loadInitialDevices();
    _loadInitialOwners();
  }

  @override
  void dispose() {
    _deviceIdController.dispose();
    _emailController.dispose();
    _deviceFocusNode.dispose();
    _emailFocusNode.dispose();
    super.dispose();
  }

  void _onDeviceFocusChange() {
    if (_deviceFocusNode.hasFocus) {
      setState(() => _showDeviceList = true);
    } else {
      Future.delayed(const Duration(milliseconds: 200), () {
        if (mounted) setState(() => _showDeviceList = false);
      });
    }
  }

  void _onEmailFocusChange() {
    if (_emailFocusNode.hasFocus) {
      setState(() => _showOwnerList = true);
    } else {
      Future.delayed(const Duration(milliseconds: 200), () {
        if (mounted) setState(() => _showOwnerList = false);
      });
    }
  }

  Future<void> _loadInitialDevices() async {
    setState(() => _isSearchingDevices = true);
    try {
      final response = await ApiClient.instance.get('/installation/assignable-devices', queryParameters: {'limit': '10'});
      if (response['success'] == true && mounted) {
        setState(() => _deviceSuggestions = response['data'] ?? []);
      }
    } catch (e) {
      debugPrint('Error loading devices: $e');
    }
    if (mounted) setState(() => _isSearchingDevices = false);
  }

  Future<void> _loadInitialOwners() async {
    setState(() => _isSearchingOwners = true);
    try {
      final response = await ApiClient.instance.get('/installation/search-fleet-owners', queryParameters: {'limit': '10'});
      if (response['success'] == true && mounted) {
        setState(() => _ownerSuggestions = response['data'] ?? []);
      }
    } catch (e) {
      debugPrint('Error loading owners: $e');
    }
    if (mounted) setState(() => _isSearchingOwners = false);
  }

  String? _deviceValidationError;
  
  Future<void> _searchDevices(String query) async {
    setState(() {
      _isSearchingDevices = true;
      _deviceValidationError = null;
    });
    try {
      final response = await ApiClient.instance.get('/installation/assignable-devices', queryParameters: {'q': query, 'limit': '10'});
      if (response['success'] == true && mounted) {
        final devices = response['data'] ?? [];
        setState(() => _deviceSuggestions = devices);
        
        // If no results and query looks like a device ID, check why it's not available
        // Device IDs typically start with 'DM' or are long alphanumeric strings
        if (devices.isEmpty && query.isNotEmpty && (query.startsWith('DM') || query.length >= 10)) {
          _validateDeviceStatus(query);
        }
      }
    } catch (e) {
      debugPrint('Error searching devices: $e');
    }
    if (mounted) setState(() => _isSearchingDevices = false);
  }
  
  Future<void> _validateDeviceStatus(String deviceId) async {
    try {
      // Check device status via general device endpoint
      final response = await ApiClient.instance.get('/devices', queryParameters: {'q': deviceId, 'limit': '1'});
      if (response['success'] == true && mounted) {
        final devices = response['data'] ?? [];
        if (devices.isNotEmpty) {
          final device = devices[0];
          final state = device['state'] as String? ?? '';
          final ownerName = device['owner_name'] as String?;
          
          String errorMsg;
          if (state == 'assigned' || state == 'installed' || state == 'active') {
            errorMsg = 'Device "$deviceId" is already ${state == 'assigned' ? 'assigned' : state}';
            if (ownerName != null && ownerName.isNotEmpty) {
              errorMsg += ' to $ownerName';
            }
          } else if (state == 'created' || state == 'manufactured') {
            errorMsg = 'Device "$deviceId" is not yet provisioned (state: $state)';
          } else {
            errorMsg = 'Device "$deviceId" is not available for assignment (state: $state)';
          }
          
          setState(() => _deviceValidationError = errorMsg);
        } else {
          setState(() => _deviceValidationError = 'Device "$deviceId" not found');
        }
      }
    } catch (e) {
      debugPrint('Error validating device: $e');
    }
  }

  Future<void> _searchOwners(String query) async {
    setState(() => _isSearchingOwners = true);
    try {
      final response = await ApiClient.instance.get('/installation/search-fleet-owners', queryParameters: {'q': query, 'limit': '10'});
      if (response['success'] == true && mounted) {
        setState(() => _ownerSuggestions = response['data'] ?? []);
      }
    } catch (e) {
      debugPrint('Error searching owners: $e');
    }
    if (mounted) setState(() => _isSearchingOwners = false);
  }

  void _selectDevice(Map<String, dynamic> device) {
    final deviceId = device['device_id'] as String? ?? '';
    setState(() {
      _selectedDeviceId = deviceId;
      _deviceIdController.text = deviceId;
      _showDeviceList = false;
    });
    _deviceFocusNode.unfocus();
  }

  void _selectOwner(Map<String, dynamic> owner) {
    final email = owner['email'] as String? ?? '';
    final name = owner['name'] as String? ?? '';
    setState(() {
      _selectedOwnerEmail = email;
      _selectedOwnerName = name;
      _emailController.text = email;
      _showOwnerList = false;
    });
    _emailFocusNode.unfocus();
  }

  Future<void> _assignDevice() async {
    final deviceId = _selectedDeviceId ?? _deviceIdController.text;
    final email = _selectedOwnerEmail ?? _emailController.text;
    
    if (deviceId.isEmpty || email.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill all fields'), backgroundColor: AppColors.error),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final response = await ApiClient.instance.post('/installation/assign-device', data: {
        'device_id': deviceId,
        'fleet_owner_email': email,
      });

      if (response['success'] == true) {
        widget.onAssigned();
        if (mounted) Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Device assigned successfully'), backgroundColor: AppColors.success),
        );
      } else {
        throw Exception(response['error'] ?? 'Failed to assign device');
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: AppColors.error),
      );
    }

    if (mounted) setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    final isReadyToAssign = _selectedDeviceId != null && _selectedOwnerEmail != null;
    
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 520,
        constraints: const BoxConstraints(maxHeight: 700),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.15),
              blurRadius: 30,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header with gradient
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.primary, AppColors.primary.withBlue(200)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(LucideIcons.link, color: Colors.white, size: 24),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Assign Device',
                          style: GoogleFonts.inter(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          'Connect device to fleet owner',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            color: Colors.white.withOpacity(0.8),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(LucideIcons.x, color: Colors.white),
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.white.withOpacity(0.2),
                    ),
                  ),
                ],
              ),
            ),
            
            // Step indicators
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 20),
              color: const Color(0xFFF8FAFC),
              child: Row(
                children: [
                  _buildStepIndicator(1, 'Scan Device', _selectedDeviceId != null),
                  Expanded(
                    child: Container(
                      height: 2,
                      color: _selectedDeviceId != null ? AppColors.primary : AppColors.border,
                    ),
                  ),
                  _buildStepIndicator(2, 'Select Owner', _selectedOwnerEmail != null),
                  Expanded(
                    child: Container(
                      height: 2,
                      color: _selectedOwnerEmail != null ? AppColors.primary : AppColors.border,
                    ),
                  ),
                  _buildStepIndicator(3, 'Assign', _selectedDeviceId != null && _selectedOwnerEmail != null),
                ],
              ),
            ),
            
            // Content
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Step 1: Device ID Card
                    _buildAssignScanCard(
                      title: 'Device ID',
                      subtitle: 'Scan device barcode or search by ID',
                      icon: LucideIcons.cpu,
                      controller: _deviceIdController,
                      focusNode: _deviceFocusNode,
                      isValid: _selectedDeviceId != null,
                      isLoading: _isSearchingDevices,
                      validInfo: _selectedDeviceId,
                      errorMessage: _deviceValidationError,
                      suggestions: _deviceSuggestions,
                      onSuggestionTap: _selectDevice,
                      onScan: () async {
                        final result = await BarcodeScannerDialog.scan(
                          context,
                          title: 'Scan Device Barcode',
                          subtitle: 'Point camera at the device barcode/QR code',
                          validateWithBackend: false,
                          scanContext: 'device',
                        );
                        final rawValue = result?.identifier;
                        if (rawValue != null && rawValue.isNotEmpty) {
                          // Decode secure token if needed
                          final deviceId = await _parseDeviceBarcode(rawValue);
                          if (deviceId.isNotEmpty) {
                            _deviceIdController.text = deviceId;
                            setState(() => _selectedDeviceId = deviceId);
                            _searchDevices(deviceId);
                          } else if (rawValue.startsWith('v1.')) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Invalid or expired QR code. Please try again.'),
                                backgroundColor: AppColors.error,
                              ),
                            );
                          }
                        }
                      },
                      onChanged: (value) {
                        _selectedDeviceId = null;
                        _searchDevices(value);
                      },
                      onClear: () {
                        setState(() {
                          _selectedDeviceId = null;
                          _deviceIdController.clear();
                          _deviceSuggestions = [];
                          _showDeviceList = false;
                        });
                      },
                      showList: _showDeviceList,
                      itemBuilder: (device) => _buildDeviceItem(device),
                    ),
                    
                    const SizedBox(height: 16),
                    
                    // Step 2: Fleet Owner Card
                    _buildAssignScanCard(
                      title: 'Fleet Owner',
                      subtitle: 'Search fleet owner by name or email',
                      icon: LucideIcons.user,
                      controller: _emailController,
                      focusNode: _emailFocusNode,
                      isValid: _selectedOwnerEmail != null,
                      isLoading: _isSearchingOwners,
                      validInfo: _selectedOwnerName,
                      errorMessage: null,
                      suggestions: _ownerSuggestions,
                      onSuggestionTap: _selectOwner,
                      onScan: null, // No scan for fleet owner
                      onChanged: (value) {
                        _selectedOwnerEmail = null;
                        _selectedOwnerName = null;
                        _searchOwners(value);
                      },
                      onClear: () {
                        setState(() {
                          _selectedOwnerEmail = null;
                          _selectedOwnerName = null;
                          _emailController.clear();
                          _ownerSuggestions = [];
                          _showOwnerList = false;
                        });
                      },
                      showList: _showOwnerList,
                      itemBuilder: (owner) => _buildOwnerItem(owner),
                    ),
                    
                    // Ready to assign indicator
                    if (isReadyToAssign) ...[
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              AppColors.success.withOpacity(0.1),
                              AppColors.success.withOpacity(0.05),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.success.withOpacity(0.3)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppColors.success,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(LucideIcons.checkCircle2, size: 20, color: Colors.white),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Ready to Assign!',
                                    style: GoogleFonts.inter(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.success,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Click the button below to complete assignment',
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            
            // Footer
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(20),
                  bottomRight: Radius.circular(20),
                ),
                border: Border(top: BorderSide(color: Colors.grey.shade200)),
              ),
              child: Row(
                children: [
                  // Info text
                  Expanded(
                    child: Row(
                      children: [
                        Icon(LucideIcons.info, size: 16, color: AppColors.textSecondary),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'Device will be marked "Assigned"',
                            style: GoogleFonts.inter(fontSize: 12, color: AppColors.textSecondary),
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text('Cancel', style: GoogleFonts.inter(color: AppColors.textSecondary)),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: isReadyToAssign && !_isLoading ? _assignDevice : null,
                    icon: _isLoading 
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(LucideIcons.link, size: 16),
                    label: Text('Assign Device', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: AppColors.border,
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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

  /// Parse device barcode and extract Device ID
  /// Supports formats: "DEV|device-id", "device-id", or secure token "v1.<IV>.<CIPHERTEXT>"
  Future<String> _parseDeviceBarcode(String barcode) async {
    final trimmed = barcode.trim();
    
    // Format: DEV|device-id
    if (trimmed.startsWith('DEV|')) {
      final parts = trimmed.split('|');
      if (parts.length >= 2) {
        return parts[1];
      }
    }
    
    // Format: Secure token v1.<IV>.<CIPHERTEXT>
    if (trimmed.startsWith('v1.')) {
      try {
        await SecureBarcode.initialize();
        final payload = SecureBarcode.instance.decryptToken(trimmed);
        if (payload != null && payload.identifier.isNotEmpty) {
          return payload.identifier;
        }
      } catch (e) {
        debugPrint('Error decoding secure token: $e');
      }
      // Return empty if decoding fails
      return '';
    }
    
    return trimmed;
  }

  Widget _buildStepIndicator(int step, String label, bool isCompleted) {
    final isActive = isCompleted || (step == 1);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: isCompleted ? AppColors.primary : (isActive ? AppColors.primary : Colors.white),
            shape: BoxShape.circle,
            border: Border.all(
              color: isActive ? AppColors.primary : AppColors.border,
              width: 2,
            ),
          ),
          child: Center(
            child: isCompleted
                ? const Icon(LucideIcons.check, size: 18, color: Colors.white)
                : Text(
                    '$step',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: isActive ? Colors.white : AppColors.textSecondary,
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: isActive ? AppColors.primary : AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildAssignScanCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required TextEditingController controller,
    required FocusNode focusNode,
    required bool isValid,
    required bool isLoading,
    String? validInfo,
    String? errorMessage,
    required List<dynamic> suggestions,
    required Function(Map<String, dynamic>) onSuggestionTap,
    VoidCallback? onScan,
    required Function(String) onChanged,
    required VoidCallback onClear,
    required bool showList,
    required Widget Function(Map<String, dynamic>) itemBuilder,
  }) {
    final hasError = errorMessage != null && errorMessage.isNotEmpty;
    final borderColor = isValid ? AppColors.success : (hasError ? AppColors.error : AppColors.border);
    
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: borderColor,
          width: isValid ? 2 : 1,
        ),
        boxShadow: isValid ? [
          BoxShadow(
            color: AppColors.success.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ] : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Card header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 0),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isValid 
                        ? AppColors.success.withOpacity(0.1) 
                        : AppColors.primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    isValid ? LucideIcons.checkCircle2 : icon,
                    size: 18,
                    color: isValid ? AppColors.success : AppColors.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: GoogleFonts.inter(
                          fontSize: 14,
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
                // Scan button
                if (onScan != null)
                  Material(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(10),
                    child: InkWell(
                      onTap: isLoading ? null : onScan,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(LucideIcons.scanLine, size: 18, color: Colors.white),
                            const SizedBox(width: 6),
                            Text(
                              'Scan',
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          
          // Search input field
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: showList ? AppColors.primary.withOpacity(0.5) : Colors.transparent,
                  width: 1.5,
                ),
              ),
              child: Row(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: Icon(LucideIcons.search, size: 18, color: AppColors.textSecondary),
                  ),
                  Expanded(
                    child: TextField(
                      controller: controller,
                      focusNode: focusNode,
                      style: GoogleFonts.robotoMono(fontSize: 13),
                      decoration: InputDecoration(
                        hintText: 'Search or select...',
                        hintStyle: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary.withOpacity(0.6)),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                      ),
                      onChanged: onChanged,
                    ),
                  ),
                  if (isLoading)
                    const Padding(
                      padding: EdgeInsets.only(right: 12),
                      child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                    )
                  else if (controller.text.isNotEmpty)
                    IconButton(
                      icon: const Icon(LucideIcons.x, size: 16),
                      onPressed: onClear,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: Icon(
                        showList ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                        size: 16,
                        color: AppColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
          ),
          
          // Error message
          if (hasError)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.error.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.error.withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(LucideIcons.alertCircle, size: 16, color: AppColors.error),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        errorMessage!,
                        style: GoogleFonts.inter(fontSize: 12, color: AppColors.error, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          
          // Suggestions list
          if (showList && !hasError)
            Container(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              constraints: const BoxConstraints(maxHeight: 150),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: suggestions.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(16),
                      child: Center(
                        child: Text(
                          isLoading ? 'Loading...' : 'No results found',
                          style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary),
                        ),
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: suggestions.length,
                      itemBuilder: (context, index) {
                        final item = suggestions[index] as Map<String, dynamic>;
                        return InkWell(
                          onTap: () => onSuggestionTap(item),
                          child: itemBuilder(item),
                        );
                      },
                    ),
            ),
          
          // Valid info display
          if (isValid && validInfo != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.success.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(LucideIcons.checkCircle, size: 14, color: AppColors.success),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        validInfo,
                        style: GoogleFonts.robotoMono(fontSize: 12, color: AppColors.success, fontWeight: FontWeight.w500),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSearchField({
    required TextEditingController controller,
    required FocusNode focusNode,
    required String hintText,
    required bool isLoading,
    required bool showList,
    required List<dynamic> suggestions,
    required Function(String) onChanged,
    required Function(Map<String, dynamic>) onSelect,
    required Widget Function(Map<String, dynamic>) itemBuilder,
    required IconData icon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: showList ? AppColors.primary.withOpacity(0.5) : AppColors.border,
              width: showList ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Icon(icon, size: 18, color: AppColors.textSecondary),
              ),
              Expanded(
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  style: GoogleFonts.robotoMono(fontSize: 13),
                  decoration: InputDecoration(
                    hintText: hintText,
                    hintStyle: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary.withOpacity(0.6)),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                  ),
                  onChanged: onChanged,
                ),
              ),
              if (isLoading)
                const Padding(
                  padding: EdgeInsets.only(right: 12),
                  child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                )
              else if (controller.text.isNotEmpty)
                IconButton(
                  icon: const Icon(LucideIcons.x, size: 16),
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                )
              else
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Icon(
                    showList ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                    size: 16,
                    color: AppColors.textSecondary,
                  ),
                ),
            ],
          ),
        ),
        if (showList)
          Container(
            margin: const EdgeInsets.only(top: 4),
            constraints: const BoxConstraints(maxHeight: 200),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.border),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: suggestions.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: Center(
                      child: Text(
                        isLoading ? 'Loading...' : 'No results found',
                        style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary),
                      ),
                    ),
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    itemCount: suggestions.length,
                    itemBuilder: (context, index) {
                      final item = suggestions[index] as Map<String, dynamic>;
                      return InkWell(
                        onTap: () => onSelect(item),
                        child: itemBuilder(item),
                      );
                    },
                  ),
          ),
      ],
    );
  }

  Widget _buildDeviceItem(Map<String, dynamic> device) {
    final deviceId = device['device_id'] as String? ?? '';
    final deviceType = device['device_type'] as String? ?? 'Unknown';
    final state = device['state'] as String? ?? '';
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.info.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(LucideIcons.cpu, size: 16, color: AppColors.info),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  deviceId,
                  style: GoogleFonts.robotoMono(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                ),
                Text(
                  '$deviceType • $state',
                  style: GoogleFonts.inter(fontSize: 11, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          const Icon(LucideIcons.chevronRight, size: 16, color: AppColors.textSecondary),
        ],
      ),
    );
  }

  Widget _buildOwnerItem(Map<String, dynamic> owner) {
    final name = owner['name'] as String? ?? 'Unknown';
    final email = owner['email'] as String? ?? '';
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.success.withOpacity(0.1),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Center(
              child: Text(
                name.isNotEmpty ? name[0].toUpperCase() : 'U',
                style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.success),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                ),
                Text(
                  email,
                  style: GoogleFonts.inter(fontSize: 11, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          const Icon(LucideIcons.chevronRight, size: 16, color: AppColors.textSecondary),
        ],
      ),
    );
  }
}

// Create Vehicle Dialog - Matches VehicleDialog from Vehicle page
class _CreateVehicleDialog extends StatefulWidget {
  final VoidCallback onCreated;

  const _CreateVehicleDialog({required this.onCreated});

  @override
  State<_CreateVehicleDialog> createState() => _CreateVehicleDialogState();
}

class _CreateVehicleDialogState extends State<_CreateVehicleDialog> {
  final _nameController = TextEditingController();
  final _vehicleNumberController = TextEditingController();
  String? _photoFile;
  
  // Device selection
  List<Map<String, dynamic>> _availableDevices = [];
  int? _selectedDeviceId;
  String? _selectedDeviceIdStr;
  bool _loadingDevices = true;

  // Driver selection
  List<Map<String, dynamic>> _availableDrivers = [];
  int? _selectedDriverId;
  bool _loadingDrivers = true;
  
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadDevices();
    _loadDrivers();
  }

  Future<void> _loadDevices() async {
    try {
      final response = await ApiClient.instance.get('/get-devices');
      
      if (response['success'] == true || response['data'] != null) {
        final List<dynamic> deviceList = response['data'] ?? [];
        
        setState(() {
          _availableDevices = deviceList.map((d) => {
            'id': d['id'] as int,
            'device_id': d['device_id'] as String? ?? '',
            'is_assigned': d['is_assigned'] == true,
          }).toList();
          _loadingDevices = false;
        });
      }
    } catch (e) {
      setState(() => _loadingDevices = false);
    }
  }

  Future<void> _loadDrivers() async {
    try {
      final response = await ApiClient.instance.get('/get-all-drivers');
      
      if (response['success'] == true || response['data'] != null) {
        final List<dynamic> driverList = response['data'] ?? [];
        
        setState(() {
          _availableDrivers = driverList.map((d) => {
            'id': d['id'] as int,
            'name': d['name'] as String? ?? '',
            'phone': d['phone'] as String? ?? '',
            'is_assigned': d['is_assigned'] == true,
          }).toList();
          _loadingDrivers = false;
        });
      }
    } catch (e) {
      setState(() => _loadingDrivers = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _vehicleNumberController.dispose();
    super.dispose();
  }

  Future<void> _scanDeviceBarcode() async {
    final result = await BarcodeScannerDialog.scan(
      context,
      title: 'Scan Device Barcode',
      subtitle: 'Scan the QR code on the device',
      validateWithBackend: true,
    );

    if (result != null && result.identifier != null) {
      // Find the device in the list by device_id string
      final device = _availableDevices.firstWhere(
        (d) => d['device_id'] == result.identifier,
        orElse: () => {'id': -1, 'device_id': ''},
      );

      if (device['id'] != -1) {
        setState(() {
          _selectedDeviceId = device['id'] as int;
          _selectedDeviceIdStr = device['device_id'] as String;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Device ${result.identifier} selected'),
              backgroundColor: AppColors.success,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Device ${result.identifier} not found in available devices'),
              backgroundColor: AppColors.error,
            ),
          );
        }
      }
    }
  }

  Future<void> _createVehicle() async {
    if (_selectedDeviceIdStr == null || _selectedDeviceIdStr!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a device'), backgroundColor: AppColors.error),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final data = {
        'device_id': _selectedDeviceIdStr,
        'plate_number': _vehicleNumberController.text,
        'vehicle_name': _nameController.text,
        'vehicle_image': _photoFile ?? '',
        'driver_id': _selectedDriverId,
      };

      final response = await ApiClient.instance.post('/installation/create-vehicle', data: data);

      if (response['success'] == true) {
        widget.onCreated();
        if (mounted) Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Vehicle created successfully'), backgroundColor: AppColors.success),
        );
      } else {
        throw Exception(response['error'] ?? 'Failed to create vehicle');
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: AppColors.error),
      );
    }

    if (mounted) setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 500,
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Adding New Vehicle',
                  style: GoogleFonts.inter(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                InkWell(
                  onTap: () => Navigator.of(context).pop(),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(
                      Icons.close,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _buildTextField(
              controller: _nameController,
              hint: 'Vehicle Name',
            ),
            const SizedBox(height: 16),
            _buildTextField(
              controller: _vehicleNumberController,
              hint: 'Vehicle Number',
            ),
            const SizedBox(height: 16),
            // Device Selection Dropdown with Scan option
            Row(
              children: [
                Text(
                  'Assign Device',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(width: 8),
                if (_loadingDevices)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                const Spacer(),
                // Scan button
                InkWell(
                  onTap: _scanDeviceBarcode,
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.primary.withOpacity(0.3)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(LucideIcons.scan, size: 14, color: AppColors.primary),
                        const SizedBox(width: 6),
                        Text(
                          'Scan',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _buildDeviceDropdown(),
            const SizedBox(height: 16),
            // Driver Selection Dropdown
            Row(
              children: [
                Text(
                  'Assign Driver',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(width: 8),
                if (_loadingDrivers)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            _buildDriverDropdown(),
            const SizedBox(height: 16),
            Row(
              children: [
                Text(
                  'Vehicle Photo',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ImageUploadWidget(
              initialImageUrl: _photoFile,
              uploadType: UploadType.vehicle,
              onImageUploaded: (imageUrl) {
                setState(() {
                  _photoFile = imageUrl;
                });
              },
              height: 120,
              width: double.infinity,
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _createVehicle,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: _isLoading
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(
                        'Add Vehicle',
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
  }) {
    return Container(
      height: 48,
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: TextField(
        controller: controller,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: GoogleFonts.inter(
            fontSize: 14,
            color: AppColors.textSecondary,
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        ),
        style: GoogleFonts.inter(
          fontSize: 14,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }

  Widget _buildDeviceDropdown() {
    if (_loadingDevices) {
      return Container(
        height: 48,
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(8),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        alignment: Alignment.centerLeft,
        child: Text(
          'Loading devices...',
          style: GoogleFonts.inter(
            fontSize: 14,
            color: AppColors.textSecondary,
          ),
        ),
      );
    }
    
    return Container(
      height: 48,
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int?>(
          value: _selectedDeviceId,
          isExpanded: true,
          hint: Text(
            'Select a device',
            style: GoogleFonts.inter(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
          icon: const Icon(LucideIcons.chevronDown, size: 18),
          items: [
            DropdownMenuItem<int?>(
              value: null,
              child: Text(
                'No device',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            ..._availableDevices.map((device) {
              final isAvailable = device['is_assigned'] != true;
              
              return DropdownMenuItem<int?>(
                value: device['id'] as int,
                enabled: isAvailable,
                child: Row(
                  children: [
                    Icon(
                      LucideIcons.cpu,
                      size: 16,
                      color: isAvailable ? AppColors.primary : AppColors.textSecondary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        device['device_id'] as String,
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          color: isAvailable ? AppColors.textPrimary : AppColors.textSecondary,
                        ),
                      ),
                    ),
                    if (!isAvailable)
                      Text(
                        '(In use)',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
              );
            }),
          ],
          onChanged: (value) {
            setState(() {
              _selectedDeviceId = value;
              if (value != null) {
                final device = _availableDevices.firstWhere((d) => d['id'] == value);
                _selectedDeviceIdStr = device['device_id'] as String;
              } else {
                _selectedDeviceIdStr = null;
              }
            });
          },
        ),
      ),
    );
  }

  Widget _buildDriverDropdown() {
    if (_loadingDrivers) {
      return Container(
        height: 48,
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(8),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        alignment: Alignment.centerLeft,
        child: Text(
          'Loading drivers...',
          style: GoogleFonts.inter(
            fontSize: 14,
            color: AppColors.textSecondary,
          ),
        ),
      );
    }
    
    return Container(
      height: 48,
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int?>(
          value: _selectedDriverId,
          isExpanded: true,
          hint: Text(
            'Select a driver (optional)',
            style: GoogleFonts.inter(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
          icon: const Icon(LucideIcons.chevronDown, size: 18),
          items: [
            DropdownMenuItem<int?>(
              value: null,
              child: Text(
                'No driver',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            ..._availableDrivers.map((driver) {
              final isAvailable = driver['is_assigned'] != true;
              
              return DropdownMenuItem<int?>(
                value: driver['id'] as int,
                enabled: isAvailable,
                child: Row(
                  children: [
                    Icon(
                      LucideIcons.user,
                      size: 16,
                      color: isAvailable ? AppColors.primary : AppColors.textSecondary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        driver['name'] as String,
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          color: isAvailable ? AppColors.textPrimary : AppColors.textSecondary,
                        ),
                      ),
                    ),
                    Text(
                      driver['phone'] as String,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (!isAvailable)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Text(
                          '(In use)',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                  ],
                ),
              );
            }),
          ],
          onChanged: (value) {
            setState(() => _selectedDriverId = value);
          },
        ),
      ),
    );
  }
}

// Schedule Installation Dialog
class _ScheduleInstallationDialog extends StatefulWidget {
  final int installationId;
  final String? currentLocation;
  final DateTime? currentScheduledAt;
  final VoidCallback onScheduled;

  const _ScheduleInstallationDialog({
    required this.installationId,
    this.currentLocation,
    this.currentScheduledAt,
    required this.onScheduled,
  });

  @override
  State<_ScheduleInstallationDialog> createState() => _ScheduleInstallationDialogState();
}

class _ScheduleInstallationDialogState extends State<_ScheduleInstallationDialog> {
  final _locationController = TextEditingController();
  final _notesController = TextEditingController();
  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;
  int? _selectedInstallerId;
  List<Map<String, dynamic>> _installers = [];
  bool _loadingInstallers = true;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _locationController.text = widget.currentLocation ?? '';
    if (widget.currentScheduledAt != null) {
      _selectedDate = widget.currentScheduledAt;
      _selectedTime = TimeOfDay.fromDateTime(widget.currentScheduledAt!);
    }
    _loadInstallers();
  }

  Future<void> _loadInstallers() async {
    try {
      final response = await ApiClient.instance.get('/installation/installers');
      if (response['success'] == true) {
        setState(() {
          _installers = List<Map<String, dynamic>>.from(response['data'] ?? []);
          _loadingInstallers = false;
        });
      }
    } catch (e) {
      setState(() => _loadingInstallers = false);
    }
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _selectTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime ?? TimeOfDay.now(),
    );
    if (picked != null) {
      setState(() => _selectedTime = picked);
    }
  }

  Future<void> _scheduleInstallation() async {
    if (_selectedDate == null || _selectedTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select date and time'), backgroundColor: AppColors.error),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final scheduledAt = DateTime(
        _selectedDate!.year,
        _selectedDate!.month,
        _selectedDate!.day,
        _selectedTime!.hour,
        _selectedTime!.minute,
      );

      final data = {
        'scheduled_at': scheduledAt.toIso8601String(),
        'location': _locationController.text,
        'notes': _notesController.text,
      };
      
      if (_selectedInstallerId != null) {
        data['installer_id'] = _selectedInstallerId.toString();
      }

      final response = await ApiClient.instance.put(
        '/installation/${widget.installationId}/schedule',
        data: data,
      );

      if (response['success'] == true) {
        widget.onScheduled();
        if (mounted) Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Installation scheduled successfully'), backgroundColor: AppColors.success),
        );
      } else {
        throw Exception(response['error'] ?? 'Failed to schedule installation');
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: AppColors.error),
      );
    }

    if (mounted) setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 500,
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Schedule Installation',
                  style: GoogleFonts.inter(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                InkWell(
                  onTap: () => Navigator.of(context).pop(),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(Icons.close, color: Colors.white, size: 18),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            
            // Date Selection
            Text(
              'Date *',
              style: GoogleFonts.inter(fontSize: 14, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 8),
            InkWell(
              onTap: _selectDate,
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.border),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(LucideIcons.calendar, size: 18, color: AppColors.textSecondary),
                    const SizedBox(width: 12),
                    Text(
                      _selectedDate != null
                          ? '${_selectedDate!.day}/${_selectedDate!.month}/${_selectedDate!.year}'
                          : 'Select date',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: _selectedDate != null ? AppColors.textPrimary : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            
            // Time Selection
            Text(
              'Time *',
              style: GoogleFonts.inter(fontSize: 14, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 8),
            InkWell(
              onTap: _selectTime,
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.border),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(LucideIcons.clock, size: 18, color: AppColors.textSecondary),
                    const SizedBox(width: 12),
                    Text(
                      _selectedTime != null
                          ? _selectedTime!.format(context)
                          : 'Select time',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: _selectedTime != null ? AppColors.textPrimary : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            
            // Location
            Text(
              'Location',
              style: GoogleFonts.inter(fontSize: 14, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 8),
            Container(
              height: 48,
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.border),
                borderRadius: BorderRadius.circular(8),
              ),
              child: TextField(
                controller: _locationController,
                decoration: InputDecoration(
                  hintText: 'Enter installation location/address',
                  hintStyle: GoogleFonts.inter(fontSize: 14, color: AppColors.textSecondary),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  prefixIcon: const Icon(LucideIcons.mapPin, size: 18),
                ),
                style: GoogleFonts.inter(fontSize: 14, color: AppColors.textPrimary),
              ),
            ),
            const SizedBox(height: 16),
            
            // Installer Selection
            Row(
              children: [
                Text(
                  'Assign Installer',
                  style: GoogleFonts.inter(fontSize: 14, color: AppColors.textSecondary),
                ),
                const SizedBox(width: 8),
                if (_loadingInstallers)
                  const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              height: 48,
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.border),
                borderRadius: BorderRadius.circular(8),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _loadingInstallers
                  ? Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Loading installers...', style: GoogleFonts.inter(fontSize: 14, color: AppColors.textSecondary)),
                    )
                  : DropdownButtonHideUnderline(
                      child: DropdownButton<int?>(
                        value: _selectedInstallerId,
                        isExpanded: true,
                        hint: Text('Select installer (optional)', style: GoogleFonts.inter(fontSize: 14, color: AppColors.textSecondary)),
                        icon: const Icon(LucideIcons.chevronDown, size: 18),
                        items: [
                          DropdownMenuItem<int?>(
                            value: null,
                            child: Text('Keep current installer', style: GoogleFonts.inter(fontSize: 14, color: AppColors.textSecondary)),
                          ),
                          ..._installers.map((installer) => DropdownMenuItem<int?>(
                            value: installer['id'] as int,
                            child: Row(
                              children: [
                                const Icon(LucideIcons.user, size: 16, color: AppColors.primary),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    installer['name'] as String? ?? 'Unknown',
                                    style: GoogleFonts.inter(fontSize: 14, color: AppColors.textPrimary),
                                  ),
                                ),
                                Text(
                                  installer['email'] as String? ?? '',
                                  style: GoogleFonts.inter(fontSize: 12, color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                          )),
                        ],
                        onChanged: (value) => setState(() => _selectedInstallerId = value),
                      ),
                    ),
            ),
            const SizedBox(height: 16),
            
            // Notes
            Text(
              'Notes',
              style: GoogleFonts.inter(fontSize: 14, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.border),
                borderRadius: BorderRadius.circular(8),
              ),
              child: TextField(
                controller: _notesController,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: 'Additional notes...',
                  hintStyle: GoogleFonts.inter(fontSize: 14, color: AppColors.textSecondary),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.all(16),
                ),
                style: GoogleFonts.inter(fontSize: 14, color: AppColors.textPrimary),
              ),
            ),
            const SizedBox(height: 24),
            
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _scheduleInstallation,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: _isLoading
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text('Schedule Installation', style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w500)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Verify Data Dialog
class _VerifyDataDialog extends StatefulWidget {
  final VoidCallback onVerified;

  const _VerifyDataDialog({required this.onVerified});

  @override
  State<_VerifyDataDialog> createState() => _VerifyDataDialogState();
}

class _VerifyDataDialogState extends State<_VerifyDataDialog> {
  final _installationIdController = TextEditingController();
  bool _isLoading = false;
  bool? _dataReceived;

  Future<void> _verifyData() async {
    if (_installationIdController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Installation ID is required'), backgroundColor: AppColors.error),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final response = await ApiClient.instance.get('/installation/verify-data/${_installationIdController.text}');

      if (response['success'] == true) {
        setState(() {
          _dataReceived = response['data_received'] == true;
        });
        widget.onVerified();
      } else {
        throw Exception(response['error'] ?? 'Failed to verify data');
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: AppColors.error),
      );
    }

    if (mounted) setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: 400,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Verify Device Data',
              style: GoogleFonts.inter(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _installationIdController,
              decoration: const InputDecoration(
                labelText: 'Installation ID',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
            ),
            if (_dataReceived != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: (_dataReceived! ? AppColors.success : AppColors.error).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      _dataReceived! ? LucideIcons.checkCircle : LucideIcons.xCircle,
                      color: _dataReceived! ? AppColors.success : AppColors.error,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      _dataReceived! ? 'Data is being received!' : 'No data received',
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.w600,
                        color: _dataReceived! ? AppColors.success : AppColors.error,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Close'),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  onPressed: _isLoading ? null : _verifyData,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  child: _isLoading
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Verify'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
