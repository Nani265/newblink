import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/trip_log.dart';
import '../bloc/trip_logs_cubit.dart';

class TripLogsPage extends StatelessWidget {
  const TripLogsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<TripLogsCubit>()..loadTrips(dateFilter: 'week'),
      child: const _TripLogsView(),
    );
  }
}

class _TripLogsView extends StatefulWidget {
  const _TripLogsView();

  @override
  State<_TripLogsView> createState() => _TripLogsViewState();
}

class _TripLogsViewState extends State<_TripLogsView> {
  String _selectedDateFilter = 'This Week';
  DateTimeRange? _dateRange;
  final TextEditingController _searchController = TextEditingController();

  static const _dateFilters = ['Today', 'This Week', 'This Month'];

  static const _sortOptions = {
    'start_time': 'Date',
    'distance': 'Distance',
    'duration': 'Duration',
    'trip_uid': 'Trip ID',
  };

  String _filterToApi(String display) {
    switch (display) {
      case 'Today':
        return 'today';
      case 'This Month':
        return 'month';
      default:
        return 'week';
    }
  }

  String _activeFilterLabel() {
    if (_dateRange != null) {
      final fmt = DateFormat('d MMM');
      return '${fmt.format(_dateRange!.start)} – ${fmt.format(_dateRange!.end)}';
    }
    return _selectedDateFilter;
  }

