import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';

enum DriverApsAlertsDateFilter { today, week, month }

class DriverApsAlertsCard extends StatefulWidget {
  final int driverId;
  final int initialSleeping;
  final int initialYawning;
  final int initialRashDriving;
  final int initialOverspeed;
  final int initialNoFace;

  const DriverApsAlertsCard({
    super.key,
    required this.driverId,
    this.initialSleeping = 0,
    this.initialYawning = 0,
    this.initialRashDriving = 0,
    this.initialOverspeed = 0,
    this.initialNoFace = 0,
  });

  @override
  State<DriverApsAlertsCard> createState() => _DriverApsAlertsCardState();
}

class _DriverApsAlertsCardState extends State<DriverApsAlertsCard> {
  DriverApsAlertsDateFilter _selectedFilter = DriverApsAlertsDateFilter.week;
  DateTimeRange? _dateRange;
  late int _sleepingEvents;
  late int _yawningEvents;
  late int _rashDrivingEvents;
  late int _overspeedEvents;
  late int _noFaceEvents;
  bool _isLoading = false;

  int get _totalEvents => _sleepingEvents + _yawningEvents + _rashDrivingEvents + _overspeedEvents + _noFaceEvents;

  @override
  void initState() {
    super.initState();
    _sleepingEvents = widget.initialSleeping;
    _yawningEvents = widget.initialYawning;
    _rashDrivingEvents = widget.initialRashDriving;
    _overspeedEvents = widget.initialOverspeed;
    _noFaceEvents = widget.initialNoFace;
    _loadAlerts();
  }

  Future<void> _loadAlerts() async {
    setState(() => _isLoading = true);

    try {
      final apiClient = sl<ApiClient>();
      final String query;
      if (_dateRange != null) {
        final start = DateFormat('yyyy-MM-dd').format(_dateRange!.start);
        final end = DateFormat('yyyy-MM-dd').format(_dateRange!.end);
        query = 'start_date=$start&end_date=$end';
      } else {
        query = 'date=${_selectedFilter.name}';
      }
      final response = await apiClient.get('/driver-aps-alerts/${widget.driverId}?$query');

      if (response['success'] == true && response['data'] != null) {
        final data = response['data'];
        setState(() {
          _sleepingEvents = data['sleeping_count'] ?? 0;
          _yawningEvents = data['yawning_count'] ?? 0;
          _rashDrivingEvents = data['rash_driving_count'] ?? 0;
          _overspeedEvents = data['over_speeding_count'] ?? 0;
          _noFaceEvents = data['no_face_count'] ?? 0;
        });
      }
    } catch (e) {
      debugPrint('Error loading driver APS alerts: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _onFilterChanged(DriverApsAlertsDateFilter filter) {
    setState(() {
      _selectedFilter = filter;
      _dateRange = null;
    });
    _loadAlerts();
  }

  Future<void> _pickCustomDate() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: _dateRange ?? DateTimeRange(start: now.subtract(const Duration(days: 6)), end: now),
      firstDate: DateTime(2020),
      lastDate: now,
    );
    if (picked != null) {
      setState(() => _dateRange = picked);
      _loadAlerts();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 400,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'APS Alerts',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              _buildFilterSelector(),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _buildChart(),
          ),
          const SizedBox(height: 16),
          _buildLegend(),
        ],
      ),
    );
  }

  String _getActiveLabel() {
    if (_dateRange != null) {
      final fmt = DateFormat('d MMM');
      return '${fmt.format(_dateRange!.start)} – ${fmt.format(_dateRange!.end)}';
    }
    return _getFilterLabel(_selectedFilter);
  }

  Widget _buildFilterSelector() {
    return Theme(
      data: Theme.of(context).copyWith(
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        hoverColor: Colors.transparent,
      ),
      child: PopupMenuButton<String>(
      tooltip: '',
      onSelected: (value) {
        if (value == '_custom') {
          _pickCustomDate();
        } else {
          _onFilterChanged(DriverApsAlertsDateFilter.values.firstWhere(
            (f) => f.name == value,
          ));
        }
      },
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      offset: const Offset(0, 44),
      itemBuilder: (context) => [
        ...DriverApsAlertsDateFilter.values.map(
          (filter) => PopupMenuItem<String>(
            value: filter.name,
            child: Text(
              _getFilterLabel(filter),
              style: GoogleFonts.inter(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem<String>(
          value: '_custom',
          child: Row(
            children: [
              SvgPicture.asset('assets/icons/calendar.svg', width: 14, height: 14),
              const SizedBox(width: 8),
              Text(
                'Custom Date…',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: const Color(0xFFEBEBEB),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SvgPicture.asset('assets/icons/calendar.svg', width: 14, height: 14),
            const SizedBox(width: 8),
            Text(
              _getActiveLabel(),
              style: GoogleFonts.inter(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(width: 6),
            const Icon(
              Icons.keyboard_arrow_down,
              size: 16,
              color: AppColors.textSecondary,
            ),
          ],
        ),
      ),
    ));
  }

  String _getFilterLabel(DriverApsAlertsDateFilter filter) {
    switch (filter) {
      case DriverApsAlertsDateFilter.today:
        return 'Today';
      case DriverApsAlertsDateFilter.week:
        return 'This Week';
      case DriverApsAlertsDateFilter.month:
        return 'This Month';
    }
  }

  Widget _buildChart() {
    final hasData = _totalEvents > 0;
    final overspeedRashEvents = _rashDrivingEvents + _overspeedEvents;
    return Stack(
      alignment: Alignment.center,
      children: [
        PieChart(
          PieChartData(
            sectionsSpace: 3,
            centerSpaceRadius: 55,
            sections: hasData
                ? [
                    PieChartSectionData(
                      value: _noFaceEvents.toDouble(),
                      color: AppColors.chartOrange,
                      radius: 30,
                      showTitle: false,
                    ),
                    PieChartSectionData(
                      value: _yawningEvents.toDouble(),
                      color: AppColors.chartRed,
                      radius: 30,
                      showTitle: false,
                    ),
                    PieChartSectionData(
                      value: _sleepingEvents.toDouble(),
                      color: AppColors.primary,
                      radius: 30,
                      showTitle: false,
                    ),
                    PieChartSectionData(
                      value: overspeedRashEvents.toDouble(),
                      color: AppColors.warning,
                      radius: 30,
                      showTitle: false,
                    ),
                  ]
                : [
                    PieChartSectionData(
                      value: 1,
                      color: AppColors.border,
                      radius: 30,
                      showTitle: false,
                    ),
                  ],
          ),
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Total Events',
              style: GoogleFonts.inter(
                fontSize: 10,
                color: AppColors.textSecondary,
              ),
            ),
            Text(
              '$_totalEvents',
              style: GoogleFonts.inter(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildLegend() {
    final overspeedRashEvents = _rashDrivingEvents + _overspeedEvents;
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: _buildLegendItem(AppColors.chartOrange, '$_noFaceEvents', 'No Face/Distractions')),
            Expanded(child: _buildLegendItem(AppColors.chartRed, '$_yawningEvents', 'Drowsy/Fatigue/Yawning')),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _buildLegendItem(AppColors.primary, '$_sleepingEvents', 'Sleeping/Looking Down')),
            Expanded(child: _buildLegendItem(AppColors.warning, '$overspeedRashEvents', 'Overspeed/Rash Driving')),
          ],
        ),
      ],
    );
  }

  Widget _buildLegendItem(Color color, String value, String label) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 9,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
