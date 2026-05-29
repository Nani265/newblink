import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';

class TripData {
  final int id;
  final String startLocation;
  final String endLocation;
  final double distance;
  final int duration;
  final String startTime;
  final String endTime;
  final double? startLat;
  final double? startLng;
  final double? endLat;
  final double? endLng;

  TripData({
    required this.id,
    required this.startLocation,
    required this.endLocation,
    required this.distance,
    required this.duration,
    required this.startTime,
    required this.endTime,
    this.startLat,
    this.startLng,
    this.endLat,
    this.endLng,
  });

  factory TripData.fromJson(Map<String, dynamic> json) {
    return TripData(
      id: json['id'] ?? 0,
      startLocation: json['start_location'] ?? '',
      endLocation: json['end_location'] ?? '',
      distance: (json['distance'] ?? 0).toDouble(),
      duration: json['duration'] ?? 0,
      startTime: json['start_time'] ?? '',
      endTime: json['end_time'] ?? '',
      startLat: (json['start_lat'] as num?)?.toDouble(),
      startLng: (json['start_lng'] as num?)?.toDouble(),
      endLat: (json['end_lat'] as num?)?.toDouble(),
      endLng: (json['end_lng'] as num?)?.toDouble(),
    );
  }

  /// Get display text for start location with fallback to coordinates
  String get displayStartLocation {
    if (startLocation.isNotEmpty) return startLocation;
    if (startLat != null && startLng != null && (startLat != 0 || startLng != 0)) {
      return '${startLat!.toStringAsFixed(4)}, ${startLng!.toStringAsFixed(4)}';
    }
    return 'Unknown location';
  }

  /// Get display text for end location with fallback to coordinates
  String get displayEndLocation {
    if (endLocation.isNotEmpty) return endLocation;
    if (endLat != null && endLng != null && (endLat != 0 || endLng != 0)) {
      return '${endLat!.toStringAsFixed(4)}, ${endLng!.toStringAsFixed(4)}';
    }
    return 'Unknown location';
  }

  /// Format start time for display
  String get formattedStartTime {
    if (startTime.isEmpty) return '';
    try {
      final dt = DateTime.parse(startTime);
      final hour = dt.hour.toString().padLeft(2, '0');
      final minute = dt.minute.toString().padLeft(2, '0');
      return '$hour:$minute';
    } catch (_) {
      return startTime;
    }
  }

  /// Format date for display
  String get formattedDate {
    if (startTime.isEmpty) return '';
    try {
      final dt = DateTime.parse(startTime);
      final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
      return '${months[dt.month - 1]} ${dt.day}, ${dt.year}';
    } catch (_) {
      return '';
    }
  }

  String get formattedDuration {
    if (duration >= 60) {
      final hours = duration ~/ 60;
      final minutes = duration % 60;
      return minutes > 0 ? '${hours}h ${minutes}m' : '${hours}h';
    }
    return '${duration}m';
  }
}

enum TripDateFilter { today, week, month }

class VehicleTripLogsCard extends StatefulWidget {
  final int vehicleId;
  final VoidCallback? onViewAll;

  const VehicleTripLogsCard({
    super.key,
    required this.vehicleId,
    this.onViewAll,
  });

  @override
  State<VehicleTripLogsCard> createState() => _VehicleTripLogsCardState();
}

class _VehicleTripLogsCardState extends State<VehicleTripLogsCard> {
  TripDateFilter _selectedFilter = TripDateFilter.week;
  List<TripData> _trips = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTrips();
  }

  Future<void> _loadTrips() async {
    setState(() => _isLoading = true);

    try {
      final apiClient = sl<ApiClient>();
      final dateParam = _selectedFilter.name;

      final response = await apiClient.get(
        '/trips?date=$dateParam&limit=5&vehicle_id=${widget.vehicleId}',
      );

      if (response != null && response['success'] == true) {
        final List<dynamic> data = response['data'] ?? [];
        setState(() {
          _trips = data.map((json) => TripData.fromJson(json)).toList();
        });
      }
    } catch (e) {
      debugPrint('Error loading trips: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _onFilterChanged(TripDateFilter filter) {
    if (filter != _selectedFilter) {
      setState(() => _selectedFilter = filter);
      _loadTrips();
    }
  }

  String _getFilterLabel(TripDateFilter filter) {
    switch (filter) {
      case TripDateFilter.today:
        return 'Today';
      case TripDateFilter.week:
        return 'This Week';
      case TripDateFilter.month:
        return 'This Month';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Trip Logs',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              Row(
                children: [
                  _buildFilterDropdown(),
                  const SizedBox(width: 12),
                  if (widget.onViewAll != null)
                    TextButton(
                      onPressed: widget.onViewAll,
                      child: Text(
                        'View All',
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Content
          if (_isLoading)
            const Expanded(
              child: Center(
                child: CircularProgressIndicator(),
              ),
            )
          else if (_trips.isEmpty)
            Expanded(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      LucideIcons.mapPin,
                      size: 48,
                      color: AppColors.textSecondary.withOpacity(0.5),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No trips found',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Expanded(
              child: ListView.builder(
                itemCount: _trips.length,
                padding: EdgeInsets.zero,
                itemBuilder: (context, index) => _buildTripItem(
                  _trips[index],
                  index == _trips.length - 1,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFilterDropdown() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<TripDateFilter>(
          value: _selectedFilter,
          isDense: true,
          icon: const Icon(LucideIcons.chevronDown, size: 16),
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: AppColors.textPrimary,
          ),
          items: TripDateFilter.values.map((filter) {
            return DropdownMenuItem(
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

  Widget _buildTripItem(TripData trip, bool isLast) {
    return Container(
      margin: EdgeInsets.only(bottom: isLast ? 0 : 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border.withOpacity(0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Date and download button row
          Row(
            children: [
              Flexible(
                child: Row(
                children: [
                  Icon(
                    LucideIcons.calendar,
                    size: 14,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      trip.formattedDate,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  if (trip.formattedStartTime.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        trip.formattedStartTime,
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
              InkWell(
                onTap: () {
                  // Extract date from trip's startTime (format: yyyy-MM-dd)
                  String? tripDate;
                  if (trip.startTime.isNotEmpty) {
                    try {
                      final dt = DateTime.parse(trip.startTime);
                      tripDate = '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
                    } catch (_) {}
                  }
                  final dateQuery = tripDate != null ? '?date=$tripDate' : '';
                  context.go('/trip-report/${widget.vehicleId}$dateQuery');
                },
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        LucideIcons.download,
                        size: 12,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Report',
                        style: GoogleFonts.inter(
                          fontSize: 11,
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
          const SizedBox(height: 12),
          // Route with timeline
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Timeline indicator
              Column(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: AppColors.success,
                      shape: BoxShape.circle,
                    ),
                  ),
                  Container(
                    width: 2,
                    height: 24,
                    color: AppColors.border,
                  ),
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              // Locations
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trip.displayStartLocation,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      trip.displayEndLocation,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Stats row
          Row(
            children: [
              // Distance hidden
              // _buildStatChip(LucideIcons.navigation, '${trip.distance.toStringAsFixed(1)} km'),
              // const SizedBox(width: 12),
              _buildStatChip(LucideIcons.clock, trip.formattedDuration),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatChip(IconData icon, String value) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 12,
          color: AppColors.textSecondary,
        ),
        const SizedBox(width: 4),
        Text(
          value,
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}
