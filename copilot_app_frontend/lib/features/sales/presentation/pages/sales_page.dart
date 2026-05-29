import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/network/api_client.dart';

class SalesPage extends StatefulWidget {
  const SalesPage({super.key});

  @override
  State<SalesPage> createState() => _SalesPageState();
}

class _SalesPageState extends State<SalesPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoading = true;
  Map<String, dynamic> _orderStats = {};
  List<dynamic> _leads = [];
  List<dynamic> _orders = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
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
      // Load order stats
      final statsResponse = await ApiClient.instance.get('/orders/stats');
      if (statsResponse['success'] == true) {
        _orderStats = statsResponse['data'] ?? {};
      }

      // Load leads
      final leadsResponse = await ApiClient.instance.get('/leads');
      if (leadsResponse['success'] == true) {
        _leads = leadsResponse['data'] ?? [];
      }

      // Load orders
      final ordersResponse = await ApiClient.instance.get('/orders');
      if (ordersResponse['success'] == true) {
        _orders = ordersResponse['data'] ?? [];
      }
    } catch (e) {
      debugPrint('Error loading sales data: $e');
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
                    _buildLeadsTab(),
                    _buildOrdersTab(),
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
                'Sales',
                style: GoogleFonts.inter(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Manage leads, orders, and track performance',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: _showCreateFleetDialog,
                icon: const Icon(LucideIcons.building2, size: 18),
                label: const Text('New Fleet'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.success,
                  side: const BorderSide(color: AppColors.success),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                onPressed: _showCreateLeadDialog,
                icon: const Icon(LucideIcons.userPlus, size: 18),
                label: const Text('New Lead'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.primary),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton.icon(
                onPressed: _showCreateOrderDialog,
                icon: const Icon(LucideIcons.plus, size: 18),
                label: const Text('New Order'),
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
          Tab(text: 'Leads'),
          Tab(text: 'Orders'),
        ],
      ),
    );
  }

  Widget _buildDashboardTab() {
    final totalLeads = _leads.length;
    final totalOrders = _orderStats['total_orders'] ?? 0;
    final pendingOrders = _orderStats['pending_orders'] ?? 0;
    final completedOrders = _orderStats['completed_orders'] ?? 0;
    final totalRevenue = _orderStats['total_revenue'] ?? 0;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Sales Flow Visualization
          _buildSalesFlowSection(),
          const SizedBox(height: 24),
          // Revenue Overview Card
          _buildRevenueOverview(totalRevenue, totalOrders, completedOrders),
          const SizedBox(height: 24),
          // Stats Row
          _buildStatsRow(totalLeads, totalOrders, pendingOrders, completedOrders),
          const SizedBox(height: 32),
          // Quick Actions
          _buildQuickActions(),
          const SizedBox(height: 32),
          // Recent Activity Row
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _buildRecentLeadsCard()),
              const SizedBox(width: 24),
              Expanded(child: _buildRecentOrdersCard()),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSalesFlowSection() {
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
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(LucideIcons.workflow, color: AppColors.primary, size: 20),
              ),
              const SizedBox(width: 12),
              Text(
                'Sales & Assignment Flow',
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.info.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Stage 3',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.info,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          // Flow Steps
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFlowStep(
                  icon: LucideIcons.building2,
                  title: 'Channel Partner',
                  subtitle: 'Referral source',
                  color: const Color(0xFF6366F1),
                  isFirst: true,
                ),
                _buildFlowArrow(),
                _buildFlowStep(
                  icon: LucideIcons.userPlus,
                  title: 'Lead',
                  subtitle: 'New prospect',
                  color: AppColors.info,
                  count: _leads.where((l) => l['status'] == 'new' || l['status'] == 'contacted').length,
                ),
                _buildFlowArrow(),
                _buildFlowStep(
                  icon: LucideIcons.clipboardCheck,
                  title: 'Qualified',
                  subtitle: 'Verified interest',
                  color: const Color(0xFF9C27B0),
                  count: _leads.where((l) => l['status'] == 'qualified' || l['status'] == 'proposal').length,
                ),
                _buildFlowArrow(),
                _buildFlowStep(
                  icon: LucideIcons.shoppingCart,
                  title: 'Order',
                  subtitle: 'Purchase confirmed',
                  color: AppColors.warning,
                  count: _orderStats['pending_orders'] ?? 0,
                ),
                _buildFlowArrow(),
                _buildFlowStep(
                  icon: LucideIcons.users,
                  title: 'Assign Devices',
                  subtitle: 'To fleet owner',
                  color: const Color(0xFF00BCD4),
                  count: _orderStats['processing_orders'] ?? 0,
                ),
                _buildFlowArrow(),
                _buildFlowStep(
                  icon: LucideIcons.calendarCheck,
                  title: 'Schedule Install',
                  subtitle: 'Book appointment',
                  color: AppColors.success,
                  count: _orderStats['completed_orders'] ?? 0,
                  isLast: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          // Status Flow Legend
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Status Transitions',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _buildStatusFlow(
                        'Lead Status',
                        ['new', 'contacted', 'qualified', 'proposal', 'won'],
                        [AppColors.info, AppColors.warning, const Color(0xFF9C27B0), const Color(0xFF00BCD4), AppColors.success],
                      ),
                    ),
                    const SizedBox(width: 24),
                    Expanded(
                      child: _buildStatusFlow(
                        'Order Status',
                        ['pending', 'confirmed', 'processing', 'shipped', 'completed'],
                        [AppColors.warning, AppColors.info, const Color(0xFF9C27B0), const Color(0xFF00BCD4), AppColors.success],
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

  Widget _buildFlowStep({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    int? count,
    bool isFirst = false,
    bool isLast = false,
  }) {
    return Container(
      width: 140,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(height: 12),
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
            subtitle,
            style: GoogleFonts.inter(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
          if (count != null && count > 0) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '$count',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFlowArrow() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Icon(
        LucideIcons.arrowRight,
        color: AppColors.textSecondary.withOpacity(0.5),
        size: 20,
      ),
    );
  }

  Widget _buildStatusFlow(String title, List<String> statuses, List<Color> colors) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GoogleFonts.inter(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 4,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (int i = 0; i < statuses.length; i++) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: colors[i].withOpacity(0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  statuses[i],
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color: colors[i],
                  ),
                ),
              ),
              if (i < statuses.length - 1)
                Icon(
                  LucideIcons.chevronRight,
                  size: 12,
                  color: AppColors.textSecondary.withOpacity(0.5),
                ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildRevenueOverview(dynamic revenue, int orders, int completed) {
    final revenueNum = (revenue is int) ? revenue.toDouble() : (revenue as double? ?? 0.0);
    final avgOrderValue = orders > 0 ? revenueNum / orders : 0.0;
    final conversionRate = orders > 0 ? (completed / orders * 100) : 0.0;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF22C55E),
            Color(0xFF16A34A),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF22C55E).withValues(alpha: 0.3),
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
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(LucideIcons.indianRupee, color: Colors.white, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Total Revenue',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Colors.white.withValues(alpha: 0.9),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  '₹${_formatNumber(revenue)}',
                  style: GoogleFonts.inter(
                    fontSize: 42,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'From $orders orders',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: Colors.white.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 1,
            height: 100,
            color: Colors.white.withValues(alpha: 0.2),
          ),
          const SizedBox(width: 32),
          Expanded(
            child: Column(
              children: [
                _buildRevenueMetric('Avg Order', '₹${_formatNumber(avgOrderValue)}'),
                const SizedBox(height: 16),
                _buildRevenueMetric('Conversion', '${conversionRate.toStringAsFixed(1)}%'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRevenueMetric(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: GoogleFonts.inter(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 12,
            color: Colors.white.withValues(alpha: 0.8),
          ),
        ),
      ],
    );
  }

  Widget _buildStatsRow(int leads, int orders, int pending, int completed) {
    return Row(
      children: [
        Expanded(
          child: _StatCard(
            title: 'Total Leads',
            value: '$leads',
            icon: LucideIcons.users,
            color: AppColors.info,
            subtitle: 'Active pipeline',
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _StatCard(
            title: 'Total Orders',
            value: '$orders',
            icon: LucideIcons.shoppingCart,
            color: AppColors.success,
            subtitle: 'All time',
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _StatCard(
            title: 'Pending',
            value: '$pending',
            icon: LucideIcons.clock,
            color: AppColors.warning,
            subtitle: 'Awaiting action',
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _StatCard(
            title: 'Completed',
            value: '$completed',
            icon: LucideIcons.checkCircle,
            color: const Color(0xFF9C27B0),
            subtitle: 'Successfully delivered',
          ),
        ),
      ],
    );
  }

  Widget _buildRecentLeadsCard() {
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
                      color: AppColors.info.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(LucideIcons.users, color: AppColors.info, size: 18),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Recent Leads',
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
          if (_leads.isEmpty)
            _buildEmptyPlaceholder('No leads yet', LucideIcons.users)
          else
            ...(_leads.take(3).map((lead) => _LeadListItem(lead: lead)).toList()),
        ],
      ),
    );
  }

  Widget _buildRecentOrdersCard() {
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
                    child: const Icon(LucideIcons.shoppingCart, color: AppColors.success, size: 18),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Recent Orders',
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
          if (_orders.isEmpty)
            _buildEmptyPlaceholder('No orders yet', LucideIcons.shoppingCart)
          else
            ...(_orders.take(3).map((order) => _OrderListItem(order: order)).toList()),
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
      crossAxisCount: 5,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 16,
      crossAxisSpacing: 16,
      childAspectRatio: 1.8,
      children: [
        _StatCard(
          title: 'Total Leads',
          value: '${_leads.length}',
          icon: LucideIcons.users,
          color: AppColors.info,
        ),
        _StatCard(
          title: 'Total Orders',
          value: '${_orderStats['total_orders'] ?? 0}',
          icon: LucideIcons.shoppingCart,
          color: AppColors.success,
        ),
        _StatCard(
          title: 'Pending',
          value: '${_orderStats['pending_orders'] ?? 0}',
          icon: LucideIcons.clock,
          color: AppColors.warning,
        ),
        _StatCard(
          title: 'Completed',
          value: '${_orderStats['completed_orders'] ?? 0}',
          icon: LucideIcons.checkCircle,
          color: const Color(0xFF9C27B0),
        ),
        _StatCard(
          title: 'Revenue',
          value: '₹${_formatNumber(_orderStats['total_revenue'] ?? 0)}',
          icon: LucideIcons.indianRupee,
          color: const Color(0xFF00BCD4),
        ),
      ],
    );
  }

  String _formatNumber(dynamic number) {
    final num = (number is int) ? number.toDouble() : (number as double? ?? 0.0);
    if (num >= 100000) {
      return '${(num / 100000).toStringAsFixed(1)}L';
    } else if (num >= 1000) {
      return '${(num / 1000).toStringAsFixed(1)}K';
    }
    return num.toStringAsFixed(0);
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
              title: 'New Lead',
              subtitle: 'Add a new sales lead',
              icon: LucideIcons.userPlus,
              onTap: _showCreateLeadDialog,
            ),
            _QuickActionCard(
              title: 'Create Order',
              subtitle: 'Create a new order',
              icon: LucideIcons.shoppingCart,
              onTap: _showCreateOrderDialog,
            ),
            // _QuickActionCard(
            //   title: 'View Pipeline',
            //   subtitle: 'Track lead progress',
            //   icon: LucideIcons.gitBranch,
            //   onTap: () => _tabController.animateTo(1),
            // ),
          ],
        ),
      ],
    );
  }

  Widget _buildLeadsTab() {
    if (_leads.isEmpty) {
      return _buildEmptyState(
        icon: LucideIcons.users,
        title: 'No leads yet',
        subtitle: 'Create your first lead to get started',
        actionLabel: 'New Lead',
        onAction: _showCreateLeadDialog,
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(24),
      itemCount: _leads.length,
      itemBuilder: (context, index) {
        final lead = _leads[index];
        return _LeadCard(
          lead: lead,
          onStatusChanged: _loadData,
        );
      },
    );
  }

  Widget _buildOrdersTab() {
    if (_orders.isEmpty) {
      return _buildEmptyState(
        icon: LucideIcons.shoppingCart,
        title: 'No orders yet',
        subtitle: 'Create your first order to get started',
        actionLabel: 'New Order',
        onAction: _showCreateOrderDialog,
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(24),
      itemCount: _orders.length,
      itemBuilder: (context, index) {
        final order = _orders[index];
        return _OrderCard(order: order, onAction: _loadData);
      },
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

  void _showCreateFleetDialog() {
    showDialog(
      context: context,
      builder: (context) => _CreateFleetDialog(onCreated: _loadData),
    );
  }

  void _showCreateLeadDialog() {
    showDialog(
      context: context,
      builder: (context) => _CreateLeadDialog(onCreated: _loadData),
    );
  }

  void _showCreateOrderDialog() {
    showDialog(
      context: context,
      builder: (context) => _CreateOrderDialog(onCreated: _loadData),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final String? subtitle;

  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    this.subtitle,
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
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 22),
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
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle!,
              style: GoogleFonts.inter(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LeadListItem extends StatelessWidget {
  final Map<String, dynamic> lead;

  const _LeadListItem({required this.lead});

  @override
  Widget build(BuildContext context) {
    final status = lead['status'] as String? ?? 'new';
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
              color: AppColors.info.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Center(
              child: Text(
                (lead['company_name'] ?? 'L')[0].toUpperCase(),
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w600,
                  color: AppColors.info,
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
                  lead['company_name'] ?? 'Unknown',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  lead['contact_name'] ?? '',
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
      case 'new':
        return AppColors.info;
      case 'contacted':
        return AppColors.warning;
      case 'qualified':
        return const Color(0xFF9C27B0);
      case 'converted':
        return AppColors.success;
      case 'lost':
        return AppColors.error;
      default:
        return AppColors.textSecondary;
    }
  }
}

class _OrderListItem extends StatelessWidget {
  final Map<String, dynamic> order;

  const _OrderListItem({required this.order});

  @override
  Widget build(BuildContext context) {
    final status = order['status'] as String? ?? 'pending';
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
              color: AppColors.success.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Center(
              child: Icon(LucideIcons.shoppingBag, size: 18, color: AppColors.success),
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
      case 'pending':
        return AppColors.warning;
      case 'confirmed':
        return AppColors.info;
      case 'shipped':
        return const Color(0xFF9C27B0);
      case 'delivered':
        return AppColors.success;
      case 'cancelled':
        return AppColors.error;
      default:
        return AppColors.textSecondary;
    }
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

class _LeadCard extends StatelessWidget {
  final Map<String, dynamic> lead;
  final VoidCallback onStatusChanged;

  const _LeadCard({required this.lead, required this.onStatusChanged});

  static const List<Map<String, dynamic>> _statusOptions = [
    {'value': 'new', 'label': 'New', 'color': AppColors.info},
    {'value': 'contacted', 'label': 'Contacted', 'color': AppColors.warning},
    {'value': 'qualified', 'label': 'Qualified', 'color': Color(0xFF9C27B0)},
    {'value': 'proposal', 'label': 'Proposal', 'color': Color(0xFF00BCD4)},
    {'value': 'negotiation', 'label': 'Negotiation', 'color': Color(0xFF607D8B)},
    {'value': 'won', 'label': 'Won', 'color': AppColors.success},
    {'value': 'lost', 'label': 'Lost', 'color': AppColors.error},
  ];

  Color _getStatusColor(String? status) {
    switch (status) {
      case 'new':
        return AppColors.info;
      case 'contacted':
        return AppColors.warning;
      case 'qualified':
        return const Color(0xFF9C27B0);
      case 'proposal':
        return const Color(0xFF00BCD4);
      case 'negotiation':
        return const Color(0xFF607D8B);
      case 'won':
        return AppColors.success;
      case 'lost':
        return AppColors.error;
      default:
        return AppColors.textSecondary;
    }
  }

  Future<void> _updateLeadStatus(BuildContext context, int leadId, String newStatus) async {
    try {
      final response = await ApiClient.instance.patch(
        '/leads/$leadId/status',
        data: {'status': newStatus},
      );
      
      if (response['success'] == true) {
        onStatusChanged();
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Lead status updated to ${newStatus.toUpperCase()}'),
              backgroundColor: AppColors.success,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } else {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(response['error'] ?? 'Failed to update status'),
              backgroundColor: AppColors.error,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _showStatusMenu(BuildContext context) {
    final currentStatus = lead['status'] as String? ?? 'new';
    final leadId = lead['id'] as int?;
    
    if (leadId == null) return;

    final RenderBox button = context.findRenderObject() as RenderBox;
    final RenderBox overlay = Navigator.of(context).overlay!.context.findRenderObject() as RenderBox;
    final Offset position = button.localToGlobal(
      Offset(button.size.width - 150, button.size.height / 2),
      ancestor: overlay,
    );

    showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        position.dx,
        position.dy,
        overlay.size.width - position.dx - 150,
        overlay.size.height - position.dy,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      color: AppColors.surface,
      elevation: 8,
      items: _statusOptions.map((option) {
        final isSelected = option['value'] == currentStatus;
        final color = option['color'] as Color;
        return PopupMenuItem<String>(
          value: option['value'] as String,
          child: Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  option['label'] as String,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                    color: isSelected ? color : AppColors.textPrimary,
                  ),
                ),
              ),
              if (isSelected)
                Icon(LucideIcons.check, size: 16, color: color),
            ],
          ),
        );
      }).toList(),
    ).then((selectedStatus) {
      if (selectedStatus != null && selectedStatus != currentStatus) {
        _updateLeadStatus(context, leadId, selectedStatus);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final status = lead['status'] as String?;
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
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Center(
              child: Text(
                _getInitials(lead['name'] ?? 'U'),
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  lead['name'] ?? 'Unknown',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  lead['email'] ?? '',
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
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => _showStatusMenu(context),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: statusColor.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          (status ?? 'new').toUpperCase(),
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: statusColor,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(LucideIcons.chevronDown, size: 12, color: statusColor),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                lead['company'] ?? '',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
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
}

class _OrderCard extends StatefulWidget {
  final Map<String, dynamic> order;
  final VoidCallback onAction;

  const _OrderCard({required this.order, required this.onAction});

  @override
  State<_OrderCard> createState() => _OrderCardState();
}

class _OrderCardState extends State<_OrderCard> {
  bool _isUpdating = false;

  Color _getStatusColor(String? status) {
    switch (status) {
      case 'pending':
        return AppColors.warning;
      case 'confirmed':
        return AppColors.info;
      case 'processing':
        return const Color(0xFF9C27B0);
      case 'shipped': // Legacy: kept for backward compatibility
        return const Color(0xFF00BCD4);
      case 'installing':
        return const Color(0xFF3F51B5);
      case 'completed':
        return AppColors.success;
      case 'postponed':
        return const Color(0xFF607D8B);
      case 'cancelled':
        return AppColors.error;
      default:
        return AppColors.textSecondary;
    }
  }

  IconData _getStatusIcon(String? status) {
    switch (status) {
      case 'pending':
        return LucideIcons.clock;
      case 'confirmed':
        return LucideIcons.checkCircle2;
      case 'processing':
        return LucideIcons.settings;
      case 'shipped': // Legacy: kept for backward compatibility
        return LucideIcons.truck;
      case 'installing':
        return LucideIcons.wrench;
      case 'completed':
        return LucideIcons.checkCircle;
      case 'postponed':
        return LucideIcons.calendarX;
      case 'cancelled':
        return LucideIcons.xCircle;
      default:
        return LucideIcons.package;
    }
  }

  Future<void> _updateStatus(String newStatus) async {
    final orderId = widget.order['id'];
    if (orderId == null) return;

    setState(() => _isUpdating = true);

    try {
      final response = await ApiClient.instance.put(
        '/orders/$orderId/status',
        data: {'status': newStatus},
      );

      if (response['success'] == true) {
        widget.onAction();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Order status updated to $newStatus'),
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
    final currentStatus = widget.order['status'] as String?;
    final RenderBox button = context.findRenderObject() as RenderBox;
    final RenderBox overlay = Navigator.of(context).overlay!.context.findRenderObject() as RenderBox;
    final Offset position = button.localToGlobal(Offset(button.size.width - 150, button.size.height), ancestor: overlay);

    final statuses = [
      {'value': 'pending', 'label': 'Pending', 'icon': LucideIcons.clock, 'color': AppColors.warning},
      {'value': 'confirmed', 'label': 'Confirmed', 'icon': LucideIcons.checkCircle2, 'color': AppColors.info},
      {'value': 'processing', 'label': 'Processing', 'icon': LucideIcons.settings, 'color': const Color(0xFF9C27B0)},
      {'value': 'installing', 'label': 'Installing', 'icon': LucideIcons.wrench, 'color': const Color(0xFF3F51B5)},
      {'value': 'completed', 'label': 'Completed', 'icon': LucideIcons.checkCircle, 'color': AppColors.success},
      {'value': 'postponed', 'label': 'Postponed', 'icon': LucideIcons.calendarX, 'color': const Color(0xFF607D8B)},
      {'value': 'cancelled', 'label': 'Cancelled', 'icon': LucideIcons.xCircle, 'color': AppColors.error},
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
    final status = widget.order['status'] as String?;
    final statusColor = _getStatusColor(status);
    final statusIcon = _getStatusIcon(status);
    final orderNumber = widget.order['order_number'] ?? 'Unknown';
    final fleetOwnerName = widget.order['fleet_owner']?['name'] ?? 'N/A';
    final fleetOwnerEmail = widget.order['fleet_owner']?['email'] ?? '';
    final quantity = widget.order['quantity'] ?? 0;
    final totalPrice = widget.order['total_price'];
    final orderDate = widget.order['order_date'];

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
                        const Icon(LucideIcons.hash, size: 14, color: AppColors.textSecondary),
                        const SizedBox(width: 4),
                        Text(
                          orderNumber,
                          style: GoogleFonts.robotoMono(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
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
                            fleetOwnerEmail.isNotEmpty ? '$fleetOwnerName ($fleetOwnerEmail)' : fleetOwnerName,
                            style: GoogleFonts.inter(fontSize: 12, color: AppColors.textSecondary),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    children: [
                      const Icon(LucideIcons.package, size: 14, color: AppColors.textSecondary),
                      const SizedBox(width: 4),
                      Text(
                        'Qty: $quantity',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  // Status badge with dropdown
                  InkWell(
                    onTap: _isUpdating ? null : _showStatusMenu,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
                              (status ?? 'pending').toUpperCase(),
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
            ],
          ),
          if (totalPrice != null || orderDate != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                if (totalPrice != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '₹',
                          style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.success),
                        ),
                        const SizedBox(width: 2),
                        Text(
                          totalPrice.toStringAsFixed(2),
                          style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.success),
                        ),
                      ],
                    ),
                  ),
                if (totalPrice != null && orderDate != null) const SizedBox(width: 8),
                if (orderDate != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(LucideIcons.calendar, size: 12, color: AppColors.textSecondary),
                        const SizedBox(width: 4),
                        Text(
                          _formatDate(orderDate),
                          style: GoogleFonts.inter(fontSize: 11, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null) return 'N/A';
    try {
      final date = DateTime.parse(dateStr);
      return '${date.day}/${date.month}/${date.year}';
    } catch (e) {
      return dateStr;
    }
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

// Create Lead Dialog
class _CreateLeadDialog extends StatefulWidget {
  final VoidCallback onCreated;

  const _CreateLeadDialog({required this.onCreated});

  @override
  State<_CreateLeadDialog> createState() => _CreateLeadDialogState();
}

class _CreateLeadDialogState extends State<_CreateLeadDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _companyController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _companyController.dispose();
    super.dispose();
  }

  Future<void> _createLead() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final response = await ApiClient.instance.post('/leads', data: {
        'name': _nameController.text,
        'email': _emailController.text,
        'phone': _phoneController.text,
        'company': _companyController.text,
      });

      if (response['success'] == true) {
        widget.onCreated();
        if (mounted) Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Lead created successfully'), backgroundColor: AppColors.success),
        );
      } else {
        throw Exception(response['error'] ?? 'Failed to create lead');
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
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Create New Lead',
                style: GoogleFonts.inter(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => v?.isEmpty == true ? 'Required' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _emailController,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _phoneController,
                decoration: const InputDecoration(
                  labelText: 'Phone',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _companyController,
                decoration: const InputDecoration(
                  labelText: 'Company',
                  border: OutlineInputBorder(),
                ),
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
                    onPressed: _isLoading ? null : _createLead,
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

// Create Order Dialog
class _CreateOrderDialog extends StatefulWidget {
  final VoidCallback onCreated;

  const _CreateOrderDialog({required this.onCreated});

  @override
  State<_CreateOrderDialog> createState() => _CreateOrderDialogState();
}

class _CreateOrderDialogState extends State<_CreateOrderDialog> {
  final _formKey = GlobalKey<FormState>();
  final _quantityController = TextEditingController(text: '1');
  final _priceController = TextEditingController();
  final _fleetOwnerEmailController = TextEditingController();
  bool _isLoading = false;
  List<dynamic> _fleetOwners = [];
  int? _selectedFleetOwnerId;

  @override
  void initState() {
    super.initState();
    _loadFleetOwners();
  }

  Future<void> _loadFleetOwners() async {
    try {
      final response = await ApiClient.instance.get('/get-fleet-owners');
      if (response['success'] == true) {
        setState(() {
          _fleetOwners = response['data'] ?? [];
        });
      }
    } catch (e) {
      debugPrint('Error loading fleet owners: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading fleet owners: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  @override
  void dispose() {
    _quantityController.dispose();
    _priceController.dispose();
    _fleetOwnerEmailController.dispose();
    super.dispose();
  }

  Future<void> _createOrder() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedFleetOwnerId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a fleet owner'), backgroundColor: AppColors.error),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final response = await ApiClient.instance.post('/orders', data: {
        'fleet_owner_id': _selectedFleetOwnerId,
        'quantity': int.parse(_quantityController.text),
        'unit_price': double.tryParse(_priceController.text) ?? 0,
      });

      if (response['success'] == true) {
        widget.onCreated();
        if (mounted) Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Order created successfully'), backgroundColor: AppColors.success),
        );
      } else {
        throw Exception(response['error'] ?? 'Failed to create order');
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
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Create New Order',
                style: GoogleFonts.inter(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 24),
              DropdownButtonFormField<int>(
                value: _selectedFleetOwnerId,
                decoration: const InputDecoration(
                  labelText: 'Fleet Owner',
                  border: OutlineInputBorder(),
                ),
                menuMaxHeight: 300,
                items: _fleetOwners.map<DropdownMenuItem<int>>((owner) {
                  return DropdownMenuItem<int>(
                    value: owner['id'],
                    child: Text(owner['name'] ?? owner['email'] ?? 'Unknown'),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() => _selectedFleetOwnerId = value);
                },
                validator: (v) => v == null ? 'Required' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _quantityController,
                decoration: const InputDecoration(
                  labelText: 'Quantity',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
                validator: (v) {
                  if (v?.isEmpty == true) return 'Required';
                  if (int.tryParse(v!) == null || int.parse(v) < 1) return 'Invalid';
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _priceController,
                decoration: const InputDecoration(
                  labelText: 'Unit Price (₹)',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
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
                    onPressed: _isLoading ? null : _createOrder,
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

// Create Fleet Dialog
class _CreateFleetDialog extends StatefulWidget {
  final VoidCallback onCreated;

  const _CreateFleetDialog({required this.onCreated});

  @override
  State<_CreateFleetDialog> createState() => _CreateFleetDialogState();
}

class _CreateFleetDialogState extends State<_CreateFleetDialog> {
  final _formKey = GlobalKey<FormState>();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _phoneController = TextEditingController();
  final _fleetNameController = TextEditingController();
  bool _isLoading = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _phoneController.dispose();
    _fleetNameController.dispose();
    super.dispose();
  }

  Future<void> _createFleet() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final response = await ApiClient.instance.post('/create-fleet-owner', data: {
        'first_name': _firstNameController.text.trim(),
        'last_name': _lastNameController.text.trim(),
        'email': _emailController.text.trim(),
        'password': _passwordController.text,
        'phone': _phoneController.text.trim(),
        'fleet_name': _fleetNameController.text.trim(),
      });

      if (response['success'] == true) {
        widget.onCreated();
        if (mounted) Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Fleet "${_fleetNameController.text}" created successfully'),
            backgroundColor: AppColors.success,
          ),
        );
      } else {
        throw Exception(response['error'] ?? 'Failed to create fleet');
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
        width: 500,
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.success.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(LucideIcons.building2, color: AppColors.success),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Create New Fleet',
                            style: GoogleFonts.inter(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            'Add a new fleet owner to the system',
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
                const SizedBox(height: 24),
                
                // Fleet Name
                TextFormField(
                  controller: _fleetNameController,
                  decoration: const InputDecoration(
                    labelText: 'Fleet Name *',
                    hintText: 'e.g., ABC Logistics',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(LucideIcons.building2),
                  ),
                  validator: (v) => v?.isEmpty == true ? 'Fleet name is required' : null,
                ),
                const SizedBox(height: 16),
                
                // Name row
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _firstNameController,
                        decoration: const InputDecoration(
                          labelText: 'First Name *',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) => v?.isEmpty == true ? 'Required' : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _lastNameController,
                        decoration: const InputDecoration(
                          labelText: 'Last Name *',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) => v?.isEmpty == true ? 'Required' : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                
                // Email
                TextFormField(
                  controller: _emailController,
                  decoration: const InputDecoration(
                    labelText: 'Email *',
                    hintText: 'owner@fleet.com',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(LucideIcons.mail),
                  ),
                  keyboardType: TextInputType.emailAddress,
                  validator: (v) {
                    if (v?.isEmpty == true) return 'Email is required';
                    if (!v!.contains('@')) return 'Invalid email';
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                
                // Phone
                TextFormField(
                  controller: _phoneController,
                  decoration: const InputDecoration(
                    labelText: 'Phone',
                    hintText: '+91 9876543210',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(LucideIcons.phone),
                  ),
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 16),
                
                // Password
                TextFormField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  decoration: InputDecoration(
                    labelText: 'Password *',
                    hintText: 'Min 6 characters',
                    border: const OutlineInputBorder(),
                    prefixIcon: const Icon(LucideIcons.lock),
                    suffixIcon: IconButton(
                      icon: Icon(_obscurePassword ? LucideIcons.eyeOff : LucideIcons.eye),
                      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                    ),
                  ),
                  validator: (v) {
                    if (v?.isEmpty == true) return 'Password is required';
                    if (v!.length < 6) return 'Min 6 characters';
                    return null;
                  },
                ),
                const SizedBox(height: 20),
                
                // Info box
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
                          'The fleet owner will be able to log in and manage their vehicles and devices.',
                          style: GoogleFonts.inter(fontSize: 12, color: AppColors.info),
                        ),
                      ),
                    ],
                  ),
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
                    ElevatedButton.icon(
                      onPressed: _isLoading ? null : _createFleet,
                      icon: _isLoading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(LucideIcons.plus, size: 16),
                      label: const Text('Create Fleet'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.success,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
