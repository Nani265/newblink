import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/theme/app_colors.dart';

/// Vehicle data model for the map
class VehicleMapData {
  final String deviceId;
  final String vehicleNo;
  final LatLng position;
  final double speed;
  final double heading; // in degrees, 0 = North
  final String driverStatus;
  final bool hasAlert;
  final String? alertType;
  final DateTime timestamp;

  const VehicleMapData({
    required this.deviceId,
    required this.vehicleNo,
    required this.position,
    required this.speed,
    required this.heading,
    required this.driverStatus,
    required this.hasAlert,
    this.alertType,
    required this.timestamp,
  });

  /// Calculate bearing between two points
  static double calculateBearing(LatLng from, LatLng to) {
    final lat1 = from.latitudeInRad;
    final lat2 = to.latitudeInRad;
    final dLon = to.longitudeInRad - from.longitudeInRad;

    final y = math.sin(dLon) * math.cos(lat2);
    final x = math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(dLon);

    final bearing = math.atan2(y, x);
    return (bearing * 180 / math.pi + 360) % 360;
  }

  VehicleMapData copyWith({
    String? deviceId,
    String? vehicleNo,
    LatLng? position,
    double? speed,
    double? heading,
    String? driverStatus,
    bool? hasAlert,
    String? alertType,
    DateTime? timestamp,
  }) {
    return VehicleMapData(
      deviceId: deviceId ?? this.deviceId,
      vehicleNo: vehicleNo ?? this.vehicleNo,
      position: position ?? this.position,
      speed: speed ?? this.speed,
      heading: heading ?? this.heading,
      driverStatus: driverStatus ?? this.driverStatus,
      hasAlert: hasAlert ?? this.hasAlert,
      alertType: alertType ?? this.alertType,
      timestamp: timestamp ?? this.timestamp,
    );
  }
}

/// Animated vehicle marker that smoothly transitions between positions
class AnimatedVehicleMarker extends StatefulWidget {
  final VehicleMapData vehicle;
  final VoidCallback? onTap;
  final bool isSelected;
  final Duration animationDuration;

  const AnimatedVehicleMarker({
    super.key,
    required this.vehicle,
    this.onTap,
    this.isSelected = false,
    this.animationDuration = const Duration(milliseconds: 1000),
  });

  @override
  State<AnimatedVehicleMarker> createState() => _AnimatedVehicleMarkerState();
}

