import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';

enum VehicleApsAlertsDateFilter { today, week, month }

class VehicleApsAlertsCard extends StatefulWidget {
  final int vehicleId;
  final int initialFatigue;
  final int initialSleep;
  final int initialOverspeed;
  final int initialDistraction;
  final int initialNoFace;

  const VehicleApsAlertsCard({
    super.key,
    required this.vehicleId,
    this.initialFatigue = 0,
    this.initialSleep = 0,
    this.initialOverspeed = 0,
    this.initialDistraction = 0,
    this.initialNoFace = 0,
  });

  @override
  State<VehicleApsAlertsCard> createState() => _VehicleApsAlertsCardState();
}

class _VehicleApsAlertsCardState extends State<VehicleApsAlertsCard> {
  VehicleApsAlertsDateFilter _selectedFilter = VehicleApsAlertsDateFilter.today;
  late int _fatigueEvents;
  late int _sleepEvents;
  late int _overspeedEvents;
  late int _distractionEvents;
  late int _noFaceEvents;
  bool _isLoading = false;

  int get _totalEvents => _fatigueEvents + _sleepEvents + _overspeedEvents + _distractionEvents + _noFaceEvents;

  @override
  void initState() {
    super.initState();
    _fatigueEvents = widget.initialFatigue;
    _sleepEvents = widget.initialSleep;
    _overspeedEvents = widget.initialOverspeed;
    _distractionEvents = widget.initialDistraction;
    _noFaceEvents = widget.initialNoFace;
    _loadAlerts();
  }

  Future<void> _loadAlerts() async {
    setState(() => _isLoading = true);

    try {
      final apiClient = sl<ApiClient>();
      final dateParam = _selectedFilter.name;
      final response = await apiClient.get('/aps-alerts/${widget.vehicleId}?date=$dateParam');

      if (response != null) {
        setState(() {
          _fatigueEvents = response['fatigue_events'] ?? 0;
          _sleepEvents = response['sleep_events'] ?? 0;
          _overspeedEvents = response['overspeed_events'] ?? 0;
          _distractionEvents = response['distraction_events'] ?? 0;
          _noFaceEvents = response['no_face_events'] ?? 0;
        });
      }
    } catch (e) {
      debugPrint('Error loading vehicle APS alerts: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _onFilterChanged(VehicleApsAlertsDateFilter filter) {
    if (filter != _selectedFilter) {
      setState(() => _selectedFilter = filter);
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

  Widget _buildFilterSelector() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<VehicleApsAlertsDateFilter>(
          value: _selectedFilter,
          isDense: true,
          icon: const Icon(
            Icons.keyboard_arrow_down,
            size: 18,
            color: AppColors.textSecondary,
          ),
          style: GoogleFonts.inter(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
          items: VehicleApsAlertsDateFilter.values.map((filter) {
            return DropdownMenuItem<VehicleApsAlertsDateFilter>(
              value: filter,
              child: Text(_getFilterLabel(filter)),
            );
          }).toList(),
          onChanged: (value) {
            if (value != null) {
              _onFilterChanged(value);
            }
          },
        ),
      ),
    );
  }

  String _getFilterLabel(VehicleApsAlertsDateFilter filter) {
    switch (filter) {
      case VehicleApsAlertsDateFilter.today:
        return 'Today';
      case VehicleApsAlertsDateFilter.week:
        return 'This Week';
      case VehicleApsAlertsDateFilter.month:
        return 'This Month';
    }
  }

  Widget _buildChart() {
    final hasData = _totalEvents > 0;
    final noFaceDistractionEvents = _noFaceEvents + _distractionEvents;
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
                      value: noFaceDistractionEvents.toDouble(),
                      color: AppColors.apsEventNoFace,
                      radius: 30,
                      showTitle: false,
                    ),
                    PieChartSectionData(
                      value: _fatigueEvents.toDouble(),
                      color: AppColors.apsEventFatigue,
                      radius: 30,
                      showTitle: false,
                    ),
                    PieChartSectionData(
                      value: _sleepEvents.toDouble(),
                      color: AppColors.apsEventSleep,
                      radius: 30,
                      showTitle: false,
                    ),
                    PieChartSectionData(
                      value: _overspeedEvents.toDouble(),
                      color: AppColors.apsEventOverspeed,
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
    final noFaceDistractionEvents = _noFaceEvents + _distractionEvents;
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: _buildLegendItem(AppColors.apsEventNoFace, '$noFaceDistractionEvents', 'No Face/Distractions')),
            Expanded(child: _buildLegendItem(AppColors.apsEventFatigue, '$_fatigueEvents', 'Drowsy/Fatigue/Yawning')),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _buildLegendItem(AppColors.apsEventSleep, '$_sleepEvents', 'Sleeping/Looking Down')),
            Expanded(child: _buildLegendItem(AppColors.apsEventOverspeed, '$_overspeedEvents', 'Overspeed/Rash Driving')),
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
