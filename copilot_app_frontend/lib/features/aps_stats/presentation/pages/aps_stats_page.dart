import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../vehicles/data/models/vehicle_model.dart';
import '../../../vehicles/domain/repositories/vehicle_repository.dart';
import '../../domain/entities/aps_stats.dart';
import '../bloc/aps_stats_cubit.dart';
import '../widgets/high_risk_driving_window_row.dart';

class ApsStatsPage extends StatelessWidget {
  final int? initialVehicleId;
  
  const ApsStatsPage({super.key, this.initialVehicleId});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => sl<ApsStatsCubit>()..loadApsStats(vehicleId: initialVehicleId),
      child: ApsStatsView(initialVehicleId: initialVehicleId),
    );
  }
}

class ApsStatsView extends StatefulWidget {
  final int? initialVehicleId;
  
  const ApsStatsView({super.key, this.initialVehicleId});

  @override
  State<ApsStatsView> createState() => _ApsStatsViewState();
}

class _ApsStatsViewState extends State<ApsStatsView> {
  String _selectedDateFilter = 'Today';
  DateTimeRange? _dateRange;
  String _selectedAnalysisType = 'Events'; // 'Events' or 'Speed'
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final LayerLink _layerLink = LayerLink();
  OverlayEntry? _overlayEntry;
  
  List<VehicleModel> _allVehicles = [];
  List<VehicleModel> _filteredVehicles = [];
  VehicleModel? _selectedVehicle;
  bool _isLoadingVehicles = false;

  // Helper methods for filter conversion
  String _filterToDisplay(String filter) {
    switch (filter) {
      case 'today': return 'Today';
      case 'week': return 'This Week';
      case 'month': return 'This Month';
      default: return 'Today';
    }
  }

  String _displayToFilter(String display) {
    switch (display) {
      case 'Today': return 'today';
      case 'This Week': return 'week';
      case 'This Month': return 'month';
      default: return 'today';
    }
  }


  @override
  void initState() {
    super.initState();
    _loadVehicles();
    _searchFocusNode.addListener(_onFocusChange);
    
    // If initialVehicleId is provided, pre-select that vehicle after loading
    if (widget.initialVehicleId != null) {
      _preSelectVehicle(widget.initialVehicleId!);
    }
  }
  