class _AnimatedVehicleMarkerState extends State<AnimatedVehicleMarker>
    with TickerProviderStateMixin {
  late AnimationController _positionController;
  late AnimationController _rotationController;
  late Animation<double> _latAnimation;
  late Animation<double> _lngAnimation;
  late Animation<double> _rotationAnimation;

  LatLng _currentPosition = const LatLng(0, 0);
  double _currentHeading = 0;

  @override
  void initState() {
    super.initState();
    _currentPosition = widget.vehicle.position;
    _currentHeading = widget.vehicle.heading;

    _positionController = AnimationController(
      duration: widget.animationDuration,
      vsync: this,
    );

    _rotationController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );

    _latAnimation = Tween<double>(
      begin: _currentPosition.latitude,
      end: _currentPosition.latitude,
    ).animate(CurvedAnimation(
      parent: _positionController,
      curve: Curves.easeInOut,
    ));

    _lngAnimation = Tween<double>(
      begin: _currentPosition.longitude,
      end: _currentPosition.longitude,
    ).animate(CurvedAnimation(
      parent: _positionController,
      curve: Curves.easeInOut,
    ));

    _rotationAnimation = Tween<double>(
      begin: _currentHeading,
      end: _currentHeading,
    ).animate(CurvedAnimation(
      parent: _rotationController,
      curve: Curves.easeInOut,
    ));
  }

  @override
  void didUpdateWidget(AnimatedVehicleMarker oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.vehicle.position != widget.vehicle.position) {
      _animateToNewPosition(widget.vehicle.position);
    }

    if (oldWidget.vehicle.heading != widget.vehicle.heading) {
      _animateToNewHeading(widget.vehicle.heading);
    }
  }

  void _animateToNewPosition(LatLng newPosition) {
    _latAnimation = Tween<double>(
      begin: _currentPosition.latitude,
      end: newPosition.latitude,
    ).animate(CurvedAnimation(
      parent: _positionController,
      curve: Curves.easeInOut,
    ));

    _lngAnimation = Tween<double>(
      begin: _currentPosition.longitude,
      end: newPosition.longitude,
    ).animate(CurvedAnimation(
      parent: _positionController,
      curve: Curves.easeInOut,
    ));

    _positionController.forward(from: 0).then((_) {
      _currentPosition = newPosition;
    });
  }

  void _animateToNewHeading(double newHeading) {
    // Handle wrap-around for smooth rotation
    double startHeading = _currentHeading;
    double endHeading = newHeading;

    // Find shortest rotation path
    double diff = endHeading - startHeading;
    if (diff > 180) {
      startHeading += 360;
    } else if (diff < -180) {
      endHeading += 360;
    }

    _rotationAnimation = Tween<double>(
      begin: startHeading,
      end: endHeading,
    ).animate(CurvedAnimation(
      parent: _rotationController,
      curve: Curves.easeInOut,
    ));

    _rotationController.forward(from: 0).then((_) {
      _currentHeading = newHeading;
    });
  }

  @override
  void dispose() {
    _positionController.dispose();
    _rotationController.dispose();
    super.dispose();
  }

  Color _getStatusColor() {
    if (widget.vehicle.hasAlert) {
      return Colors.red;
    }
    switch (widget.vehicle.driverStatus.toLowerCase()) {
      case 'active':
        return AppColors.success;
      case 'yawning':
      case 'fatigued':
        return Colors.orange;
      case 'sleeping':
      case 'drowsy':
        return Colors.red;
      case 'distracted':
        return Colors.purple;
      default:
        return AppColors.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_positionController, _rotationController]),
      builder: (context, child) {
        return GestureDetector(
          onTap: widget.onTap,
          child: Transform.rotate(
            angle: _rotationAnimation.value * math.pi / 180,
            child: _buildMarker(),
          ),
        );
      },
    );
  }

  Widget _buildMarker() {
    final color = _getStatusColor();
    final size = widget.isSelected ? 48.0 : 40.0;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(
          color: widget.isSelected ? Colors.white : Colors.white70,
          width: widget.isSelected ? 3 : 2,
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.4),
            blurRadius: widget.isSelected ? 12 : 8,
            spreadRadius: widget.isSelected ? 2 : 1,
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Vehicle icon (arrow pointing up = direction of travel)
          Icon(
            Icons.navigation,
            color: Colors.white,
            size: size * 0.5,
          ),
          // Alert indicator
          if (widget.vehicle.hasAlert)
            Positioned(
              top: 0,
              right: 0,
              child: Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: Colors.red,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: const Icon(
                  Icons.warning,
                  color: Colors.white,
                  size: 8,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Vehicle info popup widget
class VehicleInfoPopup extends StatelessWidget {
  final VehicleMapData vehicle;
  final VoidCallback? onClose;
  final VoidCallback? onViewDetails;

  const VehicleInfoPopup({
    super.key,
    required this.vehicle,
    this.onClose,
    this.onViewDetails,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 8,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Container(
        width: 280,
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    vehicle.vehicleNo,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 20),
                  onPressed: onClose,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _buildInfoRow(Icons.speed, 'Speed', '${vehicle.speed.toStringAsFixed(1)} km/h'),
            _buildInfoRow(Icons.person, 'Driver Status', vehicle.driverStatus),
            _buildInfoRow(
              Icons.location_on,
              'Location',
              '${vehicle.position.latitude.toStringAsFixed(4)}, ${vehicle.position.longitude.toStringAsFixed(4)}',
            ),
            if (vehicle.hasAlert) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.warning, color: Colors.red, size: 16),
                    const SizedBox(width: 8),
                    Text(
                      vehicle.alertType ?? 'Alert Active',
                      style: const TextStyle(
                        color: Colors.red,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (onViewDetails != null) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: onViewDetails,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('View Details'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 16, color: AppColors.textSecondary),
          const SizedBox(width: 8),
          Text(
            '$label: ',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.w500,
                fontSize: 13,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
