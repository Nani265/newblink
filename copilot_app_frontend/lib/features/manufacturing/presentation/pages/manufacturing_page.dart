import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:barcode_widget/barcode_widget.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../../core/utils/pdf_download_web.dart' if (dart.library.io) '../../../../core/utils/pdf_download_stub.dart' as pdf_download;

import '../../../../core/theme/app_colors.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/widgets/barcode_scanner_dialog.dart';
import '../../../../core/widgets/secure_qr_code.dart';
import '../../../../core/services/secure_barcode_service.dart';
import '../../../auth/presentation/bloc/auth_cubit.dart';
import '../../../auth/presentation/bloc/auth_state.dart';

class ManufacturingPage extends StatefulWidget {
  const ManufacturingPage({super.key});

  @override
  State<ManufacturingPage> createState() => _ManufacturingPageState();
}

class _ManufacturingPageState extends State<ManufacturingPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoading = true;
  Map<String, dynamic> _stats = {};
  List<dynamic> _batches = [];
  List<dynamic> _inventory = [];
  
  // Batches pagination
  int _batchesPage = 1;
  int _batchesTotal = 0;
  bool _batchesLoading = false;
  bool _batchesHasMore = true;
  final int _batchesLimit = 20;
  final ScrollController _batchesScrollController = ScrollController();
  
  // Inventory pagination
  int _inventoryPage = 1;
  int _inventoryTotal = 0;
  bool _inventoryLoading = false;
  bool _inventoryHasMore = true;
  final int _inventoryLimit = 20;
  final ScrollController _inventoryScrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _batchesScrollController.addListener(_onBatchesScroll);
    _inventoryScrollController.addListener(_onInventoryScroll);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _batchesScrollController.dispose();
    _inventoryScrollController.dispose();
    super.dispose();
  }
  
  void _onBatchesScroll() {
    if (_batchesScrollController.position.pixels >= 
        _batchesScrollController.position.maxScrollExtent - 200) {
      _loadMoreBatches();
    }
  }
  
  void _onInventoryScroll() {
    if (_inventoryScrollController.position.pixels >= 
        _inventoryScrollController.position.maxScrollExtent - 200) {
      _loadMoreInventory();
    }
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);

    try {
      // Load inventory stats
      final statsResponse = await ApiClient.instance.get('/inventory/stats');
      if (statsResponse['success'] == true) {
        final data = statsResponse['data'] ?? {};
        // Map API response to our expected format
        _stats = {
          'total_manufactured': (data['total_manufactured'] ?? 0) + (data['total_qc_failed'] ?? 0),
          'qc_passed': data['total_manufactured'] ?? 0,
          'qc_failed': data['total_qc_failed'] ?? 0,
          'ready_to_ship': data['total_ready_to_ship'] ?? 0,
          'linked': data['total_linked'] ?? 0,
          'installed': data['total_installed'] ?? 0,
        };
      }

      // Load batches (first page)
      _batchesPage = 1;
      _batches = [];
      _batchesHasMore = true;
      await _loadBatchesPage();

      // Load inventory (first page)
      _inventoryPage = 1;
      _inventory = [];
      _inventoryHasMore = true;
      await _loadInventoryPage();
    } catch (e) {
      debugPrint('Error loading manufacturing data: $e');
      // Show error to user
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
  
  Future<void> _loadBatchesPage() async {
    if (_batchesLoading || !_batchesHasMore) return;
    
    setState(() => _batchesLoading = true);
    
    try {
      final response = await ApiClient.instance.get(
        '/manufacturing/batches',
        queryParameters: {
          'page': _batchesPage.toString(),
          'limit': _batchesLimit.toString(),
        },
      );
      
      if (response['success'] == true) {
        final newItems = response['data'] as List<dynamic>? ?? [];
        _batchesTotal = response['total'] as int? ?? 0;
        
        setState(() {
          _batches.addAll(newItems);
          _batchesHasMore = newItems.length >= _batchesLimit;
          _batchesLoading = false;
        });
      } else {
        setState(() => _batchesLoading = false);
      }
    } catch (e) {
      debugPrint('Error loading batches: $e');
      setState(() => _batchesLoading = false);
    }
  }
  
  Future<void> _loadMoreBatches() async {
    if (_batchesLoading || !_batchesHasMore) return;
    _batchesPage++;
    await _loadBatchesPage();
  }
  
  Future<void> _refreshBatches() async {
    _batchesPage = 1;
    _batches = [];
    _batchesHasMore = true;
    await _loadBatchesPage();
  }
  
  Future<void> _loadInventoryPage() async {
    if (_inventoryLoading || !_inventoryHasMore) return;
    
    setState(() => _inventoryLoading = true);
    
    try {
      final response = await ApiClient.instance.get(
        '/inventory',
        queryParameters: {
          'page': _inventoryPage.toString(),
          'limit': _inventoryLimit.toString(),
        },
      );
      
      if (response['success'] == true) {
        final newItems = response['data'] as List<dynamic>? ?? [];
        _inventoryTotal = response['total'] as int? ?? 0;
        
        setState(() {
          _inventory.addAll(newItems);
          _inventoryHasMore = newItems.length >= _inventoryLimit;
          _inventoryLoading = false;
        });
      } else {
        setState(() => _inventoryLoading = false);
      }
    } catch (e) {
      debugPrint('Error loading inventory: $e');
      setState(() => _inventoryLoading = false);
    }
  }
  
  Future<void> _loadMoreInventory() async {
    if (_inventoryLoading || !_inventoryHasMore) return;
    _inventoryPage++;
    await _loadInventoryPage();
  }
  
  Future<void> _refreshInventory() async {
    _inventoryPage = 1;
    _inventory = [];
    _inventoryHasMore = true;
    await _loadInventoryPage();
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
                    _buildBatchesTab(),
                    _buildInventoryTab(),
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
                'Manufacturing',
                style: GoogleFonts.inter(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Manage batches, inventory, and quality control',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          ElevatedButton.icon(
            onPressed: _showCreateBatchDialog,
            icon: const Icon(LucideIcons.plus, size: 18),
            label: const Text('Create Batch'),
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
          Tab(text: 'Batches'),
          Tab(text: 'Inventory'),
        ],
      ),
    );
  }

  Widget _buildDashboardTab() {
    final totalManufactured = _stats['total_manufactured'] ?? 0;
    final qcPassed = _stats['qc_passed'] ?? 0;
    final qcFailed = _stats['qc_failed'] ?? 0;
    final readyToShip = _stats['ready_to_ship'] ?? 0;
    final linked = _stats['linked'] ?? 0;
    final installed = _stats['installed'] ?? 0;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Overview Section
          _buildOverviewSection(totalManufactured, qcPassed, qcFailed),
          const SizedBox(height: 24),
          // Stats Grid
          _buildStatsGrid(readyToShip, linked, installed),
          const SizedBox(height: 32),
          // Quick Actions
          _buildQuickActions(),
          const SizedBox(height: 32),
          // Recent Activity
          _buildRecentActivity(),
        ],
      ),
    );
  }

  Widget _buildOverviewSection(int total, int passed, int failed) {
    final passRate = total > 0 ? (passed / total * 100).toStringAsFixed(1) : '0.0';
    
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.primary,
            AppColors.primary.withValues(alpha: 0.8),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Production Overview',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Colors.white.withValues(alpha: 0.8),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '$total',
                      style: GoogleFonts.inter(
                        fontSize: 48,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        'Total Units',
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          color: Colors.white.withValues(alpha: 0.8),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _buildMiniStat('QC Pass Rate', '$passRate%', LucideIcons.trendingUp),
                    const SizedBox(width: 32),
                    _buildMiniStat('Passed', '$passed', LucideIcons.checkCircle),
                    const SizedBox(width: 32),
                    _buildMiniStat('Failed', '$failed', LucideIcons.xCircle),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 24),
          // Progress Ring
          SizedBox(
            width: 120,
            height: 120,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 120,
                  height: 120,
                  child: CircularProgressIndicator(
                    value: total > 0 ? passed / total : 0,
                    strokeWidth: 12,
                    backgroundColor: Colors.white.withValues(alpha: 0.2),
                    valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$passRate%',
                      style: GoogleFonts.inter(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      'Pass Rate',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: Colors.white.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniStat(String label, String value, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.white.withValues(alpha: 0.8)),
        const SizedBox(width: 6),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 11,
                color: Colors.white.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStatsGrid(int readyToShip, int linked, int installed) {
    return Row(
      children: [
        Expanded(
          child: _StatCard(
            title: 'Ready to Ship',
            value: '$readyToShip',
            icon: LucideIcons.truck,
            color: AppColors.warning,
            trend: '+12%',
            trendUp: true,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _StatCard(
            title: 'Linked Devices',
            value: '$linked',
            icon: LucideIcons.link,
            color: const Color(0xFF9C27B0),
            trend: '+5%',
            trendUp: true,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _StatCard(
            title: 'Installed',
            value: '$installed',
            icon: LucideIcons.checkCheck,
            color: const Color(0xFF00BCD4),
            trend: '+8%',
            trendUp: true,
          ),
        ),
      ],
    );
  }

  Widget _buildRecentActivity() {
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
              Text(
                'Recent Batches',
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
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
          if (_batches.isEmpty)
            Container(
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: Column(
                  children: [
                    Icon(LucideIcons.package, size: 40, color: AppColors.textSecondary.withValues(alpha: 0.5)),
                    const SizedBox(height: 12),
                    Text(
                      'No batches yet',
                      style: GoogleFonts.inter(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            )
          else
            ...(_batches.take(3).map((batch) => _BatchCard(batch: batch)).toList()),
        ],
      ),
    );
  }

  Widget _buildStatsGridOld() {
    return GridView.count(
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 16,
      crossAxisSpacing: 16,
      childAspectRatio: 1.8,
      children: [
        _StatCard(
          title: 'Total Manufactured',
          value: '${_stats['total_manufactured'] ?? 0}',
          icon: LucideIcons.factory,
          color: AppColors.info,
        ),
        _StatCard(
          title: 'QC Passed',
          value: '${_stats['qc_passed'] ?? 0}',
          icon: LucideIcons.checkCircle,
          color: AppColors.success,
        ),
        _StatCard(
          title: 'QC Failed',
          value: '${_stats['qc_failed'] ?? 0}',
          icon: LucideIcons.xCircle,
          color: AppColors.error,
        ),
        _StatCard(
          title: 'Ready to Ship',
          value: '${_stats['ready_to_ship'] ?? 0}',
          icon: LucideIcons.truck,
          color: AppColors.warning,
        ),
        _StatCard(
          title: 'Linked Devices',
          value: '${_stats['linked'] ?? 0}',
          icon: LucideIcons.link,
          color: const Color(0xFF9C27B0),
        ),
        _StatCard(
          title: 'Installed',
          value: '${_stats['installed'] ?? 0}',
          icon: LucideIcons.checkCheck,
          color: const Color(0xFF00BCD4),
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
              title: 'Create Batch',
              subtitle: 'Add new manufacturing batch',
              icon: LucideIcons.packagePlus,
              onTap: _showCreateBatchDialog,
            ),
            _QuickActionCard(
              title: 'Link Device',
              subtitle: 'Link manufacturing ID to device',
              icon: LucideIcons.scanLine,
              onTap: _showLinkDeviceDialog,
            ),
            // _QuickActionCard(
            //   title: 'Final QC',
            //   subtitle: 'Perform final quality check',
            //   icon: LucideIcons.clipboardCheck,
            //   onTap: _showFinalQCDialog,
            // ),
          ],
        ),
      ],
    );
  }

  Widget _buildBatchesTab() {
    if (_batches.isEmpty && !_batchesLoading) {
      return _buildEmptyState(
        icon: LucideIcons.package,
        title: 'No batches yet',
        subtitle: 'Create your first manufacturing batch to get started',
        actionLabel: 'Create Batch',
        onAction: _showCreateBatchDialog,
      );
    }

    return RefreshIndicator(
      onRefresh: _refreshBatches,
      child: Column(
        children: [
          // Header with count
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
            child: Row(
              children: [
                Text(
                  'Total: $_batchesTotal batches',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                  ),
                ),
                const Spacer(),
                if (_batchesLoading && _batches.isNotEmpty)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
          ),
          // List
          Expanded(
            child: ListView.builder(
              controller: _batchesScrollController,
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              itemCount: _batches.length + (_batchesHasMore ? 1 : 0),
              itemBuilder: (context, index) {
                if (index >= _batches.length) {
                  // Loading indicator at bottom
                  return const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final batch = _batches[index];
                return _BatchCard(batch: batch);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInventoryTab() {
    if (_inventory.isEmpty && !_inventoryLoading) {
      return _buildEmptyState(
        icon: LucideIcons.boxes,
        title: 'No inventory items',
        subtitle: 'Items will appear here after manufacturing',
        actionLabel: 'Create Batch',
        onAction: _showCreateBatchDialog,
      );
    }

    return RefreshIndicator(
      onRefresh: _refreshInventory,
      child: Column(
        children: [
          // Header with count
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
            child: Row(
              children: [
                Text(
                  'Total: $_inventoryTotal items',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                  ),
                ),
                const Spacer(),
                if (_inventoryLoading && _inventory.isNotEmpty)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
          ),
          // List
          Expanded(
            child: ListView.builder(
              controller: _inventoryScrollController,
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              itemCount: _inventory.length + (_inventoryHasMore ? 1 : 0),
              itemBuilder: (context, index) {
                if (index >= _inventory.length) {
                  // Loading indicator at bottom
                  return const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final item = _inventory[index];
                return _InventoryCard(item: item);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
    required String actionLabel,
    required VoidCallback onAction,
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
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: onAction,
            icon: const Icon(LucideIcons.plus, size: 18),
            label: Text(actionLabel),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showCreateBatchDialog() {
    showDialog(
      context: context,
      builder: (context) => _CreateBatchDialog(
        onCreated: () {
          _loadData();
        },
      ),
    );
  }

  void _showLinkDeviceDialog() {
    showDialog(
      context: context,
      builder: (context) => _LinkDeviceDialog(
        onLinked: () {
          _loadData();
        },
      ),
    );
  }

  void _showFinalQCDialog() {
    showDialog(
      context: context,
      builder: (context) => _FinalQCDialog(
        onCompleted: () {
          _loadData();
        },
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final String? trend;
  final bool? trendUp;

  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    this.trend,
    this.trendUp,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              if (trend != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: (trendUp == true ? AppColors.success : AppColors.error).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        trendUp == true ? LucideIcons.trendingUp : LucideIcons.trendingDown,
                        size: 12,
                        color: trendUp == true ? AppColors.success : AppColors.error,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        trend!,
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: trendUp == true ? AppColors.success : AppColors.error,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            value,
            style: GoogleFonts.inter(
              fontSize: 32,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w500,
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
                    const SizedBox(height: 2),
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

class _BatchCard extends StatelessWidget {
  final Map<String, dynamic> batch;

  const _BatchCard({required this.batch});

  void _showBarcodes(BuildContext context) async {
    final batchId = batch['batch_id'] ?? '';
    if (batchId.isEmpty) return;

    try {
      final response = await ApiClient.instance.get('/manufacturing/batch-barcodes/$batchId');
      if (response['success'] == true) {
        final barcodes = response['data'] as List<dynamic>? ?? [];
        final manufacturingIds = barcodes.map((b) => b['manufacturing_id'] as String).toList();
        
        if (context.mounted) {
          showDialog(
            context: context,
            builder: (context) => _BarcodeDialog(
              batchId: batchId,
              manufacturingIds: manufacturingIds,
              manufacturerName: batch['manufacturer_name'] ?? '',
              manufacturedAt: DateTime.tryParse(batch['manufactured_at'] ?? '') ?? DateTime.now(),
            ),
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading barcodes: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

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
              color: AppColors.info.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(LucideIcons.package, color: AppColors.info, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  batch['batch_id'] ?? 'Unknown Batch',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Manufacturer: ${batch['manufacturer_name'] ?? 'N/A'}',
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
              Row(
                children: [
                  Text(
                    'Qty: ${batch['quantity'] ?? 0}',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  IconButton(
                    onPressed: () => _showBarcodes(context),
                    icon: const Icon(LucideIcons.scanLine, size: 20),
                    tooltip: 'View Barcodes',
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.primary.withOpacity(0.1),
                      foregroundColor: AppColors.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  _StatusBadge(
                    label: 'Passed: ${batch['qc_passed_count'] ?? 0}',
                    color: AppColors.success,
                  ),
                  const SizedBox(width: 8),
                  _StatusBadge(
                    label: 'Failed: ${batch['qc_failed_count'] ?? 0}',
                    color: AppColors.error,
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InventoryCard extends StatelessWidget {
  final Map<String, dynamic> item;

  const _InventoryCard({required this.item});

  Color _getStatusColor(String? status) {
    switch (status) {
      case 'manufactured':
        return AppColors.info;
      case 'linked':
        return const Color(0xFF9C27B0);
      case 'ready_to_ship':
        return AppColors.warning;
      case 'installed':
        return AppColors.success;
      default:
        return AppColors.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = item['status'] as String?;
    final statusColor = _getStatusColor(status);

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
              color: statusColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(LucideIcons.cpu, color: statusColor, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item['manufacturing_id'] ?? 'Unknown',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Device: ${item['device_id'] ?? 'Not linked'}',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Row(
            children: [
              if (item['device_id'] != null && item['device_id'].toString().isNotEmpty)
                IconButton(
                  onPressed: () => _showCombinedQrCode(context),
                  icon: const Icon(LucideIcons.qrCode, size: 20),
                  tooltip: 'Show QR Code',
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.primary.withOpacity(0.1),
                    foregroundColor: AppColors.primary,
                  ),
                ),
              const SizedBox(width: 8),
              _StatusBadge(
                label: (status ?? 'unknown').replaceAll('_', ' ').toUpperCase(),
                color: statusColor,
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showCombinedQrCode(BuildContext context) {
    final manufacturingId = item['manufacturing_id'] as String? ?? '';
    final deviceId = item['device_id'] as String? ?? '';
    
    if (manufacturingId.isEmpty || deviceId.isEmpty) return;
    
    showDialog(
      context: context,
      builder: (context) => _CombinedQrDialog(
        manufacturingId: manufacturingId,
        deviceId: deviceId,
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _StatusBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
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
}

// Dialog for displaying combined QR code with both device ID and manufacturing ID
class _CombinedQrDialog extends StatelessWidget {
  final String manufacturingId;
  final String deviceId;

  const _CombinedQrDialog({
    required this.manufacturingId,
    required this.deviceId,
  });

  @override
  Widget build(BuildContext context) {
    // Create combined data for QR code - JSON format for easy parsing
    final combinedData = jsonEncode({
      'type': 'combined',
      'manufacturing_id': manufacturingId,
      'device_id': deviceId,
    });

    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 400,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(LucideIcons.qrCode, color: AppColors.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Device QR Code',
                        style: GoogleFonts.inter(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        'Scan to verify device & manufacturing ID',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(LucideIcons.x),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // QR Code
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: BarcodeWidget(
                barcode: Barcode.qrCode(),
                data: combinedData,
                width: 200,
                height: 200,
                color: AppColors.primary,
              ),
            ),

            const SizedBox(height: 20),

            // Device ID display
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(LucideIcons.cpu, size: 16, color: AppColors.textSecondary),
                      const SizedBox(width: 8),
                      Text(
                        'Device ID:',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          deviceId,
                          style: GoogleFonts.robotoMono(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(LucideIcons.factory, size: 16, color: AppColors.textSecondary),
                      const SizedBox(width: 8),
                      Text(
                        'MFG ID:',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          manufacturingId,
                          style: GoogleFonts.robotoMono(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Info notice
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  LucideIcons.info,
                  size: 12,
                  color: AppColors.textSecondary.withOpacity(0.7),
                ),
                const SizedBox(width: 4),
                Text(
                  'Contains both Device ID and Manufacturing ID',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Download QR Code button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _downloadQrCode(context, combinedData, deviceId, manufacturingId),
                icon: const Icon(LucideIcons.download, size: 18),
                label: Text(
                  'Download QR Code',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _downloadQrCode(BuildContext context, String qrData, String deviceId, String manufacturingId) async {
    try {
      final pdf = pw.Document();

      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (pw.Context pdfContext) {
            return pw.Center(
              child: pw.Column(
                mainAxisAlignment: pw.MainAxisAlignment.center,
                children: [
                  pw.Text(
                    'Device QR Code',
                    style: pw.TextStyle(
                      fontSize: 24,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 20),
                  pw.BarcodeWidget(
                    barcode: pw.Barcode.qrCode(),
                    data: qrData,
                    width: 200,
                    height: 200,
                  ),
                  pw.SizedBox(height: 20),
                  pw.Container(
                    padding: const pw.EdgeInsets.all(16),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: PdfColors.grey300),
                      borderRadius: pw.BorderRadius.circular(8),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('Device ID: $deviceId', style: const pw.TextStyle(fontSize: 12)),
                        pw.SizedBox(height: 8),
                        pw.Text('MFG ID: $manufacturingId', style: const pw.TextStyle(fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      );

      final bytes = await pdf.save();
      final fileName = 'QR_${manufacturingId.replaceAll('-', '_')}.pdf';

      if (kIsWeb) {
        pdf_download.downloadPdf(bytes, fileName);
      } else {
        await Printing.sharePdf(bytes: bytes, filename: fileName);
      }

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('QR Code downloaded as $fileName'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      debugPrint('Error downloading QR code: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to download QR code: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }
}

// Dialog for creating a new batch
class _CreateBatchDialog extends StatefulWidget {
  final VoidCallback onCreated;

  const _CreateBatchDialog({required this.onCreated});

  @override
  State<_CreateBatchDialog> createState() => _CreateBatchDialogState();
}

class _CreateBatchDialogState extends State<_CreateBatchDialog> {
  final _formKey = GlobalKey<FormState>();
  final _quantityController = TextEditingController(text: '10');
  
  List<dynamic> _manufacturers = [];
  int? _selectedManufacturerId;
  String? _selectedManufacturerName;
  bool? _qcPassed; // null means not selected
  bool _isLoading = false;
  bool _isLoadingManufacturers = true;
  bool _isAdmin = false;

  @override
  void initState() {
    super.initState();
    _checkUserRoleAndLoadManufacturers();
  }

  Future<void> _checkUserRoleAndLoadManufacturers() async {
    // Check if user is admin
    final authState = context.read<AuthCubit>().state;
    if (authState is AuthAuthenticated) {
      _isAdmin = authState.user.isAdmin;
      
      if (_isAdmin) {
        // Admin can select from all manufacturers
        await _loadManufacturers();
      } else {
        // Non-admin (manufacturer) - auto-select their own account
        setState(() {
          _selectedManufacturerId = authState.user.id;
          _selectedManufacturerName = '${authState.user.name} ${authState.user.lastName}'.trim();
          if (_selectedManufacturerName!.isEmpty) {
            _selectedManufacturerName = authState.user.email;
          }
          _isLoadingManufacturers = false;
        });
      }
    } else {
      setState(() => _isLoadingManufacturers = false);
    }
  }

  Future<void> _loadManufacturers() async {
    try {
      final response = await ApiClient.instance.get('/get-manufacturers');
      if (response['success'] == true) {
        setState(() {
          _manufacturers = response['data'] ?? [];
          _isLoadingManufacturers = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading manufacturers: $e');
      setState(() => _isLoadingManufacturers = false);
    }
  }

  @override
  void dispose() {
    _quantityController.dispose();
    super.dispose();
  }

  Future<void> _createBatch() async {
    if (!_formKey.currentState!.validate()) return;
    
    if (_selectedManufacturerId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a manufacturer'), backgroundColor: AppColors.error),
      );
      return;
    }
    
    if (_qcPassed == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select QC status (Yes/No)'), backgroundColor: AppColors.error),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final response = await ApiClient.instance.post('/manufacturing/batch', data: {
        'quantity': int.parse(_quantityController.text),
        'manufacturer_name': _selectedManufacturerName,
        'qc_passed': _qcPassed,
      });

      if (response['success'] == true) {
        final manufacturingIds = List<String>.from(response['manufacturing_ids'] ?? []);
        final batch = response['batch'];
        
        widget.onCreated();
        if (mounted) Navigator.pop(context);
        
        // Show barcode dialog
        if (manufacturingIds.isNotEmpty && mounted) {
          showDialog(
            context: context,
            builder: (context) => _BarcodeDialog(
              batchId: batch['batch_id'] ?? '',
              manufacturingIds: manufacturingIds,
              manufacturerName: _selectedManufacturerName ?? '',
              manufacturedAt: DateTime.now(),
            ),
          );
        }
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Batch created with ${manufacturingIds.length} items'),
            backgroundColor: AppColors.success,
          ),
        );
      } else {
        throw Exception(response['error'] ?? 'Failed to create batch');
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
        width: 450,
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Create Manufacturing Batch',
                style: GoogleFonts.inter(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 24),
              
              // Manufacturer - Dropdown for admin, read-only display for manufacturer
              Text(
                'Manufacturer *',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              _isLoadingManufacturers
                  ? const Center(child: CircularProgressIndicator())
                  : _isAdmin
                      ? DropdownButtonFormField<int>(
                          value: _selectedManufacturerId,
                          decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                            hintText: 'Select Manufacturer',
                          ),
                          items: _manufacturers.map<DropdownMenuItem<int>>((m) {
                            return DropdownMenuItem<int>(
                              value: m['id'],
                              child: Text(m['name'] ?? m['email'] ?? 'Unknown'),
                            );
                          }).toList(),
                          onChanged: (value) {
                            final manufacturer = _manufacturers.firstWhere((m) => m['id'] == value);
                            setState(() {
                              _selectedManufacturerId = value;
                              _selectedManufacturerName = manufacturer['name'] ?? manufacturer['email'];
                            });
                          },
                          validator: (v) => v == null ? 'Required' : null,
                        )
                      : Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
                          decoration: BoxDecoration(
                            border: Border.all(color: AppColors.border),
                            borderRadius: BorderRadius.circular(4),
                            color: AppColors.surface,
                          ),
                          child: Text(
                            _selectedManufacturerName ?? 'Unknown',
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
              
              const SizedBox(height: 20),
              
              // Quantity
              TextFormField(
                controller: _quantityController,
                decoration: const InputDecoration(
                  labelText: 'Quantity *',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
                validator: (v) {
                  if (v?.isEmpty == true) return 'Required';
                  final qty = int.tryParse(v!);
                  if (qty == null || qty < 1) return 'Invalid quantity';
                  if (qty > 100) return 'Max 100 per batch';
                  return null;
                },
              ),
              
              const SizedBox(height: 20),
              
              // QC Passed - Yes/No Radio
              Text(
                'QC Passed *',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _qcPassed = true),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                        decoration: BoxDecoration(
                          color: _qcPassed == true ? AppColors.success.withOpacity(0.1) : AppColors.surface,
                          border: Border.all(
                            color: _qcPassed == true ? AppColors.success : AppColors.border,
                            width: _qcPassed == true ? 2 : 1,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              _qcPassed == true ? LucideIcons.checkCircle2 : LucideIcons.circle,
                              color: _qcPassed == true ? AppColors.success : AppColors.textSecondary,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Yes',
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: _qcPassed == true ? AppColors.success : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _qcPassed = false),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                        decoration: BoxDecoration(
                          color: _qcPassed == false ? AppColors.error.withOpacity(0.1) : AppColors.surface,
                          border: Border.all(
                            color: _qcPassed == false ? AppColors.error : AppColors.border,
                            width: _qcPassed == false ? 2 : 1,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              _qcPassed == false ? LucideIcons.xCircle : LucideIcons.circle,
                              color: _qcPassed == false ? AppColors.error : AppColors.textSecondary,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'No',
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: _qcPassed == false ? AppColors.error : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    onPressed: _isLoading ? null : _createBatch,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                    ),
                    child: _isLoading
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Text('Create'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Barcode Dialog for printing
class _BarcodeDialog extends StatefulWidget {
  final String batchId;
  final List<String> manufacturingIds;
  final String manufacturerName;
  final DateTime manufacturedAt;

  const _BarcodeDialog({
    required this.batchId,
    required this.manufacturingIds,
    required this.manufacturerName,
    required this.manufacturedAt,
  });

  @override
  State<_BarcodeDialog> createState() => _BarcodeDialogState();
}

class _BarcodeDialogState extends State<_BarcodeDialog> {
  bool _isGeneratingPdf = false;
  
  String get batchId => widget.batchId;
  List<String> get manufacturingIds => widget.manufacturingIds;
  String get manufacturerName => widget.manufacturerName;
  DateTime get manufacturedAt => widget.manufacturedAt;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: 800,
        height: 700,
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Manufacturing Barcodes',
                      style: GoogleFonts.inter(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Batch: $batchId • ${manufacturingIds.length} items',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    ElevatedButton.icon(
                      onPressed: _isGeneratingPdf ? null : () => _printBarcodesToPdf(context),
                      icon: _isGeneratingPdf 
                        ? const SizedBox(
                            width: 16, 
                            height: 16, 
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(LucideIcons.printer, size: 16),
                      label: Text(_isGeneratingPdf ? 'Generating...' : 'Print All (PDF)'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(LucideIcons.x),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.info.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.info.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  const Icon(LucideIcons.info, size: 16, color: AppColors.info),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Each barcode contains a unique Manufacturing ID. Scan to retrieve full manufacturing details.',
                      style: GoogleFonts.inter(fontSize: 12, color: AppColors.info),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: GridView.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  childAspectRatio: 0.85,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                ),
                itemCount: manufacturingIds.length,
                itemBuilder: (context, index) {
                  final mfgId = manufacturingIds[index];
                  return _BarcodeCard(
                    key: ValueKey('barcode_$mfgId'),
                    manufacturingId: mfgId,
                    manufacturerName: manufacturerName,
                    manufacturedAt: manufacturedAt,
                    index: index + 1,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _printBarcodesToPdf(BuildContext context) async {
    setState(() => _isGeneratingPdf = true);
    
    try {
      // Initialize secure barcode service
      await SecureBarcode.initialize();
      
      // Pre-generate encrypted tokens for all MFG IDs (1 year expiry = 525600 minutes)
      const expiryMinutes = 525600; // 1 year
      final Map<String, String> encryptedTokens = {};
      
      for (final mfgId in manufacturingIds) {
        encryptedTokens[mfgId] = SecureBarcode.createToken(
          type: 'mfg',
          identifier: mfgId,
          expiryMinutes: expiryMinutes,
          meta: {
            'batch_id': batchId,
            'manufacturer': manufacturerName,
            'printed_at': DateTime.now().toIso8601String(),
          },
        );
      }
      
      final pdf = pw.Document();
      
      // Create pages with 6 barcodes per page (2 columns x 3 rows)
      const barcodesPerPage = 6;
      final pageCount = (manufacturingIds.length / barcodesPerPage).ceil();
      
      for (int page = 0; page < pageCount; page++) {
        final startIndex = page * barcodesPerPage;
        final endIndex = (startIndex + barcodesPerPage).clamp(0, manufacturingIds.length);
        final pageItems = manufacturingIds.sublist(startIndex, endIndex);
        
        pdf.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4,
            margin: const pw.EdgeInsets.all(20),
            build: (pw.Context context) {
              return pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  // Header
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        'Manufacturing Barcodes - $batchId',
                        style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
                      ),
                      pw.Text(
                        'Page ${page + 1} of $pageCount',
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 8),
                  pw.Text(
                    'Manufacturer: $manufacturerName | Date: ${manufacturedAt.toString().split(' ')[0]}',
                    style: const pw.TextStyle(fontSize: 10),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Container(
                    padding: const pw.EdgeInsets.all(8),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.green50,
                      borderRadius: pw.BorderRadius.circular(4),
                    ),
                    child: pw.Row(
                      children: [
                        pw.Text('Secure: ', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.green800)),
                        pw.Expanded(
                          child: pw.Text(
                            'These QR codes are encrypted and valid for 1 year. Only your system can decode them.',
                            style: const pw.TextStyle(fontSize: 9, color: PdfColors.green800),
                          ),
                        ),
                      ],
                    ),
                  ),
                  pw.Divider(),
                  pw.SizedBox(height: 10),
                  // Barcodes grid - Encrypted QR codes
                  pw.Expanded(
                    child: pw.Wrap(
                      spacing: 20,
                      runSpacing: 20,
                      children: pageItems.map((mfgId) {
                        final token = encryptedTokens[mfgId]!;
                        return pw.Container(
                          width: 180,
                          padding: const pw.EdgeInsets.all(12),
                          decoration: pw.BoxDecoration(
                            border: pw.Border.all(width: 1),
                            borderRadius: pw.BorderRadius.circular(8),
                          ),
                          child: pw.Column(
                            children: [
                              // Encrypted QR Code
                              pw.BarcodeWidget(
                                barcode: pw.Barcode.qrCode(errorCorrectLevel: pw.BarcodeQRCorrectionLevel.medium),
                                data: token,
                                width: 100,
                                height: 100,
                              ),
                              pw.SizedBox(height: 8),
                              pw.Text(
                                mfgId,
                                style: pw.TextStyle(
                                  fontSize: 10,
                                  fontWeight: pw.FontWeight.bold,
                                ),
                                textAlign: pw.TextAlign.center,
                              ),
                              pw.SizedBox(height: 2),
                              pw.Text(
                                manufacturerName,
                                style: const pw.TextStyle(fontSize: 8),
                                textAlign: pw.TextAlign.center,
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              );
            },
          ),
        );
      }
      
      // Print or save PDF
      if (kIsWeb) {
        // On web, download the PDF directly
        final pdfBytes = await pdf.save();
        pdf_download.downloadPdf(pdfBytes, 'Barcodes_$batchId.pdf');
      } else {
        // On native platforms, use print dialog
        await Printing.layoutPdf(
          onLayout: (PdfPageFormat format) async => pdf.save(),
          name: 'Barcodes_$batchId.pdf',
        );
      }
    } catch (e) {
      debugPrint('PDF generation error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to generate PDF: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isGeneratingPdf = false);
      }
    }
  }
}

class _BarcodeCard extends StatelessWidget {
  final String manufacturingId;
  final String manufacturerName;
  final DateTime manufacturedAt;
  final int index;

  const _BarcodeCard({
    super.key,
    required this.manufacturingId,
    required this.manufacturerName,
    required this.manufacturedAt,
    required this.index,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Device number badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              'Device #$index',
              style: GoogleFonts.inter(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
          ),
          const SizedBox(height: 8),
          // Secure encrypted QR code
          KeyedSubtree(
            key: ValueKey('qr_$manufacturingId'),
            child: SecureQrCode.mfg(
              mfgId: manufacturingId,
              size: 90,
              showExpiry: false,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            manufacturingId,
            style: GoogleFonts.robotoMono(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 2),
          Text(
            manufacturerName,
            style: GoogleFonts.inter(
              fontSize: 9,
              color: AppColors.textSecondary,
            ),
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

// Dialog for linking device - Improved UX with streamlined scanning flow
class _LinkDeviceDialog extends StatefulWidget {
  final VoidCallback onLinked;

  const _LinkDeviceDialog({required this.onLinked});

  @override
  State<_LinkDeviceDialog> createState() => _LinkDeviceDialogState();
}

class _LinkDeviceDialogState extends State<_LinkDeviceDialog> with SingleTickerProviderStateMixin {
  final _manufacturingIdController = TextEditingController();
  final _deviceSearchController = TextEditingController();
  final _deviceSearchFocusNode = FocusNode();
  final _deviceListScrollController = ScrollController();
  
  String? _selectedDeviceId;
  List<dynamic> _deviceSuggestions = [];
  bool _isLoading = false;
  bool _isSearchingDevices = false;
  bool _isValidatingMfg = false;
  bool _mfgIdScanned = false;
  bool _mfgIdValid = false;
  String? _mfgValidationError;
  Map<String, dynamic>? _mfgRecordInfo;
  
  // Pagination state for device list
  int _devicePage = 1;
  bool _hasMoreDevices = true;
  bool _isLoadingMoreDevices = false;
  String _deviceSearchQuery = '';
  bool _showDeviceList = false;
  
  // Animation controller for success feedback
  late AnimationController _successAnimController;
  late Animation<double> _successAnim;

  @override
  void initState() {
    super.initState();
    _successAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _successAnim = CurvedAnimation(
      parent: _successAnimController,
      curve: Curves.easeOutBack,
    );
    
    // Setup scroll listener for infinite scroll
    _deviceListScrollController.addListener(_onDeviceListScroll);
    
    // Setup focus listener to show device list when focused
    _deviceSearchFocusNode.addListener(_onDeviceSearchFocusChange);
  }

  @override
  void dispose() {
    _manufacturingIdController.dispose();
    _deviceSearchController.dispose();
    _deviceSearchFocusNode.dispose();
    _deviceListScrollController.dispose();
    _successAnimController.dispose();
    super.dispose();
  }
  
  void _onDeviceListScroll() {
    if (_deviceListScrollController.position.pixels >= 
        _deviceListScrollController.position.maxScrollExtent - 100) {
      _loadMoreDevices();
    }
  }
  
  void _onDeviceSearchFocusChange() {
    if (_deviceSearchFocusNode.hasFocus && _mfgIdValid) {
      setState(() => _showDeviceList = true);
      if (_deviceSuggestions.isEmpty && _deviceSearchQuery.isEmpty) {
        _loadInitialDevices();
      }
    }
  }
  
  /// Load initial 10 devices when field is focused
  Future<void> _loadInitialDevices() async {
    setState(() {
      _devicePage = 1;
      _hasMoreDevices = true;
      _isSearchingDevices = true;
      _deviceSuggestions = [];
    });

    try {
      final response = await ApiClient.instance.get(
        '/search-unlinked-devices?page=1&limit=10'
      );
      if (response['success'] == true && mounted) {
        final devices = response['data'] as List? ?? [];
        setState(() {
          _deviceSuggestions = devices;
          _hasMoreDevices = devices.length >= 10;
        });
      }
    } catch (e) {
      debugPrint('Error loading initial devices: $e');
    }

    if (mounted) setState(() => _isSearchingDevices = false);
  }
  
  /// Load more devices for infinite scroll
  Future<void> _loadMoreDevices() async {
    if (_isLoadingMoreDevices || !_hasMoreDevices) return;
    
    setState(() => _isLoadingMoreDevices = true);
    
    try {
      final nextPage = _devicePage + 1;
      final queryParam = _deviceSearchQuery.isNotEmpty 
          ? '&q=${Uri.encodeComponent(_deviceSearchQuery)}' 
          : '';
      final response = await ApiClient.instance.get(
        '/search-unlinked-devices?page=$nextPage&limit=10$queryParam'
      );
      
      if (response['success'] == true && mounted) {
        final devices = response['data'] as List? ?? [];
        setState(() {
          _deviceSuggestions.addAll(devices);
          _devicePage = nextPage;
          _hasMoreDevices = devices.length >= 10;
        });
      }
    } catch (e) {
      debugPrint('Error loading more devices: $e');
    }
    
    if (mounted) setState(() => _isLoadingMoreDevices = false);
  }
  
  void _playSuccessAnimation() {
    _successAnimController.forward(from: 0);
  }

  /// Parse barcode and extract Manufacturing ID
  /// Supports formats: "MFG|MFG-xxx|name|date" or "MFG-xxx"
  String _parseMfgBarcode(String barcode) {
    final trimmed = barcode.trim();
    
    // Format: MFG|MFG-xxx|manufacturer|date
    if (trimmed.startsWith('MFG|')) {
      final parts = trimmed.split('|');
      if (parts.length >= 2 && parts[1].startsWith('MFG-')) {
        return parts[1];
      }
    }
    
    // Direct format: MFG-xxx
    if (trimmed.startsWith('MFG-')) {
      return trimmed;
    }
    
    return trimmed;
  }

  /// Validate Manufacturing ID with backend
  Future<void> _validateMfgId(String rawValue) async {
    final mfgId = _parseMfgBarcode(rawValue);
    
    if (mfgId.isEmpty || !mfgId.startsWith('MFG-')) {
      setState(() {
        _mfgIdScanned = false;
        _mfgIdValid = false;
        _mfgValidationError = null;
        _mfgRecordInfo = null;
      });
      return;
    }

    // Update controller with parsed ID
    if (_manufacturingIdController.text != mfgId) {
      _manufacturingIdController.text = mfgId;
    }

    setState(() {
      _isValidatingMfg = true;
      _mfgIdScanned = true;
      _mfgValidationError = null;
    });

    try {
      final response = await ApiClient.instance.get('/inventory/by-manufacturing/$mfgId');
      
      if (response['success'] == true && response['data'] != null) {
        final data = response['data'];
        final status = data['status'] ?? '';
        
        // Check if already linked
        if (data['device_id'] != null && data['device_id'].toString().isNotEmpty) {
          setState(() {
            _mfgIdValid = false;
            _mfgValidationError = 'Already linked to device: ${data['device_id']}';
            _mfgRecordInfo = data;
          });
        } else if (status == 'ready_to_ship' || status == 'shipped' || status == 'assigned') {
          setState(() {
            _mfgIdValid = false;
            _mfgValidationError = 'Invalid status: $status';
            _mfgRecordInfo = data;
          });
        } else {
          setState(() {
            _mfgIdValid = true;
            _mfgValidationError = null;
            _mfgRecordInfo = data;
          });
          // Auto-focus device search after successful validation
          _deviceSearchFocusNode.requestFocus();
        }
      } else {
        setState(() {
          _mfgIdValid = false;
          _mfgValidationError = response['error'] ?? 'Manufacturing record not found';
          _mfgRecordInfo = null;
        });
      }
    } catch (e) {
      setState(() {
        _mfgIdValid = false;
        _mfgValidationError = 'Validation failed: $e';
        _mfgRecordInfo = null;
      });
    }

    if (mounted) setState(() => _isValidatingMfg = false);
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
      // Return empty if decoding fails - will show proper error
      return '';
    }
    
    return trimmed;
  }

  /// Validate and select device by ID (from scan or manual entry)
  Future<void> _validateAndSelectDevice(String rawValue) async {
    final deviceId = await _parseDeviceBarcode(rawValue);
    
    if (deviceId.isEmpty) {
      // Show user-friendly error for invalid/expired QR codes
      if (rawValue.startsWith('v1.')) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Invalid or expired QR code. Please try again.'),
            backgroundColor: AppColors.error,
          ),
        );
      }
      return;
    }

    setState(() => _isSearchingDevices = true);

    try {
      // Search for the exact device ID
      final response = await ApiClient.instance.get('/search-unlinked-devices?q=$deviceId');
      
      if (response['success'] == true) {
        final devices = response['data'] as List? ?? [];
        // Find exact match
        final exactMatch = devices.firstWhere(
          (d) => d['device_id'] == deviceId,
          orElse: () => null,
        );
        
        if (exactMatch != null) {
          _selectDevice(exactMatch);
        } else if (devices.isNotEmpty) {
          // Show suggestions if no exact match
          setState(() => _deviceSuggestions = devices);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Device "$deviceId" not found or already linked'),
              backgroundColor: AppColors.error,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Error validating device: $e');
    }

    if (mounted) setState(() => _isSearchingDevices = false);
  }

  Future<void> _searchDevices(String query) async {
    // Reset pagination when search query changes
    _deviceSearchQuery = query;
    _devicePage = 1;
    _hasMoreDevices = true;
    
    // If query is empty, load initial devices
    if (query.isEmpty) {
      _loadInitialDevices();
      return;
    }

    setState(() => _isSearchingDevices = true);

    try {
      final response = await ApiClient.instance.get(
        '/search-unlinked-devices?q=${Uri.encodeComponent(query)}&page=1&limit=10'
      );
      if (response['success'] == true && mounted) {
        final devices = response['data'] as List? ?? [];
        setState(() {
          _deviceSuggestions = devices;
          _hasMoreDevices = devices.length >= 10;
        });
      }
    } catch (e) {
      debugPrint('Error searching devices: $e');
    }

    if (mounted) setState(() => _isSearchingDevices = false);
  }

  void _selectDevice(dynamic device) {
    setState(() {
      _selectedDeviceId = device['device_id'];
      _deviceSearchController.text = device['device_id'];
      _deviceSuggestions = [];
      _showDeviceList = false;
    });
  }

  Future<void> _linkDevice() async {
    if (!_mfgIdValid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please scan a valid Manufacturing ID'), backgroundColor: AppColors.error),
      );
      return;
    }

    if (_selectedDeviceId == null || _selectedDeviceId!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please scan or select a Device ID'), backgroundColor: AppColors.error),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final response = await ApiClient.instance.post('/manufacturing/link-device', data: {
        'manufacturing_id': _manufacturingIdController.text,
        'device_id': _selectedDeviceId,
      });

      if (response['success'] == true) {
        widget.onLinked();
        if (mounted) Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(response['message'] ?? 'Device linked successfully'),
            backgroundColor: AppColors.success,
          ),
        );
      } else {
        throw Exception(response['error'] ?? 'Failed to link device');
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
    final isReadyToLink = _mfgIdValid && _selectedDeviceId != null;
    
    final screenHeight = MediaQuery.of(context).size.height;
    
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      clipBehavior: Clip.none,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: screenHeight * 0.9,
        ),
        child: Container(
          width: 520,
          padding: const EdgeInsets.all(0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
            // Header with gradient
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.primary, AppColors.primary.withOpacity(0.8)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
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
                          'Link Device',
                          style: GoogleFonts.inter(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Connect physical device to inventory record',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            color: Colors.white.withOpacity(0.85),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(LucideIcons.x, color: Colors.white),
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.white.withOpacity(0.1),
                    ),
                  ),
                ],
              ),
            ),
            
            // Progress indicator
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              color: AppColors.background,
              child: Row(
                children: [
                  _buildProgressStep(1, 'Scan MFG', _mfgIdValid, !_mfgIdValid),
                  Expanded(
                    child: Container(
                      height: 2,
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        color: _mfgIdValid ? AppColors.success : AppColors.border,
                        borderRadius: BorderRadius.circular(1),
                      ),
                    ),
                  ),
                  _buildProgressStep(2, 'Scan Device', _selectedDeviceId != null, _mfgIdValid && _selectedDeviceId == null),
                  Expanded(
                    child: Container(
                      height: 2,
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        color: isReadyToLink ? AppColors.success : AppColors.border,
                        borderRadius: BorderRadius.circular(1),
                      ),
                    ),
                  ),
                  _buildProgressStep(3, 'Link', false, isReadyToLink),
                ],
              ),
            ),
            
            // Content - Scrollable to handle overflow
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                  // Step 1: Manufacturing ID
                  _buildScanCard(
                    title: 'Manufacturing ID',
                    subtitle: 'Scan the barcode on the manufacturing label',
                    icon: LucideIcons.factory,
                    controller: _manufacturingIdController,
                    isValid: _mfgIdValid,
                    isLoading: _isValidatingMfg,
                    error: _mfgValidationError,
                    validInfo: _mfgRecordInfo != null 
                        ? 'Status: ${_mfgRecordInfo!['status'] ?? 'Unknown'}'
                        : null,
                    onScan: () async {
                      final result = await BarcodeScannerDialog.scan(
                        context,
                        title: 'Scan Manufacturing ID',
                        subtitle: 'Point camera at the MFG barcode label',
                        validateWithBackend: true,
                        scanContext: 'manufacturing',
                      );
                      debugPrint('MFG Scan result: ${result?.identifier}');
                      final identifier = result?.identifier;
                      if (identifier != null && identifier.isNotEmpty) {
                        _validateMfgId(identifier);
                      }
                    },
                    onSubmit: _validateMfgId,
                    onClear: () {
                      setState(() {
                        _manufacturingIdController.clear();
                        _mfgIdScanned = false;
                        _mfgIdValid = false;
                        _mfgValidationError = null;
                        _mfgRecordInfo = null;
                      });
                    },
                    autofocus: true,
                    enabled: true,
                  ),
                  
                  const SizedBox(height: 16),
                  
                  // Step 2: Device ID (with barcode scan option)
                  AnimatedOpacity(
                    opacity: _mfgIdValid ? 1.0 : 0.5,
                    duration: const Duration(milliseconds: 200),
                    child: _buildScanCard(
                      title: 'Device ID',
                      subtitle: 'Scan device barcode or search by ID',
                      icon: LucideIcons.cpu,
                      controller: _deviceSearchController,
                      focusNode: _deviceSearchFocusNode,
                      isValid: _selectedDeviceId != null,
                      isLoading: _isSearchingDevices,
                      error: null,
                      validInfo: _selectedDeviceId,
                      suggestions: _deviceSuggestions,
                      onSuggestionTap: _selectDevice,
                      onScan: _mfgIdValid ? () async {
                        final result = await BarcodeScannerDialog.scan(
                          context,
                          title: 'Scan Device Barcode',
                          subtitle: 'Point camera at the device barcode/QR code',
                          validateWithBackend: false,
                          scanContext: 'device',
                        );
                        debugPrint('Device Scan result: ${result?.identifier}');
                        final identifier = result?.identifier;
                        if (identifier != null && identifier.isNotEmpty) {
                          _validateAndSelectDevice(identifier);
                        }
                      } : null,
                      onSubmit: _validateAndSelectDevice,
                      onChanged: (value) {
                        setState(() => _selectedDeviceId = null);
                        _searchDevices(value);
                      },
                      onClear: () {
                        setState(() {
                          _selectedDeviceId = null;
                          _deviceSearchController.clear();
                          _deviceSuggestions = [];
                          _showDeviceList = false;
                        });
                      },
                      autofocus: false,
                      enabled: _mfgIdValid,
                      listScrollController: _deviceListScrollController,
                      hasMore: _hasMoreDevices,
                      isLoadingMore: _isLoadingMoreDevices,
                      showList: _showDeviceList,
                    ),
                  ),
                  
                  // Ready to link indicator
                  if (isReadyToLink) ...[
                    const SizedBox(height: 20),
                    ScaleTransition(
                      scale: _successAnim,
                      child: Container(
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
                                    'Ready to Link!',
                                    style: GoogleFonts.inter(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.success,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Click the button below to complete linking',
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
                  ],
                ],
              ),
            ),
          ),
            
            // Footer
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
                border: Border(top: BorderSide(color: AppColors.border.withOpacity(0.5))),
              ),
              child: Row(
                children: [
                  // Info hint
                  Expanded(
                    child: Row(
                      children: [
                        Icon(LucideIcons.info, size: 14, color: AppColors.textSecondary.withOpacity(0.7)),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Device will be marked "Ready to Ship"',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    ),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: (_isLoading || !isReadyToLink) ? null : _linkDevice,
                    icon: _isLoading 
                        ? const SizedBox(
                            width: 18, 
                            height: 18, 
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(LucideIcons.link, size: 18),
                    label: Text(_isLoading ? 'Linking...' : 'Link Device'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isReadyToLink ? AppColors.success : AppColors.primary,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: AppColors.primary.withOpacity(0.4),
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
    ),
    );
  }
  
  Widget _buildProgressStep(int step, String label, bool completed, bool active) {
    return Column(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: completed 
                ? AppColors.success 
                : (active ? AppColors.primary : AppColors.border),
            shape: BoxShape.circle,
            boxShadow: active ? [
              BoxShadow(
                color: AppColors.primary.withOpacity(0.3),
                blurRadius: 8,
                spreadRadius: 2,
              ),
            ] : null,
          ),
          child: Center(
            child: completed
                ? const Icon(LucideIcons.check, size: 16, color: Colors.white)
                : Text(
                    '$step',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: active ? Colors.white : AppColors.textSecondary,
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 10,
            fontWeight: active ? FontWeight.w600 : FontWeight.normal,
            color: active ? AppColors.primary : AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
  
  Widget _buildScanCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required TextEditingController controller,
    FocusNode? focusNode,
    required bool isValid,
    required bool isLoading,
    String? error,
    String? validInfo,
    List<dynamic>? suggestions,
    Function(dynamic)? onSuggestionTap,
    VoidCallback? onScan,
    required Function(String) onSubmit,
    Function(String)? onChanged,
    required VoidCallback onClear,
    required bool autofocus,
    required bool enabled,
    ScrollController? listScrollController,
    bool hasMore = false,
    bool isLoadingMore = false,
    bool showList = false,
  }) {
    final hasError = error != null;
    final borderColor = isValid 
        ? AppColors.success 
        : (hasError ? AppColors.error : AppColors.border);
    
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: enabled ? Colors.white : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: borderColor,
          width: isValid || hasError ? 2 : 1,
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
                // Large scan button (only show if onScan is provided)
                if (onScan != null)
                  Material(
                    color: enabled ? AppColors.primary : AppColors.border,
                    borderRadius: BorderRadius.circular(10),
                    child: InkWell(
                      onTap: enabled && !isLoading ? onScan : null,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              LucideIcons.scanLine,
                              size: 18,
                              color: enabled ? Colors.white : AppColors.textSecondary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Scan',
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: enabled ? Colors.white : AppColors.textSecondary,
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
          
          // Search input field with dropdown indicator
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Container(
              decoration: BoxDecoration(
                color: enabled ? AppColors.background : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: showList ? AppColors.primary.withOpacity(0.5) : Colors.transparent,
                  width: 1.5,
                ),
              ),
              child: Row(
                children: [
                  // Search icon
                  Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: Icon(
                      LucideIcons.search,
                      size: 18,
                      color: enabled ? AppColors.textSecondary : AppColors.textSecondary.withOpacity(0.5),
                    ),
                  ),
                  // Text field
                  Expanded(
                    child: TextField(
                      controller: controller,
                      focusNode: focusNode,
                      enabled: enabled,
                      autofocus: autofocus,
                      style: GoogleFonts.robotoMono(fontSize: 14),
                      decoration: InputDecoration(
                        hintText: 'Search or select device...',
                        hintStyle: GoogleFonts.inter(
                          fontSize: 13,
                          color: AppColors.textSecondary.withOpacity(0.5),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
                        border: InputBorder.none,
                        isDense: true,
                      ),
                      onChanged: onChanged,
                      onSubmitted: onSubmit,
                    ),
                  ),
                  // Loading or clear/dropdown indicator
                  if (isLoading)
                    const Padding(
                      padding: EdgeInsets.only(right: 12),
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  else if (controller.text.isNotEmpty)
                    IconButton(
                      onPressed: onClear,
                      icon: const Icon(LucideIcons.x, size: 16),
                      style: IconButton.styleFrom(
                        foregroundColor: AppColors.textSecondary,
                        padding: const EdgeInsets.all(8),
                        minimumSize: const Size(32, 32),
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: Icon(
                        showList ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                        size: 18,
                        color: enabled ? AppColors.textSecondary : AppColors.textSecondary.withOpacity(0.5),
                      ),
                    ),
                ],
              ),
            ),
          ),
          
          // Device list dropdown with infinite scroll
          if (showList || (suggestions != null && suggestions.isNotEmpty))
            Container(
              constraints: const BoxConstraints(maxHeight: 240),
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Header with count
                  if (suggestions != null && suggestions.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(9)),
                      ),
                      child: Row(
                        children: [
                          Icon(LucideIcons.list, size: 14, color: AppColors.textSecondary),
                          const SizedBox(width: 6),
                          Text(
                            'Available Devices',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${suggestions.length}${hasMore ? '+' : ''}',
                              style: GoogleFonts.inter(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  // List content
                  Flexible(
                    child: suggestions == null || suggestions.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (isLoading) ...[
                                    const CircularProgressIndicator(strokeWidth: 2),
                                    const SizedBox(height: 12),
                                    Text(
                                      'Loading devices...',
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ] else ...[
                                    Icon(
                                      LucideIcons.searchX,
                                      size: 32,
                                      color: AppColors.textSecondary.withOpacity(0.5),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'No devices found',
                                      style: GoogleFonts.inter(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Try a different search term',
                                      style: GoogleFonts.inter(
                                        fontSize: 11,
                                        color: AppColors.textSecondary.withOpacity(0.7),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          )
                        : ListView.separated(
                            controller: listScrollController,
                            shrinkWrap: true,
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            itemCount: suggestions.length + (hasMore ? 1 : 0),
                            separatorBuilder: (_, __) => Divider(
                              height: 1,
                              indent: 52,
                              endIndent: 12,
                              color: AppColors.border.withOpacity(0.5),
                            ),
                            itemBuilder: (context, index) {
                              // Show loading indicator at the end
                              if (index == suggestions.length) {
                                return Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  child: Center(
                                    child: isLoadingMore
                                        ? Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const SizedBox(
                                                width: 16,
                                                height: 16,
                                                child: CircularProgressIndicator(strokeWidth: 2),
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                'Loading more...',
                                                style: GoogleFonts.inter(
                                                  fontSize: 11,
                                                  color: AppColors.textSecondary,
                                                ),
                                              ),
                                            ],
                                          )
                                        : Text(
                                            '↓ Scroll for more devices',
                                            style: GoogleFonts.inter(
                                              fontSize: 11,
                                              color: AppColors.primary,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                  ),
                                );
                              }
                              
                              final item = suggestions[index];
                              final deviceId = item['device_id'] ?? '';
                              final deviceType = item['device_type'] ?? 'Unknown';
                              
                              return Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: () => onSuggestionTap?.call(item),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                    child: Row(
                                      children: [
                                        // Device icon with type indicator
                                        Container(
                                          width: 36,
                                          height: 36,
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              colors: [
                                                AppColors.primary.withOpacity(0.15),
                                                AppColors.primary.withOpacity(0.05),
                                              ],
                                              begin: Alignment.topLeft,
                                              end: Alignment.bottomRight,
                                            ),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: const Icon(
                                            LucideIcons.cpu,
                                            size: 16,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        // Device info
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                deviceId,
                                                style: GoogleFonts.robotoMono(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppColors.textPrimary,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Row(
                                                children: [
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                                    decoration: BoxDecoration(
                                                      color: AppColors.info.withOpacity(0.1),
                                                      borderRadius: BorderRadius.circular(4),
                                                    ),
                                                    child: Text(
                                                      deviceType,
                                                      style: GoogleFonts.inter(
                                                        fontSize: 10,
                                                        fontWeight: FontWeight.w500,
                                                        color: AppColors.info,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                        // Select indicator
                                        Icon(
                                          LucideIcons.chevronRight,
                                          size: 16,
                                          color: AppColors.textSecondary.withOpacity(0.5),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          
          // Status feedback
          if (isValid && validInfo != null)
            Container(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.success.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(LucideIcons.checkCircle2, size: 14, color: AppColors.success),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      validInfo,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.success,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          
          // Error feedback
          if (hasError)
            Container(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.error.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(LucideIcons.alertCircle, size: 14, color: AppColors.error),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      error,
                      style: GoogleFonts.inter(fontSize: 12, color: AppColors.error),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

}

// Dialog for final QC
class _FinalQCDialog extends StatefulWidget {
  final VoidCallback onCompleted;

  const _FinalQCDialog({required this.onCompleted});

  @override
  State<_FinalQCDialog> createState() => _FinalQCDialogState();
}

class _FinalQCDialogState extends State<_FinalQCDialog> {
  final _inventoryIdController = TextEditingController();
  bool _passed = true;
  bool _isLoading = false;

  Future<void> _submitQC() async {
    if (_inventoryIdController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter inventory ID'), backgroundColor: AppColors.error),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final response = await ApiClient.instance.post('/manufacturing/final-qc', data: {
        'inventory_id': int.parse(_inventoryIdController.text),
        'passed': _passed,
      });

      if (response['success'] == true) {
        widget.onCompleted();
        if (mounted) Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_passed ? 'QC Passed - Ready to ship!' : 'QC Failed'),
            backgroundColor: _passed ? AppColors.success : AppColors.error,
          ),
        );
      } else {
        throw Exception(response['error'] ?? 'Failed to submit QC');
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
              'Final Quality Check',
              style: GoogleFonts.inter(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _inventoryIdController,
                    decoration: const InputDecoration(
                      labelText: 'Inventory ID or Manufacturing ID',
                      hintText: 'Scan or enter ID',
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.text,
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: () async {
                    final result = await BarcodeScannerDialog.show(
                      context,
                      title: 'Scan for QC',
                      subtitle: 'Scan Manufacturing ID or Inventory barcode',
                    );
                    if (result != null) {
                      _inventoryIdController.text = result;
                    }
                  },
                  icon: const Icon(LucideIcons.camera),
                  tooltip: 'Scan with camera',
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.primary.withOpacity(0.1),
                    foregroundColor: AppColors.primary,
                    padding: const EdgeInsets.all(12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SwitchListTile(
              title: const Text('QC Passed'),
              subtitle: Text(_passed ? 'Device will be marked ready to ship' : 'Device will be marked as failed'),
              value: _passed,
              onChanged: (v) => setState(() => _passed = v),
              activeColor: AppColors.success,
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  onPressed: _isLoading ? null : _submitQC,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _passed ? AppColors.success : AppColors.error,
                    foregroundColor: Colors.white,
                  ),
                  child: _isLoading
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text(_passed ? 'Mark Passed' : 'Mark Failed'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
