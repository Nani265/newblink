import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_cancellable_tile_provider/flutter_map_cancellable_tile_provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/websocket_service.dart';

/// Enhanced Live Tracking Map Widget
/// Features:
/// - Smooth marker animations with interpolation
/// - Trail/path visualization
/// - Speed indicator overlay
/// - Auto-follow mode
/// - Connection status indicator
class LiveTrackingMap extends StatefulWidget {
  final int vehicleId;
  final String vehicleName;
  final String plateNumber;
  final double? initialLatitude;
  final double? initialLongitude;
  final Stream<VehicleUpdate> updateStream;
  final bool showTrail;
  final bool autoFollow;
  final int maxTrailPoints;

  const LiveTrackingMap({
    super.key,
    required this.vehicleId,
    required this.vehicleName,
    required this.plateNumber,
    this.initialLatitude,
    this.initialLongitude,
    required this.updateStream,
    this.showTrail = true,
    this.autoFollow = true,
    this.maxTrailPoints = 100,
  });

  @override
  State<LiveTrackingMap> createState() => _LiveTrackingMapState();
}

class _LiveTrackingMapState extends State<LiveTrackingMap>
    with TickerProviderStateMixin {
  final MapController _mapController = MapController();
  StreamSubscription<VehicleUpdate>? _subscription;

  // Current state
  LatLng? _currentPosition;
  LatLng? _targetPosition;
  double _currentSpeed = 0;
  double _currentHeading = 0;
  String _currentStatus = 'Active';
  DateTime? _lastUpdate;

  // Animation
  late AnimationController _positionAnimController;
  late AnimationController _headingAnimController;
  Animation<LatLng>? _positionAnimation;
  Animation<double>? _headingAnimation;

  // Trail
  final List<LatLng> _trailPoints = [];

  // Settings
  bool _autoFollow = true;
  bool _showTrail = true;

  @override
  void initState() {
    super.initState();
    _autoFollow = widget.autoFollow;
    _showTrail = widget.showTrail;

    // Initialize position
    if (widget.initialLatitude != null && widget.initialLongitude != null) {
      _currentPosition = LatLng(widget.initialLatitude!, widget.initialLongitude!);
      _targetPosition = _currentPosition;
    }

    // Setup animation controllers
    _positionAnimController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );

    _headingAnimController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );

    // Subscribe to updates
    _subscription = widget.updateStream
        .where((update) => update.vehicleId == widget.vehicleId)
        .listen(_onVehicleUpdate);
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _positionAnimController.dispose();
    _headingAnimController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _onVehicleUpdate(VehicleUpdate update) {
    final newPosition = LatLng(update.latitude, update.longitude);

    setState(() {
      _currentSpeed = update.speed;
      _currentStatus = update.driverStatus;
      _lastUpdate = update.timestamp;
    });

    // Calculate heading from movement
    if (_currentPosition != null) {
      final newHeading = _calculateHeading(_currentPosition!, newPosition);
      _animateHeading(newHeading);
    }

    // Animate position
    _animatePosition(newPosition);

    // Add to trail
    if (_showTrail && _currentPosition != null) {
      _trailPoints.add(_currentPosition!);
      if (_trailPoints.length > widget.maxTrailPoints) {
        _trailPoints.removeAt(0);
      }
    }

    // Auto-follow
    if (_autoFollow && _targetPosition != null) {
      _mapController.move(_targetPosition!, _mapController.camera.zoom);
    }
  }

  void _animatePosition(LatLng target) {
    _targetPosition = target;

    if (_currentPosition == null) {
      setState(() {
        _currentPosition = target;
      });
      return;
    }

    _positionAnimation = LatLngTween(
      begin: _currentPosition!,
      end: target,
    ).animate(CurvedAnimation(
      parent: _positionAnimController,
      curve: Curves.easeOutCubic,
    ));

    _positionAnimController.forward(from: 0).then((_) {
      setState(() {
        _currentPosition = target;
      });
    });
  }

  void _animateHeading(double target) {
    // Normalize heading difference for shortest rotation
    double diff = target - _currentHeading;
    if (diff > 180) diff -= 360;
    if (diff < -180) diff += 360;

    _headingAnimation = Tween<double>(
      begin: _currentHeading,
      end: _currentHeading + diff,
    ).animate(CurvedAnimation(
      parent: _headingAnimController,
      curve: Curves.easeOut,
    ));

    _headingAnimController.forward(from: 0).then((_) {
      setState(() {
        _currentHeading = (target + 360) % 360;
      });
    });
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

  Color get _statusColor {
    switch (_currentStatus.toLowerCase()) {
      case 'sleeping':
      case 'drowsy':
        return Colors.red;
      case 'yawning':
      case 'fatigued':
        return Colors.orange;
      case 'overspeeding':
        return Colors.purple;
      case 'extremeoverspeeding':
        return Colors.red;
      case 'rashdriving':
        return Colors.deepOrange;
      case 'noface':
        return Colors.grey;
      default:
        return AppColors.success;
    }
  }

  @override
  Widget build(BuildContext context) {
    final center = _currentPosition ?? const LatLng(13.0827, 80.2707);

    return Stack(
      children: [
        // Map
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: center,
              initialZoom: 15.0,
              onPositionChanged: (position, hasGesture) {
                if (hasGesture) {
                  setState(() {
                    _autoFollow = false;
                  });
                }
              },
            ),
            children: [
              // Map tiles
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.sapience.dashboard',
                tileProvider: CancellableNetworkTileProvider(),
              ),

              // Trail polyline
              if (_showTrail && _trailPoints.length > 1)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: _trailPoints,
                      strokeWidth: 4,
                      color: AppColors.primary.withValues(alpha: 0.6),
                      borderStrokeWidth: 1,
                      borderColor: Colors.white.withValues(alpha: 0.5),
                    ),
                  ],
                ),

              // Vehicle marker
              if (_currentPosition != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _positionAnimation?.value ?? _currentPosition!,
                      width: 60,
                      height: 60,
                      child: AnimatedBuilder(
                        animation: Listenable.merge([
                          _positionAnimController,
                          _headingAnimController,
                        ]),
                        builder: (context, child) {
                          final heading = _headingAnimation?.value ?? _currentHeading;
                          return _VehicleMarker(
                            heading: heading,
                            status: _currentStatus,
                            statusColor: _statusColor,
                            speed: _currentSpeed,
                          );
                        },
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),

        // Top overlay - Vehicle info
        Positioned(
          top: 12,
          left: 12,
          right: 12,
          child: _buildInfoOverlay(),
        ),

        // Bottom overlay - Controls
        Positioned(
          bottom: 12,
          right: 12,
          child: _buildControls(),
        ),

        // Speed indicator
        Positioned(
          bottom: 12,
          left: 12,
          child: _buildSpeedIndicator(),
        ),
      ],
    );
  }

  Widget _buildInfoOverlay() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          // Live indicator
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: _lastUpdate != null &&
                      DateTime.now().difference(_lastUpdate!).inSeconds < 30
                  ? AppColors.success
                  : Colors.orange,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'LIVE',
            style: GoogleFonts.inter(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              '${widget.vehicleName} • ${widget.plateNumber}',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: _statusColor.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              _currentStatus,
              style: GoogleFonts.inter(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: _statusColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControls() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Auto-follow toggle
        _ControlButton(
          icon: _autoFollow ? LucideIcons.crosshair : LucideIcons.move,
          isActive: _autoFollow,
          onTap: () {
            setState(() {
              _autoFollow = !_autoFollow;
            });
            if (_autoFollow && _currentPosition != null) {
              _mapController.move(_currentPosition!, _mapController.camera.zoom);
            }
          },
          tooltip: _autoFollow ? 'Auto-follow ON' : 'Auto-follow OFF',
        ),
        const SizedBox(height: 8),
        // Trail toggle
        _ControlButton(
          icon: LucideIcons.route,
          isActive: _showTrail,
          onTap: () {
            setState(() {
              _showTrail = !_showTrail;
              if (!_showTrail) {
                _trailPoints.clear();
              }
            });
          },
          tooltip: _showTrail ? 'Trail ON' : 'Trail OFF',
        ),
        const SizedBox(height: 8),
        // Zoom in
        _ControlButton(
          icon: LucideIcons.plus,
          onTap: () {
            _mapController.move(
              _mapController.camera.center,
              _mapController.camera.zoom + 1,
            );
          },
          tooltip: 'Zoom in',
        ),
        const SizedBox(height: 8),
        // Zoom out
        _ControlButton(
          icon: LucideIcons.minus,
          onTap: () {
            _mapController.move(
              _mapController.camera.center,
              _mapController.camera.zoom - 1,
            );
          },
          tooltip: 'Zoom out',
        ),
      ],
    );
  }

  Widget _buildSpeedIndicator() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${_currentSpeed.toStringAsFixed(0)}',
            style: GoogleFonts.inter(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: _currentSpeed > 80 ? Colors.red : Colors.white,
            ),
          ),
          Text(
            'km/h',
            style: GoogleFonts.inter(
              fontSize: 10,
              color: Colors.white70,
            ),
          ),
        ],
      ),
    );
  }
}

