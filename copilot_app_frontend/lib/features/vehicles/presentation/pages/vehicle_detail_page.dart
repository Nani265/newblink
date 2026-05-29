import 'dart:async';
import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_cancellable_tile_provider/flutter_map_cancellable_tile_provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/bloc/auth_cubit.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../../../core/widgets/fullscreen_image_viewer.dart';
import '../../../drivers/data/models/face_recognition_models.dart';
import '../../../drivers/presentation/widgets/vehicle_current_driver_widget.dart';
import '../../data/models/trip_model.dart';
import '../../data/models/vehicle_detail_model.dart';
import '../bloc/vehicle_detail_cubit.dart';
import '../widgets/vehicle_aps_alerts_card.dart';
import '../widgets/vehicle_aps_feed_card.dart';
import '../widgets/vehicle_trip_logs_card.dart';

class VehicleDetailPage extends StatelessWidget {
  final String? vehicleId;

  const VehicleDetailPage({super.key, this.vehicleId});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) {
        final cubit = sl<VehicleDetailCubit>();
        if (vehicleId != null) {
          cubit.loadVehicleDetail(int.tryParse(vehicleId!) ?? 0);
        }
        return cubit;
      },
      child: const VehicleDetailView(),
    );
  }
}

class VehicleDetailView extends StatefulWidget {
  const VehicleDetailView({super.key});

  @override
  State<VehicleDetailView> createState() => _VehicleDetailViewState();
}

class _VehicleDetailViewState extends State<VehicleDetailView> {
  Timer? _refreshTimer;
  final MapController _mapController = MapController();
  LatLng? _previousLocation;
  double _currentHeading = 0;
  bool _isAutoFocusEnabled = true;