  Future<void> _preSelectVehicle(int vehicleId) async {
    // Wait for vehicles to load
    await Future.delayed(const Duration(milliseconds: 500));
    if (_allVehicles.isNotEmpty) {
      final vehicle = _allVehicles.where((v) => v.id == vehicleId).firstOrNull;
      if (vehicle != null && mounted) {
        setState(() {
          _selectedVehicle = vehicle;
          _searchController.text = '${vehicle.vehicleName} (${vehicle.plateNumber})';
        });
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.removeListener(_onFocusChange);
    _searchFocusNode.dispose();
    _removeOverlay();
    super.dispose();
  }

  void _onFocusChange() {
    if (_searchFocusNode.hasFocus && _filteredVehicles.isNotEmpty) {
      _showOverlay();
    } else if (!_searchFocusNode.hasFocus) {
      Future.delayed(const Duration(milliseconds: 200), () {
        _removeOverlay();
      });
    }
  }

  Future<void> _loadVehicles() async {
    setState(() => _isLoadingVehicles = true);
    try {
      final repository = sl<VehicleRepository>();
      final result = await repository.getVehicles(page: 1, limit: 100);
      result.fold(
        (failure) => debugPrint('Failed to load vehicles: ${failure.message}'),
        (vehicles) {
          setState(() {
            _allVehicles = vehicles;
            _filteredVehicles = vehicles;
          });
        },
      );
    } catch (e) {
      debugPrint('Error loading vehicles: $e');
    } finally {
      setState(() => _isLoadingVehicles = false);
    }
  }

  void _filterVehicles(String query) {
    setState(() {
      if (query.isEmpty) {
        _filteredVehicles = _allVehicles;
      } else {
        _filteredVehicles = _allVehicles.where((v) {
          final nameLower = v.vehicleName.toLowerCase();
          final plateLower = v.plateNumber.toLowerCase();
          final queryLower = query.toLowerCase();
          return nameLower.contains(queryLower) || 
                 plateLower.contains(queryLower) ||
                 v.id.toString().contains(query);
        }).toList();
      }
    });
    if (_searchFocusNode.hasFocus && _filteredVehicles.isNotEmpty) {
      _showOverlay();
    } else {
      _removeOverlay();
    }
  }

  void _selectVehicle(VehicleModel vehicle) {
    setState(() {
      _selectedVehicle = vehicle;
      _searchController.text = '${vehicle.vehicleName} (${vehicle.plateNumber})';
    });
    _removeOverlay();
    _searchFocusNode.unfocus();
    context.read<ApsStatsCubit>().searchVehicle(
      vehicle.vehicleName,
      vehicleId: vehicle.id,
    );
  }

  void _clearSelection() {
    setState(() {
      _selectedVehicle = null;
      _searchController.clear();
      _filteredVehicles = _allVehicles;
    });
    context.read<ApsStatsCubit>().clearVehicleFilter();
  }

  void _showOverlay() {
    _removeOverlay();
    _overlayEntry = _createOverlayEntry();
    Overlay.of(context).insert(_overlayEntry!);
  }

  void _removeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  OverlayEntry _createOverlayEntry() {
    final renderBox = context.findRenderObject() as RenderBox?;
    final size = renderBox?.size ?? Size.zero;

    return OverlayEntry(
      builder: (context) => Stack(
        children: [
          // Tap outside to dismiss
          Positioned.fill(
            child: GestureDetector(
              onTap: _removeOverlay,
              behavior: HitTestBehavior.translucent,
              child: Container(color: Colors.transparent),
            ),
          ),
          Positioned(
            width: 350,
            child: CompositedTransformFollower(
              link: _layerLink,
              showWhenUnlinked: false,
              offset: const Offset(0, 48),
              child: Material(
                elevation: 8,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  constraints: const BoxConstraints(maxHeight: 250),
                  decoration: BoxDecoration(
                    color: AppColors.cardBackground,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.border),
                  ),
              child: _filteredVehicles.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'No vehicles found',
                        style: GoogleFonts.inter(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: EdgeInsets.zero,
                      shrinkWrap: true,
                      itemCount: _filteredVehicles.length,
                      itemBuilder: (context, index) {
                        final vehicle = _filteredVehicles[index];
                        return InkWell(
                          onTap: () => _selectVehicle(vehicle),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              border: index < _filteredVehicles.length - 1
                                  ? Border(
                                      bottom: BorderSide(
                                        color: AppColors.border.withValues(alpha: 0.5),
                                      ),
                                    )
                                  : null,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: AppColors.primary.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Icon(
                                    LucideIcons.truck,
                                    size: 18,
                                    color: AppColors.primary,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        vehicle.vehicleName,
                                        style: GoogleFonts.inter(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      Text(
                                        vehicle.plateNumber,
                                        style: GoogleFonts.inter(
                                          fontSize: 11,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '#${vehicle.id}',
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ),
        ),
      ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.background,
      child: BlocBuilder<ApsStatsCubit, ApsStatsState>(
        builder: (context, state) {
          if (state is ApsStatsLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state is ApsStatsError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    state.message,
                    style: GoogleFonts.inter(color: AppColors.error),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () {
                      context.read<ApsStatsCubit>().loadApsStats();
                    },
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }

          final loadedState = state is ApsStatsLoaded ? state : null;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                _buildSearchAndFilter(context),
                const SizedBox(height: 24),
                _buildMainContent(loadedState),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildSearchAndFilter(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 750;
        final searchBox = CompositedTransformTarget(
          link: _layerLink,
          child: Container(
            height: 44,
            constraints: const BoxConstraints(maxWidth: 350),
            decoration: BoxDecoration(
              color: AppColors.cardBackground,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: _searchFocusNode.hasFocus ? AppColors.primary : AppColors.border,
              ),
            ),
            child: Row(
              children: [
                const SizedBox(width: 12),
                _isLoadingVehicles
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(
                        LucideIcons.search,
                        size: 18,
                        color: AppColors.textSecondary,
                      ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    focusNode: _searchFocusNode,
                    cursorColor: AppColors.primary,
                    decoration: InputDecoration(
                      hintText: 'Search vehicles by name or plate...',
                      hintStyle: GoogleFonts.inter(
                        fontSize: 14,
                        color: AppColors.textSecondary,
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      contentPadding: EdgeInsets.zero,
                      isDense: true,
                    ),
                    onChanged: _filterVehicles,
                  ),
                ),
                if (_selectedVehicle != null)
                  IconButton(
                    icon: const Icon(LucideIcons.x, size: 16, color: AppColors.textSecondary),
                    onPressed: _clearSelection,
                  ),
              ],
            ),
          ),
        );

        final filtersRow = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildAnalysisTypeSelector(),
            const SizedBox(width: 16),
            _buildDateFilterDropdown(context),
          ],
        );

        if (isNarrow) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: searchBox),
                  if (_selectedVehicle != null) ...[
                    const SizedBox(width: 8),
                    _buildVehicleTag(),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 48,
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8E8E8),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Row(
                        children: [
                          Expanded(child: _buildAnalysisTypeButton('Events', 'assets/icons/warning.svg', 'Critical Events', expanded: true)),
                          Expanded(child: _buildAnalysisTypeButton('Speed', 'assets/icons/speed-meter.svg', 'Speed & Acc', expanded: true)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _buildDateFilterDropdown(context),
                ],
              ),
            ],
          );
        }

        return Row(
          children: [
            searchBox,
            if (_selectedVehicle != null) ...[
              const SizedBox(width: 8),
              _buildVehicleTag(),
            ],
            const SizedBox(width: 16),
            _buildAnalysisTypeSelector(),
            const Spacer(flex: 2),
            _buildDateFilterDropdown(context),
          ],
        );
      },
    );
  }

  Widget _buildVehicleTag() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(LucideIcons.truck, size: 14, color: AppColors.primary),
          const SizedBox(width: 6),
          Text(
            _selectedVehicle!.plateNumber,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnalysisTypeSelector() {
    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFE8E8E8),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildAnalysisTypeButton('Events', 'assets/icons/warning.svg', 'Critical Events'),
          _buildAnalysisTypeButton('Speed', 'assets/icons/speed-meter.svg', 'Speed & Acceleration'),
        ],
      ),
    );
  }

  Widget _buildAnalysisTypeButton(String type, String iconPath, String label, {bool expanded = false}) {
    final isSelected = _selectedAnalysisType == type;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedAnalysisType = type;
        });
      },
      child: Container(
        height: 40,
        padding: EdgeInsets.symmetric(horizontal: expanded ? 8 : 20),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: expanded ? MainAxisAlignment.center : MainAxisAlignment.start,
          children: [
            SvgPicture.asset(
              iconPath,
              width: 16,
              height: 16,
              colorFilter: ColorFilter.mode(
                isSelected ? Colors.white : AppColors.textSecondary,
                BlendMode.srcIn,
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: isSelected ? Colors.white : AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _activeDateLabel() {
    if (_dateRange != null) {
      final fmt = DateFormat('d MMM');
      return '${fmt.format(_dateRange!.start)} – ${fmt.format(_dateRange!.end)}';
    }
    return _selectedDateFilter;
  }

  Future<void> _pickCustomDateRange(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: _dateRange ??
          DateTimeRange(start: now.subtract(const Duration(days: 6)), end: now),
      firstDate: DateTime(2020),
      lastDate: now,
    );
    if (picked != null && context.mounted) {
      final start = DateFormat('yyyy-MM-dd').format(picked.start);
      final end = DateFormat('yyyy-MM-dd').format(picked.end);
      setState(() => _dateRange = picked);
      context.read<ApsStatsCubit>().changeDateRange(start, end);
    }
  }

  Widget _buildDateFilterDropdown(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        hoverColor: Colors.transparent,
      ),
      child: PopupMenuButton<String>(
        tooltip: '',
        offset: const Offset(0, 44),
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        onSelected: (value) {
          if (value == '_custom') {
            _pickCustomDateRange(context);
          } else {
            setState(() {
              _selectedDateFilter = value;
              _dateRange = null;
            });
            context.read<ApsStatsCubit>().changeDateFilter(_displayToFilter(value));
          }
        },
        itemBuilder: (context) => [
          ...['Today', 'This Week', 'This Month'].map(
            (o) => PopupMenuItem<String>(
              value: o,
              child: Text(o, style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary)),
            ),
          ),
          const PopupMenuDivider(),
          PopupMenuItem<String>(
            value: '_custom',
            child: Row(
              children: [
                SvgPicture.asset('assets/icons/calendar.svg', width: 14, height: 14),
                const SizedBox(width: 8),
                Text('Custom Date…', style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary)),
              ],
            ),
          ),
        ],
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: const Color(0xFFEBEBEB),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SvgPicture.asset('assets/icons/calendar.svg', width: 14, height: 14),
              const SizedBox(width: 8),
              Text(
                _activeDateLabel(),
                style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(width: 6),
              const Icon(Icons.keyboard_arrow_down, size: 16, color: AppColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDropdown(String label) {
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(width: 8),
          const Icon(
            Icons.keyboard_arrow_down,
            color: AppColors.textSecondary,
          ),
        ],
      ),
    );
  }

  Widget _buildMainContent(ApsStatsLoaded? state) {
    if (_selectedAnalysisType == 'Events') {
      return _buildEventsAnalysisContent(state);
    } else {
      return _buildSpeedAnalysisContent(state);
    }
  }

  Widget _buildEventsAnalysisContent(ApsStatsLoaded? state) {
    final alertsData = state?.alertsData ?? state?.stats;
    final riskData = state?.riskData ?? state?.stats;
    final criticalEventsData = state?.criticalEventsData ?? state?.stats;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 700;
        final alertsCardWidth = isNarrow
            ? constraints.maxWidth
            : (constraints.maxWidth - 24) / 2;
        final alertsCard = _buildApsAlertsCard(
          alertsData?.alerts,
          state?.alertsFilter ?? 'today',
          compact: alertsCardWidth < 380,
        );
        final riskCard = _buildRiskAnalysisCard(riskData?.riskAnalysis ?? [], state?.riskFilter ?? 'today');
        return Column(
          children: [
            _buildCriticalEventsBarChart(
              criticalEventsData?.criticalEventsChart ?? [],
              state?.criticalEventsFilter ?? 'today',
            ),
            const SizedBox(height: 24),
            if (isNarrow)
              Column(
                children: [
                  alertsCard,
                  const SizedBox(height: 24),
                  riskCard,
                ],
              )
            else
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: alertsCard),
                    const SizedBox(width: 24),
                    Expanded(child: riskCard),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildSpeedAnalysisContent(ApsStatsLoaded? state) {
    final speedData = state?.speedData ?? state?.stats;
    final riskData = state?.riskData ?? state?.stats;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 700;
        final graphCard = _buildAccelerationGraphCard(speedData?.speedAnalysis);
        final analysisCard = _buildHighRiskDrivingWindowCard(riskData?.riskAnalysis ?? []);
        final statsCard = _buildAccelerationDataStatsCard(speedData?.speedAnalysis);

        if (isNarrow) {
          return Column(
            children: [
              graphCard,
              const SizedBox(height: 24),
              analysisCard,
              const SizedBox(height: 24),
              statsCard,
            ],
          );
        }
        return Column(
          children: [
            // Full-width Acceleration Graph on top
            graphCard,
            const SizedBox(height: 24),
            // Risk Analysis and Stats side by side below, same height
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: analysisCard),
                  const SizedBox(width: 24),
                  Expanded(child: statsCard),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCriticalEventsBarChart(List<CriticalEventPoint> chartData, String currentFilter) {
    // Colors matching the design
    const colorFatigue = Color(0xFFE53935); // Red
    const colorOverspeed = Color(0xFFFF9800); // Orange  
    const colorDistraction = Color(0xFF3F51B5); // Blue/Indigo
    const colorSleep = Color(0xFF9C27B0); // Purple
    const colorNoFace = Color(0xFF4CAF50); // Green

    // Find max value for scaling - use the maximum of count or sum of individual events
    int maxValue = 10;
    if (chartData.isNotEmpty) {
      for (final e in chartData) {
        final sumOfEvents = e.fatigue + e.overspeed + e.distraction + e.sleep + e.noFace;
        final effectiveMax = e.count > sumOfEvents ? e.count : sumOfEvents;
        if (effectiveMax > maxValue) {
          maxValue = effectiveMax;
        }
      }
    }
    // Calculate maxY with 20% headroom, rounded up to nice number
    final rawMaxY = maxValue * 1.2;
    final double maxY;
    if (rawMaxY <= 20) {
      maxY = 20;
    } else if (rawMaxY <= 50) {
      maxY = 50;
    } else if (rawMaxY <= 100) {
      maxY = 100;
    } else if (rawMaxY <= 200) {
      maxY = 200;
    } else {
      // For very large values, round up to nearest 100
      maxY = ((rawMaxY / 100).ceil() * 100).toDouble();
    }

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Critical Events Over Time',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 24),
          if (chartData.isEmpty || chartData.every((e) => e.count == 0))
            SizedBox(
              height: 200,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(LucideIcons.barChart2, size: 48, color: AppColors.border),
                    const SizedBox(height: 12),
                    Text(
                      'No events recorded',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Try selecting a different date range',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: AppColors.textSecondary.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
          SizedBox(
            height: 250,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: maxY > 0 ? maxY : 10,
                barTouchData: BarTouchData(
                  enabled: true,
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (group) => AppColors.textPrimary,
                    tooltipPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    tooltipMargin: 8,
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      if (groupIndex >= chartData.length) return null;
                      final data = chartData[groupIndex];
                      return BarTooltipItem(
                        '${data.timeframe}\nTotal: ${data.count}\nFatigue: ${data.fatigue}\nOverspeed: ${data.overspeed}\nDistraction: ${data.distraction}\nSleep: ${data.sleep}\nNo Face: ${data.noFace}',
                        GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: Colors.white,
                        ),
                      );
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  show: true,
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        if (value.toInt() < chartData.length) {
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              chartData[value.toInt()].timeframe,
                              style: GoogleFonts.inter(
                                fontSize: 9,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          );
                        }
                        return const SizedBox();
                      },
                      reservedSize: 30,
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 35,
                      interval: maxY > 0 ? maxY / 5 : 2,
                      getTitlesWidget: (value, meta) {
                        return Text(
                          value.toInt().toString(),
                          style: GoogleFonts.inter(
                            fontSize: 9,
                            color: AppColors.textSecondary,
                          ),
                        );
                      },
                    ),
                  ),
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: maxY > 0 ? maxY / 5 : 2,
                  getDrawingHorizontalLine: (value) {
                    return FlLine(
                      color: AppColors.border,
                      strokeWidth: 1,
                    );
                  },
                ),
                borderData: FlBorderData(show: false),
                barGroups: chartData.asMap().entries.map((entry) {
                  final data = entry.value;
                  // Calculate cumulative heights for stacking
                  final fatigueEnd = data.fatigue.toDouble();
                  final overspeedEnd = fatigueEnd + data.overspeed;
                  final distractionEnd = overspeedEnd + data.distraction;
                  final sleepEnd = distractionEnd + data.sleep;
                  final noFaceEnd = sleepEnd + data.noFace;
                  
                  return BarChartGroupData(
                    x: entry.key,
                    barRods: [
                      BarChartRodData(
                        toY: data.count.toDouble(),
                        width: 20,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                        rodStackItems: [
                          BarChartRodStackItem(0, fatigueEnd, colorFatigue),
                          BarChartRodStackItem(fatigueEnd, overspeedEnd, colorOverspeed),
                          BarChartRodStackItem(overspeedEnd, distractionEnd, colorDistraction),
                          BarChartRodStackItem(distractionEnd, sleepEnd, colorSleep),
                          BarChartRodStackItem(sleepEnd, noFaceEnd, colorNoFace),
                        ],
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChartLegendItem(Color color, String label) {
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
        const SizedBox(width: 6),
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 11,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  // Speed thresholds for driving behavior zones
  static const double _safeThreshold = 75.0;
  static const double _cautionThreshold = 100.0;

  // Driving zone colors matching the design
  static const Color _safeColor = Color(0xFF2E7D32);       // Dark green
  static const Color _cautionColor = Color(0xFFF9A825);     // Orange/amber
  static const Color _rashColor = Color(0xFFD32F2F);        // Red

  // Classify a speed value into a driving zone index: 0=safe, 1=cautious, 2=rash
  int _speedZone(double speed) {
    if (speed <= _safeThreshold) return 0;
    if (speed <= _cautionThreshold) return 1;
    return 2;
  }

  Color _zoneColor(int zone) {
    switch (zone) {
      case 0: return _safeColor;
      case 1: return _cautionColor;
      case 2: return _rashColor;
      default: return _safeColor;
    }
  }

  // Build colored line segments from speed data.
  // Each segment is a continuous run of points within the same speed zone,
  // with interpolated boundary points at zone transitions.
  List<LineChartBarData> _buildZoneLines(List<SpeedDataPoint> speedPoints) {
    if (speedPoints.isEmpty) {
      return [
        LineChartBarData(
          spots: [const FlSpot(0, 0)],
          isCurved: true,
          color: _safeColor,
          barWidth: 3,
          dotData: const FlDotData(show: false),
        ),
      ];
    }

    final segments = <LineChartBarData>[];
    var currentSegment = <FlSpot>[];
    var currentZone = _speedZone(speedPoints.first.speed);

    for (var i = 0; i < speedPoints.length; i++) {
      final x = i.toDouble();
      final y = speedPoints[i].speed;
      final zone = _speedZone(y);

      if (i > 0 && zone != currentZone) {
        // Interpolate the boundary point between previous and current
        final prevX = (i - 1).toDouble();
        final prevY = speedPoints[i - 1].speed;
        final threshold = zone > currentZone ? _zoneThreshold(currentZone, zone) : _zoneThreshold(zone, currentZone);
        final t = (threshold - prevY) / (y - prevY);
        final boundaryX = prevX + t * (x - prevX);

        // Close current segment at the boundary
        currentSegment.add(FlSpot(boundaryX, threshold));
        if (currentSegment.length >= 2) {
          segments.add(_makeSegmentLine(currentSegment, currentZone));
        }

        // Start new segment from the boundary
        currentSegment = [FlSpot(boundaryX, threshold)];

        // If crossing two zones at once (e.g. safe -> rash), add intermediate segment
        if ((zone - currentZone).abs() > 1) {
          final midThreshold = zone > currentZone ? _cautionThreshold : _safeThreshold;
          final midZone = 1; // cautious
          final t2 = (midThreshold - prevY) / (y - prevY);
          final midX = prevX + t2 * (x - prevX);
          currentSegment.add(FlSpot(midX, midThreshold));
          segments.add(_makeSegmentLine(currentSegment, midZone));
          currentSegment = [FlSpot(midX, midThreshold)];
        }

        currentZone = zone;
      }

      currentSegment.add(FlSpot(x, y));
    }

    // Add final segment
    if (currentSegment.length >= 2) {
      segments.add(_makeSegmentLine(currentSegment, currentZone));
    }

    return segments.isEmpty
        ? [
            LineChartBarData(
              spots: [const FlSpot(0, 0)],
              isCurved: true,
              color: _safeColor,
              barWidth: 3,
              dotData: const FlDotData(show: false),
            ),
          ]
        : segments;
  }

  double _zoneThreshold(int lowerZone, int upperZone) {
    if (lowerZone == 0 && upperZone == 1) return _safeThreshold;
    if (lowerZone == 1 && upperZone == 2) return _cautionThreshold;
    if (lowerZone == 0 && upperZone == 2) return _safeThreshold;
    return _safeThreshold;
  }

  LineChartBarData _makeSegmentLine(List<FlSpot> spots, int zone) {
    return LineChartBarData(
      spots: List.from(spots),
      isCurved: true,
      curveSmoothness: 0.4,
      color: _zoneColor(zone),
      barWidth: 3,
      isStrokeCapRound: true,
      dotData: const FlDotData(show: false),
      belowBarData: BarAreaData(show: false),
    );
  }

  // Legend item widget for acceleration graph zones
  Widget _buildZoneLegendItem(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  // Acceleration Graph - Line chart for Speed & Acceleration tab
  Widget _buildAccelerationGraphCard(SpeedAnalysis? speedData) {
    final speedPoints = speedData?.speedData ?? [];

    // Calculate max Y for chart
    final maxSpeed = speedPoints.isEmpty
        ? 150.0
        : speedPoints.map((e) => e.speed).reduce((a, b) => a > b ? a : b);
    final maxY = ((maxSpeed * 1.2) / 25).ceil() * 25.0;

    final lineBars = _buildZoneLines(speedPoints);

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Acceleration Graph',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 350,
            child: LineChart(
              LineChartData(
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: 25,
                  getDrawingHorizontalLine: (value) {
                    return FlLine(
                      color: AppColors.border,
                      strokeWidth: 1,
                      dashArray: [5, 5],
                    );
                  },
                ),
                titlesData: FlTitlesData(
                  show: true,
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: speedPoints.length > 6
                          ? (speedPoints.length / 6).ceilToDouble()
                          : 1,
                      getTitlesWidget: (value, meta) {
                        final index = value.toInt();
                        if (index >= 0 && index < speedPoints.length) {
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              speedPoints[index].timeframe,
                              style: GoogleFonts.inter(
                                fontSize: 9,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          );
                        }
                        return const SizedBox();
                      },
                      reservedSize: 30,
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 60,
                      interval: 25,
                      getTitlesWidget: (value, meta) {
                        return Text(
                          '${value.toInt()} km/h',
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            color: AppColors.textSecondary,
                          ),
                        );
                      },
                    ),
                  ),
                  topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                ),
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipItems: (touchedSpots) {
                      return touchedSpots.map((spot) {
                        final index = spot.x.round();
                        final timeframe = (index >= 0 && index < speedPoints.length)
                            ? speedPoints[index].timeframe
                            : '';
                        return LineTooltipItem(
                          '${timeframe}\n${spot.y.toStringAsFixed(1)} km/h',
                          GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        );
                      }).toList();
                    },
                  ),
                ),
                borderData: FlBorderData(show: false),
                minX: 0,
                maxX: speedPoints.isEmpty
                    ? 5
                    : (speedPoints.length - 1).toDouble(),
                minY: 0,
                maxY: maxY > 0 ? maxY : 150,
                lineBarsData: lineBars,
              ),
            ),
          ),
          const SizedBox(height: 24),
          // Legend
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildZoneLegendItem(_safeColor, 'Safe Driving'),
              _buildZoneLegendItem(_cautionColor, 'Cautious Driving'),
              _buildZoneLegendItem(_rashColor, 'Rash Driving'),
            ],
          ),
        ],
      ),
    );
  }

  // High-risk driving window card - Speed & Acceleration tab
  Widget _buildHighRiskDrivingWindowCard(List<RiskTimeframe> riskData) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: title + static Live pill
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'High-risk driving window',
                style: GoogleFonts.inter(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              _buildLivePill(),
            ],
          ),
          const SizedBox(height: 24),
          if (riskData.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'No data for this period',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                ),
              ),
            )
          else
            ...riskData.map((d) => Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: _buildRiskWindowRow(d),
                )),
        ],
      ),
    );
  }

  Widget _buildLivePill() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: _safeColor.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              color: _safeColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            'Live',
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: _safeColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRiskWindowRow(RiskTimeframe data) {
    return HighRiskDrivingWindowRow(
      data: data,
      highColor: _rashColor,
      lowColor: _safeColor,
      trackColor: AppColors.border,
    );
  }

  // Speed & Acceleration Stats card
  Widget _buildAccelerationDataStatsCard(SpeedAnalysis? speedData) {
    final currentAvg = speedData?.currentAvg ?? 0;
    final highestAvg = speedData?.highestAvg ?? 0;
    final lowestAvg = speedData?.lowestAvg ?? 0;
    final accelAvg = speedData?.accelAvg ?? 0;
    final accelHighest = speedData?.accelHighest ?? 0;
    final accelLowest = speedData?.accelLowest ?? 0;
    final currentChange = speedData?.currentChange ?? 0;
    final highestChange = speedData?.highestChange ?? 0;
    final lowestChange = speedData?.lowestChange ?? 0;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          // Main title
          Text(
            'Speed & Acceleration Stats',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 24),
          // Speed Data section
          Text(
            'Speed Data',
            style: GoogleFonts.inter(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                  child: _buildStatItem('Current Avg. Speed',
                      '${currentAvg.toStringAsFixed(0)} km/h', currentChange)),
              Expanded(
                  child: _buildStatItem('Highest Avg. Speed',
                      '${highestAvg.toStringAsFixed(0)} km/h', highestChange)),
              Expanded(
                  child: _buildStatItem('Lowest Avg. Speed',
                      '${lowestAvg.toStringAsFixed(0)} km/h', lowestChange)),
            ],
          ),
          const SizedBox(height: 28),
          // Acceleration Data section
          Text(
            'Acceleration Data',
            style: GoogleFonts.inter(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                  child: _buildStatItem('Current Avg. Acceleration',
                      '${accelAvg.toStringAsFixed(2)} m/s', currentChange)),
              Expanded(
                  child: _buildStatItem('Highest Acceleration',
                      '${accelHighest.toStringAsFixed(2)} m/s', highestChange)),
              Expanded(
                  child: _buildStatItem('Lowest Acceleration',
                      '${accelLowest.toStringAsFixed(2)} m/s', lowestChange)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, String value, double change) {
    final isPositive = change >= 0;
    final changeText =
        '${isPositive ? '+' : ''}${change.toStringAsFixed(0)}% than yesterday';
    final changeColor = isPositive ? AppColors.success : AppColors.error;
    final changeBgColor = isPositive
        ? const Color(0xFFE8F5E9)
        : const Color(0xFFFCE4EC);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: changeBgColor,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isPositive ? LucideIcons.arrowUp : LucideIcons.arrowDown,
                size: 12,
                color: changeColor,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  changeText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: changeColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSpeedSummaryCard(SpeedAnalysis? speedData) {
    final currentSpeed = speedData?.currentSpeed ?? 0;
    final highestSpeed = speedData?.highestAvg ?? 0;
    final lowestSpeed = speedData?.lowestAvg ?? 0;
    // Acceleration stats
    final accelAvg = speedData?.accelAvg ?? 0;
    final accelHighest = speedData?.accelHighest ?? 0;
    final accelLowest = speedData?.accelLowest ?? 0;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Speed Summary',
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            _buildSpeedSummaryItem(
              'Current Speed',
              '${currentSpeed.toStringAsFixed(0)} km/h',
              LucideIcons.gauge,
              AppColors.primary,
            ),
            const SizedBox(height: 12),
            _buildSpeedSummaryItem(
              'Highest Speed',
              '${highestSpeed.toStringAsFixed(0)} km/h',
              LucideIcons.arrowUp,
              AppColors.error,
            ),
            const SizedBox(height: 12),
            _buildSpeedSummaryItem(
              'Lowest Speed',
              '${lowestSpeed.toStringAsFixed(0)} km/h',
              LucideIcons.arrowDown,
              AppColors.success,
            ),
            const SizedBox(height: 16),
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
                    'Average Speed',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${(speedData?.currentAvg ?? 0).toStringAsFixed(0)} km/h',
                    style: GoogleFonts.inter(
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        (speedData?.currentChange ?? 0) >= 0 ? LucideIcons.trendingUp : LucideIcons.trendingDown,
                        size: 14,
                        color: (speedData?.currentChange ?? 0) >= 0 ? AppColors.success : AppColors.error,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${(speedData?.currentChange ?? 0).abs().toStringAsFixed(1)}% vs previous',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: (speedData?.currentChange ?? 0) >= 0 ? AppColors.success : AppColors.error,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            // Acceleration Section
            Text(
              'Acceleration Summary',
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            _buildSpeedSummaryItem(
              'Avg Acceleration',
              '${accelAvg.toStringAsFixed(2)} m/s²',
              LucideIcons.activity,
              AppColors.primary,
            ),
            const SizedBox(height: 12),
            _buildSpeedSummaryItem(
              'Highest Acceleration',
              '${accelHighest.toStringAsFixed(2)} m/s²',
              LucideIcons.zap,
              AppColors.warning,
            ),
            const SizedBox(height: 12),
            _buildSpeedSummaryItem(
              'Lowest Acceleration',
              '${accelLowest.toStringAsFixed(2)} m/s²',
              LucideIcons.minus,
              AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSpeedSummaryItem(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
                Text(
                  value,
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildApsAlertsCard(AlertsData? alerts, String currentFilter, {bool compact = false}) {
    final fatigue = alerts?.fatigueEvents ?? 0;
    final overspeed = alerts?.overspeedEvents ?? 0;
    final sleep = alerts?.sleepEvents ?? 0;
    final noFaceDistraction =
        (alerts?.noFaceEvents ?? 0) + (alerts?.distractionEvents ?? 0);
    final total = alerts?.totalAlerts ?? 0;

    // Colors matching the design
    const colorFatigue = Color(0xFFE53935); // Red
    const colorOverspeed = Color(0xFFFF9800); // Orange
    const colorSleep = Color(0xFF9C27B0); // Purple
    const colorNoFace = Color(0xFF4CAF50); // Green

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'APS Alerts',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 24),
          Builder(
            builder: (context) {
              final isNarrow = compact;
              final donutChart = SizedBox(
                width: 160,
                height: 160,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    PieChart(
                      PieChartData(
                        sectionsSpace: 3,
                        centerSpaceRadius: 55,
                        startDegreeOffset: -90,
                        pieTouchData: PieTouchData(enabled: true),
                        sections: total > 0 ? [
                          PieChartSectionData(value: noFaceDistraction.toDouble(), color: colorNoFace, radius: 16, showTitle: false),
                          PieChartSectionData(value: fatigue.toDouble(), color: colorFatigue, radius: 16, showTitle: false),
                          PieChartSectionData(value: sleep.toDouble(), color: colorSleep, radius: 16, showTitle: false),
                          PieChartSectionData(value: overspeed.toDouble(), color: colorOverspeed, radius: 16, showTitle: false),
                        ] : [
                          PieChartSectionData(value: 1, color: AppColors.border, radius: 16, showTitle: false),
                        ],
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Total Events', style: GoogleFonts.inter(fontSize: 10, color: AppColors.textSecondary)),
                        Text(total.toString(), style: GoogleFonts.inter(fontSize: 24, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                      ],
                    ),
                  ],
                ),
              );

              final legend = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(child: _buildAlertLegendItem(colorNoFace, noFaceDistraction.toString(), 'No Face/Distractions')),
                    Expanded(child: _buildAlertLegendItem(colorFatigue, fatigue.toString(), 'Drowsy/Fatigue/Yawning')),
                  ]),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(child: _buildAlertLegendItem(colorSleep, sleep.toString(), 'Sleeping/Looking Down')),
                    Expanded(child: _buildAlertLegendItem(colorOverspeed, overspeed.toString(), 'Overspeed/Rash Driving')),
                  ]),
                ],
              );

              if (isNarrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    donutChart,
                    const SizedBox(height: 16),
                    legend,
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  donutChart,
                  const SizedBox(width: 24),
                  Expanded(child: legend),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildAlertLegendItem(Color color, String value, String label) {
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
                value,
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSmallDropdown(String value, {required void Function(String) onChanged}) {
    return PopupMenuButton<String>(
      offset: const Offset(0, 32),
      onSelected: (selected) {
        onChanged(selected);
      },
      itemBuilder: (context) => [
        _buildPopupMenuItem('Today', value == 'Today'),
        _buildPopupMenuItem('This Week', value == 'This Week'),
        _buildPopupMenuItem('This Month', value == 'This Month'),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              value,
              style: GoogleFonts.inter(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.keyboard_arrow_down,
              size: 16,
              color: AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }

  PopupMenuItem<String> _buildPopupMenuItem(String value, bool isSelected) {
    return PopupMenuItem<String>(
      value: value,
      child: Row(
        children: [
          if (isSelected)
            const Icon(Icons.check, size: 16, color: AppColors.primary)
          else
            const SizedBox(width: 16),
          const SizedBox(width: 8),
          Text(
            value,
            style: GoogleFonts.inter(
              fontSize: 13,
              color: isSelected ? AppColors.primary : AppColors.textPrimary,
              fontWeight: isSelected ? FontWeight.w500 : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegendItem(Color color, String value, String label) {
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
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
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
      ],
    );
  }

  Widget _buildRiskAnalysisCard(List<RiskTimeframe> riskData, String currentFilter) {
    // Find max value for scaling - use actual max value with 20% padding
    final maxValue = riskData.isEmpty ? 20 : riskData.map((e) => e.value).reduce((a, b) => a > b ? a : b);
    // Calculate maxY with 20% headroom, rounded up to nice number
    final rawMaxY = maxValue * 1.2;
    final double maxY;
    final double interval;
    if (rawMaxY <= 20) {
      maxY = 20;
      interval = 5;
    } else if (rawMaxY <= 50) {
      maxY = 50;
      interval = 10;
    } else if (rawMaxY <= 100) {
      maxY = 100;
      interval = 20;
    } else if (rawMaxY <= 200) {
      maxY = 200;
      interval = 40;
    } else {
      // For very large values, round up to nearest 100
      maxY = ((rawMaxY / 100).ceil() * 100).toDouble();
      interval = maxY / 5;
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 36),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            'Risk Analysis by Timeframe',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 220,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: maxY,
                barTouchData: BarTouchData(
                  enabled: true,
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (group) => AppColors.textPrimary,
                    tooltipPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    tooltipMargin: 8,
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      if (groupIndex >= riskData.length) return null;
                      final data = riskData[groupIndex];
                      return BarTooltipItem(
                        '${data.timeframe}\n${data.value} instances',
                        GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Colors.white,
                        ),
                      );
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  show: true,
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        if (value.toInt() < riskData.length) {
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              riskData[value.toInt()].timeframe,
                              style: GoogleFonts.inter(
                                fontSize: 9,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          );
                        }
                        return const SizedBox();
                      },
                      reservedSize: 30,
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 35,
                      interval: interval,
                      getTitlesWidget: (value, meta) {
                        return Text(
                          value.toInt().toString(),
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            color: AppColors.textSecondary,
                          ),
                        );
                      },
                    ),
                  ),
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                barGroups: riskData.asMap().entries.map((entry) {
                  return _buildBarGroup(entry.key, entry.value.value.toDouble(), entry.value.riskLevel);
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  BarChartGroupData _buildBarGroup(int x, double y, RiskLevel level) {
    return BarChartGroupData(
      x: x,
      barRods: [
        BarChartRodData(
          toY: y,
          color: level == RiskLevel.high ? _rashColor : _safeColor,
          width: 40,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
        ),
      ],
    );
  }

  Widget _buildSpeedAnalysisCard(SpeedAnalysis? speedData, String currentFilter) {
    final speedPoints = speedData?.speedData ?? [];
    final currentAvg = speedData?.currentAvg ?? 0;
    final highestAvg = speedData?.highestAvg ?? 0;
    final lowestAvg = speedData?.lowestAvg ?? 0;
    final currentChange = speedData?.currentChange ?? 0;
    final highestChange = speedData?.highestChange ?? 0;
    final lowestChange = speedData?.lowestChange ?? 0;
    final displayFilter = _filterToDisplay(currentFilter);

    // Build chart spots
    final spots = speedPoints.asMap().entries.map((entry) {
      return FlSpot(entry.key.toDouble(), entry.value.speed);
    }).toList();

    // Calculate max Y for chart
    final maxSpeed = speedPoints.isEmpty ? 125.0 : speedPoints.map((e) => e.speed).reduce((a, b) => a > b ? a : b);
    final maxY = ((maxSpeed * 1.2) / 25).ceil() * 25.0;

    return Container(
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
                'Speed & Acceleration Analysis',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              _buildSmallDropdown(displayFilter, onChanged: (value) {
                final filter = _displayToFilter(value);
                context.read<ApsStatsCubit>().changeSpeedFilter(filter);
              }),
            ],
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 280,
            child: LineChart(
              LineChartData(
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: 25,
                  getDrawingHorizontalLine: (value) {
                    return FlLine(
                      color: AppColors.textSecondary.withOpacity(0.3),
                      strokeWidth: 1.5,
                      dashArray: [8, 4],
                    );
                  },
                ),
                titlesData: FlTitlesData(
                  show: true,
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      // Show max 5-6 labels regardless of data points
                      interval: speedPoints.length > 6 ? (speedPoints.length / 5).ceilToDouble() : 1,
                      getTitlesWidget: (value, meta) {
                        final index = value.toInt();
                        // Skip first and last if they would overlap
                        if (index >= 0 && index < speedPoints.length) {
                          // Skip if too close to edges
                          if (index == speedPoints.length - 1 && speedPoints.length > 6) {
                            return const SizedBox();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              speedPoints[index].timeframe,
                              style: GoogleFonts.inter(
                                fontSize: 9,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textSecondary,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          );
                        }
                        return const SizedBox();
                      },
                      reservedSize: 36,
                    ),
                  ),
                  leftTitles: AxisTitles(
                    axisNameWidget: Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        'km/h',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    axisNameSize: 24,
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        if (value == meta.min) return const SizedBox();
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Text(
                            '${value.toInt()}',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        );
                      },
                      reservedSize: 40,
                      interval: 25,
                    ),
                  ),
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
                borderData: FlBorderData(show: false),
                minX: 0,
                maxX: spots.isEmpty ? 5 : (spots.length - 1).toDouble(),
                minY: 0,
                maxY: maxY > 0 ? maxY : 125,
                lineTouchData: LineTouchData(
                  enabled: true,
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (touchedSpot) => AppColors.primary,
                    tooltipRoundedRadius: 8,
                    getTooltipItems: (touchedSpots) {
                      return touchedSpots.map((spot) {
                        final index = spot.x.toInt();
                        final label = index < speedPoints.length ? speedPoints[index].timeframe : '';
                        return LineTooltipItem(
                          '$label\n${spot.y.toStringAsFixed(0)} km/h',
                          GoogleFonts.inter(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        );
                      }).toList();
                    },
                  ),
                  handleBuiltInTouches: true,
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: spots.isEmpty ? [const FlSpot(0, 0)] : spots,
                    isCurved: true,
                    curveSmoothness: 0.3,
                    color: AppColors.primary,
                    barWidth: 3,
                    isStrokeCapRound: true,
                    dotData: FlDotData(
                      show: true,
                      getDotPainter: (spot, percent, barData, index) {
                        return FlDotCirclePainter(
                          radius: 4,
                          color: Colors.white,
                          strokeWidth: 2,
                          strokeColor: AppColors.primary,
                        );
                      },
                    ),
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          AppColors.primary.withOpacity(0.3),
                          AppColors.primary.withOpacity(0.05),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildSpeedStat(
                'Current Avg. Speed',
                '${currentAvg.toStringAsFixed(0)} km/h',
                '${currentChange >= 0 ? '↑' : '↓'} ${currentChange.abs().toStringAsFixed(0)}% than yesterday',
                currentChange >= 0 ? AppColors.success : AppColors.error,
              ),
              _buildSpeedStat(
                'Highest Avg. Speed',
                '${highestAvg.toStringAsFixed(0)} km/h',
                '${highestChange >= 0 ? '↑' : '↓'} ${highestChange.abs().toStringAsFixed(0)}% than yesterday',
                highestChange >= 0 ? AppColors.success : AppColors.error,
              ),
              _buildSpeedStat(
                'Lowest Avg. Speed',
                '${lowestAvg.toStringAsFixed(0)} km/h',
                '${lowestChange >= 0 ? '↑' : '↓'} ${lowestChange.abs().toStringAsFixed(0)}% than yesterday',
                lowestChange >= 0 ? AppColors.success : AppColors.error,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSpeedStat(String label, String value, String change, Color changeColor) {
    return Column(
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: GoogleFonts.inter(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: changeColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            change,
            style: GoogleFonts.inter(
              fontSize: 10,
              color: changeColor,
            ),
          ),
        ),
      ],
    );
  }
}