/// Custom LatLng Tween for smooth position interpolation
class LatLngTween extends Tween<LatLng> {
  LatLngTween({required LatLng begin, required LatLng end})
      : super(begin: begin, end: end);

  @override
  LatLng lerp(double t) {
    return LatLng(
      begin!.latitude + (end!.latitude - begin!.latitude) * t,
      begin!.longitude + (end!.longitude - begin!.longitude) * t,
    );
  }
}

/// Vehicle marker widget
class _VehicleMarker extends StatelessWidget {
  final double heading;
  final String status;
  final Color statusColor;
  final double speed;

  const _VehicleMarker({
    required this.heading,
    required this.status,
    required this.statusColor,
    required this.speed,
  });

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: heading * math.pi / 180,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Pulse effect for moving vehicle
          if (speed > 0)
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.8, end: 1.2),
              duration: const Duration(milliseconds: 1000),
              builder: (context, value, child) {
                return Container(
                  width: 50 * value,
                  height: 50 * value,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: statusColor.withValues(alpha: 0.2 * (1.2 - value)),
                  ),
                );
              },
              onEnd: () {},
            ),
          // Main marker
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: statusColor,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: [
                BoxShadow(
                  color: statusColor.withValues(alpha: 0.4),
                  blurRadius: 10,
                  spreadRadius: 3,
                ),
              ],
            ),
            child: const Icon(
              LucideIcons.navigation,
              size: 22,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

/// Control button widget
class _ControlButton extends StatelessWidget {
  final IconData icon;
  final bool isActive;
  final VoidCallback onTap;
  final String tooltip;

  const _ControlButton({
    required this.icon,
    this.isActive = false,
    required this.onTap,
    required this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: isActive
                ? AppColors.primary
                : Colors.black.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            icon,
            size: 20,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}
