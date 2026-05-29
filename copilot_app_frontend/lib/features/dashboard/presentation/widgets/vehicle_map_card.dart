import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_cancellable_tile_provider/flutter_map_cancellable_tile_provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/dashboard_stats.dart';

class VehicleMapCard extends StatefulWidget {
  final List<VehicleLocation> locations;
  final void Function(String vehicleId)? onVehicleTap;
  final String? focusVehicleId; // Vehicle ID to focus/zoom on

  const VehicleMapCard({
    super.key,
    required this.locations,
    this.onVehicleTap,
    this.focusVehicleId,
  });

  @override
  State<VehicleMapCard> createState() => _VehicleMapCardState();
}

class _VehicleMapCardState extends State<VehicleMapCard> {
  String _selectedFilter = 'All';
  String _searchQuery = '';
  final MapController _mapController = MapController();
  String? _focusedVehicleId;
  final Map<String, LatLng> _previousPositions = {};
  final Map<String, double> _vehicleHeadings = {};
  bool _initialFitDone = false;

  List<VehicleLocation> get _filteredLocations {
    var filtered = widget.locations;
    
    // Filter out vehicles with clearly invalid coordinates (exactly 0,0)
    // But allow coordinates that might be valid (even if close to 0)
    filtered = filtered.where((loc) => 
      !(loc.latitude == 0 && loc.longitude == 0)
    ).toList();
    
    // Apply status filter
    if (_selectedFilter == 'Running') {
      filtered = filtered.where((loc) => loc.isRunning).toList();
    } else if (_selectedFilter == 'Idle') {
      filtered = filtered.where((loc) => !loc.isRunning).toList();
    }
    
    // Apply search filter
    if (_searchQuery.isNotEmpty) {
      filtered = filtered.where((loc) =>
        loc.vehicleName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
        loc.plateNumber.toLowerCase().contains(_searchQuery.toLowerCase())
      ).toList();
    }
    
    return filtered;
  }

  LatLng get _mapCenter {
    if (_filteredLocations.isEmpty) {
      return const LatLng(13.0827, 80.2707); // Default Chennai
    }
    // Calculate center of all filtered vehicles
    double avgLat = 0, avgLng = 0;
    for (var loc in _filteredLocations) {
      avgLat += loc.latitude;
      avgLng += loc.longitude;
    }
    return LatLng(
      avgLat / _filteredLocations.length,
      avgLng / _filteredLocations.length,
    );
  }

  /// Calculate bounds that encompass all vehicle locations
  LatLngBounds? _calculateBounds(List<VehicleLocation> locations) {
    if (locations.isEmpty) return null;
    
    double minLat = locations.first.latitude;
    double maxLat = locations.first.latitude;
    double minLng = locations.first.longitude;
    double maxLng = locations.first.longitude;
    
    for (final loc in locations) {
      if (loc.latitude < minLat) minLat = loc.latitude;
      if (loc.latitude > maxLat) maxLat = loc.latitude;
      if (loc.longitude < minLng) minLng = loc.longitude;
      if (loc.longitude > maxLng) maxLng = loc.longitude;
    }
    
    // Add padding to bounds (approximately 10% on each side)
    final latPadding = (maxLat - minLat) * 0.1;
    final lngPadding = (maxLng - minLng) * 0.1;
    
    // Ensure minimum padding for single vehicle or very close vehicles
    final minPadding = 0.01; // roughly 1km
    final effectiveLatPadding = latPadding > minPadding ? latPadding : minPadding;
    final effectiveLngPadding = lngPadding > minPadding ? lngPadding : minPadding;
    
    return LatLngBounds(
      LatLng(minLat - effectiveLatPadding, minLng - effectiveLngPadding),
      LatLng(maxLat + effectiveLatPadding, maxLng + effectiveLngPadding),
    );
  }