  Future<void> _pickCustomDate(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: _dateRange ?? DateTimeRange(start: now.subtract(const Duration(days: 6)), end: now),
      firstDate: DateTime(2020),
      lastDate: now,
    );
    if (picked != null) {
      final start = DateFormat('yyyy-MM-dd').format(picked.start);
      final end = DateFormat('yyyy-MM-dd').format(picked.end);
      setState(() => _dateRange = picked);
      if (context.mounted) {
        context.read<TripLogsCubit>().changeDateRange(start, end);
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildToolbar(context),
        Expanded(
          child: BlocBuilder<TripLogsCubit, TripLogsState>(
            builder: (context, state) {
              if (state is TripLogsLoading || state is TripLogsInitial) {
                return const Center(child: CircularProgressIndicator());
              }
              if (state is TripLogsError) {
                return _buildError(context, state.message);
              }
              if (state is TripLogsLoaded) {
                return _buildContent(context, state);
              }
              return const SizedBox.shrink();
            },
          ),
        ),
      ],
    );
  }

  Widget _buildToolbar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
      child: Row(
        children: [
          // Search bar
          Expanded(
            child: Container(
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: TextField(
                controller: _searchController,
                style: GoogleFonts.instrumentSans(fontSize: 14),
                decoration: InputDecoration(
                  hintText: 'Search by trip ID, vehicle name, or number',
                  hintStyle: GoogleFonts.instrumentSans(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                  ),
                  prefixIcon: const Icon(
                    LucideIcons.search,
                    size: 16,
                    color: AppColors.textSecondary,
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onChanged: (q) =>
                    context.read<TripLogsCubit>().search(q),
              ),
            ),
          ),
          const SizedBox(width: 12),
          // Sort pill
          _buildSortPill(context),
          const SizedBox(width: 12),
          // Date filter pill
          _buildFilterPill(context),
        ],
      ),
    );
  }

  Widget _buildSortPill(BuildContext context) {
    return BlocBuilder<TripLogsCubit, TripLogsState>(
      buildWhen: (prev, curr) {
        if (prev is TripLogsLoaded && curr is TripLogsLoaded) {
          return prev.sortBy != curr.sortBy || prev.sortOrder != curr.sortOrder;
        }
        return false;
      },
      builder: (context, state) {
        final sortBy = state is TripLogsLoaded ? state.sortBy : 'start_time';
        final sortOrder = state is TripLogsLoaded ? state.sortOrder : 'desc';
        final sortLabel = _sortOptions[sortBy] ?? 'Date';
        final isAsc = sortOrder == 'asc';

        return Theme(
          data: Theme.of(context).copyWith(
            splashColor: Colors.transparent,
            highlightColor: Colors.transparent,
            hoverColor: Colors.transparent,
          ),
          child: PopupMenuButton<String>(
            tooltip: '',
            onSelected: (value) {
              context.read<TripLogsCubit>().changeSort(value);
            },
            color: Colors.white,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10)),
            offset: const Offset(0, 44),
            itemBuilder: (context) => _sortOptions.entries.map((entry) {
              final isSelected = entry.key == sortBy;
              return PopupMenuItem<String>(
                value: entry.key,
                child: Row(
                  children: [
                    Text(
                      entry.value,
                      style: GoogleFonts.instrumentSans(
                        fontSize: 13,
                        fontWeight:
                            isSelected ? FontWeight.w600 : FontWeight.w400,
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.textSecondary,
                      ),
                    ),
                    if (isSelected) ...[
                      const Spacer(),
                      Icon(
                        isAsc
                            ? LucideIcons.arrowUp
                            : LucideIcons.arrowDown,
                        size: 14,
                        color: AppColors.primary,
                      ),
                    ],
                  ],
                ),
              );
            }).toList(),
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
                  Icon(
                    isAsc ? LucideIcons.arrowUpNarrowWide : LucideIcons.arrowDownNarrowWide,
                    size: 14,
                    color: AppColors.textPrimary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    sortLabel,
                    style: GoogleFonts.instrumentSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.keyboard_arrow_down,
                    size: 18,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildFilterPill(BuildContext context) {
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
          _pickCustomDate(context);
        } else {
          setState(() {
            _selectedDateFilter = value;
            _dateRange = null;
          });
          context.read<TripLogsCubit>().changeDateFilter(_filterToApi(value));
        }
      },
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      offset: const Offset(0, 44),
      itemBuilder: (context) => [
        ..._dateFilters.map(
          (o) => PopupMenuItem<String>(
            value: o,
            child: Text(
              o,
              style: GoogleFonts.instrumentSans(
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
                style: GoogleFonts.instrumentSans(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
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
              _activeFilterLabel(),
              style: GoogleFonts.instrumentSans(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(width: 6),
            const Icon(
              Icons.keyboard_arrow_down,
              size: 18,
              color: AppColors.textSecondary,
            ),
          ],
        ),
      ),
    ));
  }

  Widget _buildContent(BuildContext context, TripLogsLoaded state) {
    if (state.filteredTrips.isEmpty) {
      return _buildEmpty();
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        int columns;
        if (width >= 1100) {
          columns = 3;
        } else if (width >= 700) {
          columns = 2;
        } else {
          columns = 1;
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: _TripLogsGrid(trips: state.filteredTrips, columns: columns),
        );
      },
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(LucideIcons.map, size: 48, color: AppColors.border),
          const SizedBox(height: 12),
          Text(
            'No trips found',
            style: GoogleFonts.instrumentSans(
              fontSize: 16,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildError(BuildContext context, String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(LucideIcons.alertCircle, size: 48, color: AppColors.error),
          const SizedBox(height: 12),
          Text(
            message,
            style: GoogleFonts.instrumentSans(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () => context.read<TripLogsCubit>().refresh(),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

class _TripLogsGrid extends StatelessWidget {
  final List<TripLog> trips;
  final int columns;

  const _TripLogsGrid({required this.trips, required this.columns});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < trips.length; i += columns) {
      final rowTrips = trips.skip(i).take(columns).toList();
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var j = 0; j < columns; j++)
              Expanded(
                child: j < rowTrips.length
                    ? Padding(
                        padding: EdgeInsets.only(
                          right: j < columns - 1 ? 16 : 0,
                          bottom: 16,
                        ),
                        child: _TripCard(trip: rowTrips[j]),
                      )
                    : const SizedBox.shrink(),
              ),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(children: rows),
    );
  }
}

class _TripCard extends StatelessWidget {
  final TripLog trip;

  const _TripCard({required this.trip});

  @override
  Widget build(BuildContext context) {
    final dateLabel =
        DateFormat('MMMM d, yyyy').format(trip.startTime.toLocal());
    final speed = trip.avgSpeed;
    final speedLabel =
        speed != null ? '≈ ${speed.toStringAsFixed(0)} km/h' : '—';
    final distanceLabel = '≈ ${trip.distance.toStringAsFixed(0)} kms';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row
          Row(
            children: [
              // Trip UID badge
              if (trip.tripUid.isNotEmpty) ...[
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    trip.tripUid,
                    style: GoogleFonts.instrumentSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              const Icon(Icons.calendar_today_outlined,
                  size: 14, color: AppColors.textSecondary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  dateLabel,
                  style: GoogleFonts.instrumentSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              _DurationBadge(label: trip.durationLabel),
              const SizedBox(width: 6),
              const _StatusBadge(),
            ],
          ),
          const SizedBox(height: 16),

          // Route visualization
          _RouteVisualization(
            startLocation: trip.startLocation,
            endLocation: trip.endLocation,
          ),
          const SizedBox(height: 16),

          // Divider
          const Divider(height: 1, color: AppColors.border),
          const SizedBox(height: 12),

          // Footer row
          Row(
            children: [
              _StatChip(label: distanceLabel, icon: LucideIcons.ruler),
              const SizedBox(width: 12),
              _StatChip(label: speedLabel, icon: LucideIcons.gauge),
              const Spacer(),
              _ReportButton(trip: trip),
            ],
          ),
        ],
      ),
    );
  }
}

class _RouteVisualization extends StatelessWidget {
  final String startLocation;
  final String endLocation;

  const _RouteVisualization({
    required this.startLocation,
    required this.endLocation,
  });

  @override
  Widget build(BuildContext context) {
    final startParts = _splitLocation(startLocation);
    final endParts = _splitLocation(endLocation);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Dots + line column
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Dot(filled: false),
            _DashedLine(),
            const Icon(Icons.directions_bus_outlined,
                size: 16, color: AppColors.textSecondary),
            _DashedLine(),
            _Dot(filled: true),
          ],
        ),
        const SizedBox(width: 12),
        // Location labels column
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _LocationLabel(city: startParts.$1, state: startParts.$2),
              const SizedBox(height: 12),
              _LocationLabel(city: endParts.$1, state: endParts.$2),
            ],
          ),
        ),
      ],
    );
  }

  (String, String) _splitLocation(String loc) {
    if (loc.isEmpty) return ('Unknown', '');
    final idx = loc.indexOf(',');
    if (idx < 0) return (loc, '');
    return (loc.substring(0, idx).trim(), loc.substring(idx + 1).trim());
  }
}