  @override
  void initState() {
    super.initState();
    // Start periodic refresh for live location (every 10 seconds)
    _refreshTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      final state = context.read<VehicleDetailCubit>().state;
      if (state is VehicleDetailLoaded) {
        context.read<VehicleDetailCubit>().refreshLiveLocation(
          state.vehicle.id,
        );
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _mapController.dispose();
    super.dispose();
  }

  void _focusOnVehicle(double lat, double lng) {
    try {
      _mapController.move(LatLng(lat, lng), _mapController.camera.zoom);
    } catch (_) {
      // Map controller may not be ready yet
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: BlocListener<VehicleDetailCubit, VehicleDetailState>(
        listener: (context, state) {
          // Auto-focus on vehicle when location updates
          if (_isAutoFocusEnabled &&
              state is VehicleDetailLoaded &&
              state.liveLocation != null) {
            _focusOnVehicle(
              state.liveLocation!.latitude,
              state.liveLocation!.longitude,
            );
          }
        },
        child: BlocBuilder<VehicleDetailCubit, VehicleDetailState>(
          builder: (context, state) {
            if (state is VehicleDetailLoading) {
              return const Center(child: CircularProgressIndicator());
            }

            if (state is VehicleDetailError) {
              return Center(
                child: Text(
                  state.message,
                  style: GoogleFonts.inter(color: AppColors.error),
                ),
              );
            }

            if (state is VehicleDetailLoaded) {
              return SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    _buildTopSection(state.vehicle, state.tripLogs),
                    const SizedBox(height: 24),
                    _buildBottomSection(state.vehicle, state.liveLocation),
                    const SizedBox(height: 24),
                    _buildCurrentDriverSection(state.vehicle.id),
                  ],
                ),
              );
            }

            return const SizedBox.shrink();
          },
        ),
      ),
    );
  }

  Widget _buildTopSection(
    VehicleDetailModel vehicle,
    List<TripLogEntry> tripLogs,
  ) {
    return Column(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 700) {
              return Column(
                children: [
                  _buildVehicleInfoCard(vehicle),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 280,
                    child: VehicleTripLogsCard(vehicleId: vehicle.id),
                  ),
                ],
              );
            }
            return SizedBox(
              height: 280,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(flex: 2, child: _buildVehicleInfoCard(vehicle)),
                  const SizedBox(width: 24),
                  Expanded(
                    flex: 2,
                    child: VehicleTripLogsCard(vehicleId: vehicle.id),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildCurrentDriverSection(int vehicleId) {
    return FutureBuilder<VehicleCurrentDriverModel?>(
      future: _fetchCurrentDriver(vehicleId),
      builder: (context, snapshot) {
        return VehicleCurrentDriverWidget(
          currentDriver: snapshot.data,
          isLoading: snapshot.connectionState == ConnectionState.waiting,
          onRefresh: () {
            setState(() {});
          },
        );
      },
    );
  }

  Future<VehicleCurrentDriverModel?> _fetchCurrentDriver(int vehicleId) async {
    try {
      final apiClient = sl<ApiClient>();
      final response = await apiClient.get(
        '/vehicles/$vehicleId/current-driver',
      );
      if (response['success'] == true && response['data'] != null) {
        return VehicleCurrentDriverModel.fromJson(response['data']);
      }
    } catch (e) {
      // Silently fail - widget handles null case
    }
    return null;
  }

  Widget _buildVehicleInfoCard(VehicleDetailModel vehicle) {
    final vehicleCode = vehicle.vehicleCode.isNotEmpty
        ? vehicle.vehicleCode
        : vehicle.id.toString();

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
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
                    Expanded(child: _buildInfoItem('Vehicle ID', vehicleCode)),
                    Expanded(
                      child: _buildInfoItem('Stream ID', vehicle.id.toString()),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _buildInfoItem(
                        'Vehicle Number',
                        vehicle.plateNumber,
                      ),
                    ),
                    Expanded(
                      child: _buildInfoItem(
                        'APS Score',
                        '${vehicle.apsScore.toStringAsFixed(2)}/5',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _buildInfoItem(
                        'Total Alerts',
                        '${vehicle.totalAlerts}',
                      ),
                    ),
                    Expanded(
                      child: _buildInfoItem(
                        'Vehicle Name',
                        vehicle.vehicleName,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                BlocBuilder<VehicleDetailCubit, VehicleDetailState>(
                  builder: (context, state) {
                    String vehicleStatus = 'Idle';
                    if (state is VehicleDetailLoaded &&
                        state.liveLocation != null) {
                      vehicleStatus = state.liveLocation!.vehicleStatus;
                    }
                    return Row(
                      children: [
                        Expanded(
                          child: _buildStatusItem(
                            'Status',
                            vehicleStatus,
                            vehicleStatus == 'Running',
                          ),
                        ),
                        const Spacer(),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(width: 24),
          Expanded(
            flex: 1,
            child: Container(
              height: 180,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: AppColors.background,
              ),
              child:
                  vehicle.vehicleImage != null &&
                      vehicle.vehicleImage!.isNotEmpty
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.network(
                        vehicle.vehicleImage!,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) =>
                            _buildPlaceholderImage(),
                      ),
                    )
                  : _buildPlaceholderImage(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlaceholderImage() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.blue.shade900, Colors.green.shade700],
        ),
      ),
      child: const Center(
        child: Icon(LucideIcons.bus, size: 48, color: Colors.white),
      ),
    );
  }

  Widget _buildInfoItem(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildStatusItem(String label, String value, bool isRunning) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: isRunning ? AppColors.success : AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildDriverStatusItem(String label, String value) {
    // Determine color based on driver status
    Color statusColor;
    switch (value) {
      case 'Active':
        statusColor = AppColors.success;
        break;
      case 'Idle':
        statusColor = AppColors.textSecondary;
        break;
      case 'Drowsy/Sleeping':
      case 'Rash Driving':
        statusColor = AppColors.error;
        break;
      case 'Fatigued':
      case 'Over Speeding':
      case 'No Face':
        statusColor = const Color(0xFFFF9F43); // Orange for warnings
        break;
      default:
        statusColor = AppColors.textPrimary;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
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
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: statusColor,
          ),
        ),
      ],
    );
  }

  Widget _buildSmallDropdown(String value) {
    return Container(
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
    );
  }

  Widget _buildBottomSection(
    VehicleDetailModel vehicle,
    VehicleLiveLocation? liveLocation,
  ) {
    final apsAlertsCard = VehicleApsAlertsCard(
      vehicleId: vehicle.id,
      initialFatigue: vehicle.sleepingCount + vehicle.ecSleepingCount,
      initialOverspeed: vehicle.overSpeedingCount,
      initialDistraction: vehicle.yawningCount,
      initialNoFace: vehicle.noFaceCount,
    );
    final apsFeedCard = Builder(
      builder: (context) {
        final authState = context.read<AuthCubit>().state;
        final isFleetOwner =
            authState is AuthAuthenticated && authState.user.isFleetOwner;
        return VehicleApsFeedCard(
          vehicleId: vehicle.id,
          useDetailedLayout: isFleetOwner,
        );
      },
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 900) {
          return Column(
            children: [
              _buildMapCard(liveLocation),
              const SizedBox(height: 24),
              apsAlertsCard,
              const SizedBox(height: 24),
              apsFeedCard,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 2, child: _buildMapCard(liveLocation)),
            const SizedBox(width: 24),
            Expanded(flex: 2, child: apsAlertsCard),
            const SizedBox(width: 24),
            Expanded(flex: 2, child: apsFeedCard),
          ],
        );
      },
    );
  }

  Widget _buildMapCard(VehicleLiveLocation? liveLocation) {
    // Default to Chennai if no location
    final lat = liveLocation?.latitude ?? 13.0827;
    final lng = liveLocation?.longitude ?? 80.2707;
    final center = LatLng(lat, lng);
    final isLocationOnline = liveLocation?.isRunning ?? false;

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
            children: [
              Flexible(
                child: Row(
                  children: [
                    Text(
                      'Live Location',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Live indicator
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color:
                            (isLocationOnline
                                    ? AppColors.success
                                    : AppColors.textSecondary)
                                .withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: isLocationOnline
                                  ? AppColors.success
                                  : AppColors.textSecondary,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isLocationOnline ? 'LIVE' : 'OFFLINE',
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: isLocationOnline
                                  ? AppColors.success
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (liveLocation != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: liveLocation.driverStatus == 'Active'
                        ? AppColors.success.withValues(alpha: 0.15)
                        : AppColors.error.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '${liveLocation.speed.toStringAsFixed(0)} km/h',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: liveLocation.driverStatus == 'Active'
                          ? AppColors.success
                          : AppColors.error,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: liveLocation != null
                  ? FlutterMap(
                      mapController: _mapController,
                      options: MapOptions(
                        initialCenter: center,
                        initialZoom: 15.0,
                      ),
                      children: [
                        TileLayer(
                          urlTemplate:
                              'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName: 'com.sapience.dashboard',
                          tileProvider: CancellableNetworkTileProvider(),
                        ),
                        MarkerLayer(
                          markers: [
                            Marker(
                              point: center,
                              width: 50,
                              height: 50,
                              child: _AnimatedVehicleMarker(
                                position: center,
                                previousPosition: _previousLocation,
                                heading: _currentHeading,
                                status: liveLocation.driverStatus,
                                onPositionUpdated: (newHeading) {
                                  WidgetsBinding.instance.addPostFrameCallback((
                                    _,
                                  ) {
                                    if (mounted) {
                                      setState(() {
                                        _previousLocation = center;
                                        _currentHeading = newHeading;
                                      });
                                    }
                                  });
                                },
                              ),
                            ),
                          ],
                        ),
                      ],
                    )
                  : Container(
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              LucideIcons.mapPinOff,
                              size: 48,
                              color: AppColors.textSecondary.withValues(
                                alpha: 0.5,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'No live location available for this vehicle.',
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
          ),
          if (liveLocation != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                _buildLocationInfo(
                  'Lat',
                  liveLocation.latitude.toStringAsFixed(4),
                ),
                const SizedBox(width: 16),
                _buildLocationInfo(
                  'Lng',
                  liveLocation.longitude.toStringAsFixed(4),
                ),
                const Spacer(),
                Text(
                  'Updates every 10s',
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLocationInfo(String label, String value) {
    return Row(
      children: [
        Text(
          '$label: ',
          style: GoogleFonts.inter(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
        ),
        Text(
          value,
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

class MapGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.blue.shade300.withValues(alpha: 0.3)
      ..strokeWidth = 0.5;

    for (var i = 0; i < 10; i++) {
      final y = size.height * i / 10;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }

    for (var i = 0; i < 10; i++) {
      final x = size.width * i / 10;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// Animated vehicle marker for smooth position and rotation transitions
class _AnimatedVehicleMarker extends StatefulWidget {
  final LatLng position;
  final LatLng? previousPosition;
  final double heading;
  final String status;
  final Function(double)? onPositionUpdated;

  const _AnimatedVehicleMarker({
    required this.position,
    this.previousPosition,
    required this.heading,
    required this.status,
    this.onPositionUpdated,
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
      duration: const Duration(milliseconds: 800),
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

    // Calculate new heading if position changed
    if (widget.previousPosition != null &&
        (oldWidget.position.latitude != widget.position.latitude ||
            oldWidget.position.longitude != widget.position.longitude)) {
      final newHeading = _calculateHeading(
        widget.previousPosition!,
        widget.position,
      );

      _rotationAnimation = Tween<double>(
        begin: _currentRotation,
        end: newHeading,
      ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));

      _controller.forward(from: 0).then((_) {
        _currentRotation = newHeading;
        widget.onPositionUpdated?.call(newHeading);
      });
    }
  }

  double _calculateHeading(LatLng from, LatLng to) {
    final dLon = (to.longitude - from.longitude) * math.pi / 180;
    final lat1 = from.latitude * math.pi / 180;
    final lat2 = to.latitude * math.pi / 180;

    final y = math.sin(dLon) * math.cos(lat2);
    final x =
        math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(dLon);

    return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Color get _statusColor {
    switch (widget.status.toLowerCase()) {
      case 'sleeping':
      case 'drowsy':
        return Colors.red;
      case 'yawning':
      case 'fatigued':
        return Colors.orange;
      default:
        return AppColors.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _rotationAnimation,
      builder: (context, child) {
        return Transform.rotate(
          angle: _rotationAnimation.value * math.pi / 180,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: _statusColor,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: [
                BoxShadow(
                  color: _statusColor.withValues(alpha: 0.4),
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
        );
      },
    );
  }
}
