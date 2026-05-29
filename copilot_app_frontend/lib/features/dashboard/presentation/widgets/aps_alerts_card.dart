import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/dashboard_stats.dart';

enum ApsAlertsDateFilter { today, week, month }

class ApsAlertsCard extends StatefulWidget {
  final ApsAlerts initialAlerts;
  final int? ownerId;

  const ApsAlertsCard({
    super.key,
    required this.initialAlerts,
    this.ownerId,
  });

  @override
  State<ApsAlertsCard> createState() => _ApsAlertsCardState();
}

class _ApsAlertsCardState extends State<ApsAlertsCard> {
  ApsAlertsDateFilter _selectedFilter = ApsAlertsDateFilter.today;
  late ApsAlerts _alerts;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _alerts = widget.initialAlerts;
    _loadAlerts();
  }

  Future<void> _loadAlerts() async {
    setState(() => _isLoading = true);
    
    try {
      final apiClient = sl<ApiClient>();
      final dateParam = _selectedFilter.name;
      
      // Build URL with optional owner_id for admin viewing fleet owner's dashboard
      String url = '/aps-alerts?date=$dateParam';
      if (widget.ownerId != null) {
        url += '&owner_id=${widget.ownerId}';
      }
      
      final response = await apiClient.get(url);
      
      if (response != null) {
        setState(() {
          _alerts = ApsAlerts(
            totalEvents: response['total_events'] ?? 0,
            fatigueEvents: response['fatigue_events'] ?? 0,
            sleepEvents: response['sleep_events'] ?? 0,
            overspeedEvents: response['overspeed_events'] ?? 0,
            distractionEvents: response['distraction_events'] ?? 0,
            noFaceEvents: response['no_face_events'] ?? 0,
          );
        });
      }
    } catch (e) {
      debugPrint('Error loading APS alerts: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _onFilterChanged(ApsAlertsDateFilter filter) {
    if (filter != _selectedFilter) {
      setState(() => _selectedFilter = filter);
      _loadAlerts();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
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
          const SizedBox(height: 20),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: _buildDonutChart(),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        flex: 2,
                        child: _buildLegend(),
                      ),
                    ],
                  ),
          ),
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
        child: DropdownButton<ApsAlertsDateFilter>(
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
          items: ApsAlertsDateFilter.values.map((filter) {
            return DropdownMenuItem<ApsAlertsDateFilter>(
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

  String _getFilterLabel(ApsAlertsDateFilter filter) {
    switch (filter) {
      case ApsAlertsDateFilter.today:
        return 'Today';
      case ApsAlertsDateFilter.week:
        return 'This Week';
      case ApsAlertsDateFilter.month:
        return 'This Month';
    }
  }

  Widget _buildDonutChart() {
    final hasData = _alerts.totalEvents > 0;
    final noFaceDistractionEvents =
        _alerts.noFaceEvents + _alerts.distractionEvents;
    return Stack(
      alignment: Alignment.center,
      children: [
        PieChart(
          PieChartData(
            sectionsSpace: 2,
            centerSpaceRadius: 50,
            sections: hasData
                ? [
                    PieChartSectionData(
                      value: noFaceDistractionEvents.toDouble(),
                      color: AppColors.apsEventNoFace,
                      radius: 30,
                      showTitle: false,
                    ),
                    PieChartSectionData(
                      value: _alerts.fatigueEvents.toDouble(),
                      color: AppColors.apsEventFatigue,
                      radius: 30,
                      showTitle: false,
                    ),
                    PieChartSectionData(
                      value: _alerts.sleepEvents.toDouble(),
                      color: AppColors.apsEventSleep,
                      radius: 30,
                      showTitle: false,
                    ),
                    PieChartSectionData(
                      value: _alerts.overspeedEvents.toDouble(),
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
              _alerts.totalEvents.toString(),
              style: GoogleFonts.inter(
                fontSize: 24,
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
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _buildLegendItem(
          color: AppColors.apsEventNoFace,
          label: 'No Face/Distractions',
          value: _alerts.noFaceEvents + _alerts.distractionEvents,
        ),
        const SizedBox(height: 12),
        _buildLegendItem(
          color: AppColors.apsEventFatigue,
          label: 'Drowsy/Fatigue/Yawning',
          value: _alerts.fatigueEvents,
        ),
        const SizedBox(height: 12),
        _buildLegendItem(
          color: AppColors.apsEventSleep,
          label: 'Sleeping/Looking Down',
          value: _alerts.sleepEvents,
        ),
        const SizedBox(height: 12),
        _buildLegendItem(
          color: AppColors.apsEventOverspeed,
          label: 'Overspeed/Rash Driving',
          value: _alerts.overspeedEvents,
        ),
      ],
    );
  }

  Widget _buildLegendItem({
    required Color color,
    required String label,
    required int value,
  }) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value.toString(),
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 10,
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