  /// Fit map to show all vehicles
  void _fitMapToAllVehicles() {
    final bounds = _calculateBounds(_filteredLocations);
    if (bounds != null) {
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: bounds,
          padding: const EdgeInsets.all(20),
        ),
      );
    }
  }

  @override
  void didUpdateWidget(VehicleMapCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Focus on vehicle when focusVehicleId changes
    if (widget.focusVehicleId != null && 
        widget.focusVehicleId != oldWidget.focusVehicleId) {
      _focusOnVehicle(widget.focusVehicleId!);
    }
    
    // Update headings when positions change
    for (final location in widget.locations) {
      final currentPos = LatLng(location.latitude, location.longitude);
      final previousPos = _previousPositions[location.vehicleId];
      
      if (previousPos != null && 
          (previousPos.latitude != currentPos.latitude || 
           previousPos.longitude != currentPos.longitude)) {
        _vehicleHeadings[location.vehicleId] = _calculateHeading(previousPos, currentPos);
      }
      _previousPositions[location.vehicleId] = currentPos;
    }
    
    // Refit map when locations change significantly (e.g., new vehicles added)
    // Only if not focused on a specific vehicle
    if (_focusedVehicleId == null && 
        oldWidget.locations.length != widget.locations.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _fitMapToAllVehicles();
      });
    }
  }

  double _calculateHeading(LatLng from, LatLng to) {
    final dLon = (to.longitude - from.longitude) * math.pi / 180;
    final lat1 = from.latitude * math.pi / 180;
    final lat2 = to.latitude * math.pi / 180;

    final y = math.sin(dLon) * math.cos(lat2);
    final x = math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(dLon);

    return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
  }

  void _focusOnVehicle(String vehicleId) {
    final vehicle = widget.locations.firstWhere(
      (loc) => loc.vehicleId == vehicleId,
      orElse: () => widget.locations.first,
    );
    
    setState(() {
      _focusedVehicleId = vehicleId;
    });
    
    // Animate map to vehicle location with zoom
    _mapController.move(
      LatLng(vehicle.latitude, vehicle.longitude),
      15.0, // Zoom level for focused view
    );
  }

  void _clearFocus() {
    setState(() {
      _focusedVehicleId = null;
    });
    // Reset to show all vehicles
    _mapController.move(_mapCenter, 12.0);
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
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
          _buildHeader(),
          const SizedBox(height: 12),
          Expanded(
            child: _buildMap(),
          ),
          const SizedBox(height: 8),
          _buildLegend(),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.border),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(
                  LucideIcons.search,
                  size: 16,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    onChanged: (value) {
                      setState(() {
                        _searchQuery = value;
                      });
                    },
                    cursorColor: AppColors.primary,
                    decoration: InputDecoration(
                      hintText: 'Search Vehicles',
                      hintStyle: GoogleFonts.inter(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      contentPadding: EdgeInsets.zero,
                      isDense: true,
                    ),
                    style: GoogleFonts.inter(fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        // Show clear focus button when a vehicle is focused
        if (_focusedVehicleId != null) ...[
          GestureDetector(
            onTap: _clearFocus,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(LucideIcons.x, size: 14, color: Colors.white),
                  const SizedBox(width: 4),
                  Text(
                    'Clear Focus',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
        ],
        _buildFilterButton('All', AppColors.primary),
        const SizedBox(width: 6),
        _buildFilterButton('Running', AppColors.success),
        const SizedBox(width: 6),
        _buildFilterButton('Idle', AppColors.error),
      ],
    );
  }

  Widget _buildFilterButton(String label, Color color) {
    final isSelected = _selectedFilter == label;
    // Only count vehicles with valid coordinates (not exactly 0,0)
    final validLocations = widget.locations.where((loc) => 
      !(loc.latitude == 0 && loc.longitude == 0)
    ).toList();
    
    int count = 0;
    if (label == 'All') {
      count = validLocations.length;
    } else if (label == 'Running') {
      count = validLocations.where((loc) => loc.isRunning).length;
    } else if (label == 'Idle') {
      count = validLocations.where((loc) => !loc.isRunning).length;
    }
    
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedFilter = label;
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? color : Colors.transparent,
          border: Border.all(color: isSelected ? color : AppColors.border),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: isSelected ? Colors.white : AppColors.textSecondary,
              ),
            ),
            const SizedBox(width: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: isSelected ? Colors.white.withValues(alpha: 0.2) : color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                count.toString(),
                style: GoogleFonts.inter(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: isSelected ? Colors.white : color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMap() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: FlutterMap(
        mapController: _mapController,
        options: MapOptions(
          initialCenter: _mapCenter,
          initialZoom: 12.0,
          onMapReady: () {
            // Fit map to all vehicles when map is ready
            if (!_initialFitDone && _filteredLocations.isNotEmpty) {
              _initialFitDone = true;
              _fitMapToAllVehicles();
            }
          },
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.sapience.dashboard',
            tileProvider: CancellableNetworkTileProvider(),
          ),
          MarkerLayer(
            markers: _filteredLocations.map((location) {
              return Marker(
                point: LatLng(location.latitude, location.longitude),
                width: 100,
                height: 50,
                child: _buildVehicleMarker(location),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildVehicleMarker(VehicleLocation location) {
    final color = location.isRunning ? AppColors.success : AppColors.error;
    final isFocused = _focusedVehicleId == location.vehicleId;
    final heading = _vehicleHeadings[location.vehicleId] ?? 0;
    
    return GestureDetector(
      onTap: () {
        // Focus on this vehicle when tapped
        _focusOnVehicle(location.vehicleId);
        widget.onVehicleTap?.call(location.vehicleId);
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Vehicle label
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: isFocused ? AppColors.primary : Colors.white,
              borderRadius: BorderRadius.circular(4),
              boxShadow: [
                BoxShadow(
                  color: isFocused 
                      ? AppColors.primary.withValues(alpha: 0.4)
                      : Colors.black.withValues(alpha: 0.15),
                  blurRadius: isFocused ? 8 : 4,
                  spreadRadius: isFocused ? 2 : 0,
                ),
              ],
            ),
            child: Text(
              location.plateNumber.length > 10 
                  ? '${location.plateNumber.substring(0, 10)}...' 
                  : location.plateNumber,
              style: GoogleFonts.inter(
                fontSize: isFocused ? 10 : 8,
                fontWeight: FontWeight.w600,
                color: isFocused ? Colors.white : AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 2),
          // Animated marker with rotation
          _AnimatedVehicleMarker(
            color: color,
            heading: heading,
            isFocused: isFocused,
            isRunning: location.isRunning,
          ),
        ],
      ),
    );
  }

  Widget _buildLegend() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _buildLegendItem('Running', AppColors.success),
        const SizedBox(width: 16),
        _buildLegendItem('Idle', AppColors.error),
        const Spacer(),
        Text(
          '${_filteredLocations.length} vehicles shown',
          style: GoogleFonts.inter(
            fontSize: 11,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildLegendItem(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 4),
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
}

/// Animated vehicle marker with smooth rotation transitions
class _AnimatedVehicleMarker extends StatefulWidget {
  final Color color;
  final double heading;
  final bool isFocused;
  final bool isRunning;

  const _AnimatedVehicleMarker({
    required this.color,
    required this.heading,
    required this.isFocused,
    required this.isRunning,
  });

  @override
  State<_AnimatedVehicleMarker> createState() => _AnimatedVehicleMarkerState();
}

class _AnimatedVehicleMarkerState extends State<_AnimatedVehicleMarker>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _rotationAnimation;
  double _currentRotation = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _currentRotation = widget.heading;
    _rotationAnimation = Tween<double>(
      begin: _currentRotation,
      end: _currentRotation,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
  }

  @override
  void didUpdateWidget(_AnimatedVehicleMarker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.heading != widget.heading) {
      _rotationAnimation = Tween<double>(
        begin: _currentRotation,
        end: widget.heading,
      ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
      _controller.forward(from: 0).then((_) {
        _currentRotation = widget.heading;
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.isFocused ? 36.0 : 28.0;
    final iconSize = widget.isFocused ? 18.0 : 14.0;

    return AnimatedBuilder(
      animation: _rotationAnimation,
      builder: (context, child) {
        return AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          width: size,
          height: size,
          child: Transform.rotate(
            angle: _rotationAnimation.value * math.pi / 180,
            child: Container(
              decoration: BoxDecoration(
                color: widget.color,
                shape: BoxShape.circle,
                border: Border.all(
                  color: widget.isFocused ? AppColors.primary : Colors.white,
                  width: widget.isFocused ? 3 : 2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: widget.color.withValues(alpha: widget.isFocused ? 0.6 : 0.4),
                    blurRadius: widget.isFocused ? 12 : 6,
                    spreadRadius: widget.isFocused ? 3 : 1,
                  ),
                ],
              ),
              child: Icon(
                LucideIcons.navigation,
                size: iconSize,
                color: Colors.white,
              ),
            ),
          ),
        );
      },
    );
  }
}