class _Dot extends StatelessWidget {
  final bool filled;
  const _Dot({required this.filled});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: filled ? AppColors.textPrimary : Colors.transparent,
        border: Border.all(
          color: AppColors.textSecondary,
          width: 1.5,
        ),
      ),
    );
  }
}

class _DashedLine extends StatelessWidget {
  const _DashedLine();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 16,
      child: LayoutBuilder(
        builder: (context, constraints) {
          return CustomPaint(
            size: const Size(1, 16),
            painter: _DashedLinePainter(),
          );
        },
      ),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const dashHeight = 3.0;
    const dashSpace = 2.0;
    double startY = 0;
    final paint = Paint()
      ..color = AppColors.textSecondary
      ..strokeWidth = 1;

    while (startY < size.height) {
      canvas.drawLine(
        Offset(size.width / 2, startY),
        Offset(size.width / 2, startY + dashHeight),
        paint,
      );
      startY += dashHeight + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _LocationLabel extends StatelessWidget {
  final String city;
  final String state;

  const _LocationLabel({required this.city, required this.state});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          city.isEmpty ? 'Unknown' : city,
          style: GoogleFonts.instrumentSans(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        if (state.isNotEmpty)
          Text(
            state,
            style: GoogleFonts.instrumentSans(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
      ],
    );
  }
}

class _DurationBadge extends StatelessWidget {
  final String label;
  const _DurationBadge({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.schedule, size: 11, color: Colors.white),
          const SizedBox(width: 3),
          Text(
            label,
            style: GoogleFonts.instrumentSans(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.success.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        'Completed',
        style: GoogleFonts.instrumentSans(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: AppColors.success,
        ),
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  final String label;
  final IconData icon;

  const _StatChip({required this.label, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: AppColors.textSecondary),
        const SizedBox(width: 4),
        Text(
          label,
          style: GoogleFonts.instrumentSans(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _ReportButton extends StatelessWidget {
  final TripLog trip;
  const _ReportButton({required this.trip});

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: () {
        final date =
            DateFormat('yyyy-MM-dd').format(trip.startTime.toLocal());
        context.go('/trip-report/${trip.vehicleId}?date=$date');
      },
      icon: const Icon(LucideIcons.download, size: 14),
      label: Text(
        'Report',
        style: GoogleFonts.instrumentSans(
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        elevation: 0,
      ),
    );
  }
}
