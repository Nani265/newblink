import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_cancellable_tile_provider/flutter_map_cancellable_tile_provider.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/services/websocket_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../bloc/live_map_cubit.dart';
import '../widgets/animated_vehicle_marker.dart';

class LiveMapPage extends StatelessWidget {
  const LiveMapPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => LiveMapCubit(sl<WebSocketService>())..initialize(),
      child: const _LiveMapView(),
    );
  }
}

class _LiveMapView extends StatefulWidget {
  const _LiveMapView();

  @override
  State<_LiveMapView> createState() => _LiveMapViewState();
}

class _LiveMapViewState extends State<_LiveMapView> {
  final MapController _mapController = MapController();
  bool _showVehicleList = true;

  // Default center (Bangalore, India)
  static const _defaultCenter = LatLng(12.9716, 77.5946);
  static const _defaultZoom = 12.0;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LiveMapCubit, LiveMapState>(
      builder: (context, state) {
        if (state is LiveMapLoading) {
          return const Center(child: CircularProgressIndicator());
        }

        if (state is LiveMapError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(LucideIcons.alertCircle, size: 48, color: Colors.red),
                const SizedBox(height: 16),
                Text(state.message),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => context.read<LiveMapCubit>().initialize(),
                  child: const Text('Retry'),
                ),
              ],
            ),
          );
        }

        if (state is LiveMapConnected) {
          return _buildMapView(context, state);
        }

        return const SizedBox.shrink();
      },
    );
  }

  Widget _buildMapView(BuildContext context, LiveMapConnected state) {
    return Stack(
      children: [
        // Map
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: _defaultCenter,
            initialZoom: _defaultZoom,
            onTap: (_, __) {
              context.read<LiveMapCubit>().selectVehicle(null);
            },
          ),
          children: [
            // Tile layer
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.sapience.dashboard',
              tileProvider: CancellableNetworkTileProvider(),
            ),
            // Vehicle markers
            MarkerLayer(
              markers: state.vehicles.values.map((vehicle) {
                return Marker(
                  point: vehicle.position,
                  width: 50,
                  height: 50,
                  child: AnimatedVehicleMarker(
                    vehicle: vehicle,
                    isSelected: state.selectedVehicleId == vehicle.deviceId,
                    onTap: () {
                      context.read<LiveMapCubit>().selectVehicle(vehicle.deviceId);
                      _mapController.move(vehicle.position, _mapController.camera.zoom);
                    },
                  ),
                );
              }).toList(),
            ),
          ],
        ),

        // Stats bar at top
        Positioned(
          top: 16,
          left: 16,
          right: 16,
          child: _buildStatsBar(state),
        ),

        // Control buttons
        Positioned(
          right: 16,
          bottom: 100,
          child: _buildControlButtons(context, state),
        ),

        // Vehicle list panel
        if (_showVehicleList)
          Positioned(
            left: 16,
            top: 100,
            bottom: 16,
            child: _buildVehicleListPanel(context, state),
          ),

        // Toggle vehicle list button
        Positioned(
          left: _showVehicleList ? 296 : 16,
          top: 100,
          child: _buildToggleListButton(),
        ),

        // Selected vehicle popup
        if (state.selectedVehicleId != null)
          Positioned(
            bottom: 16,
            left: 0,
            right: 0,
            child: Center(
              child: _buildSelectedVehiclePopup(context, state),
            ),
          ),
      ],
    );
  }

  Widget _buildStatsBar(LiveMapConnected state) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildStatItem(
            icon: LucideIcons.car,
            label: 'Total',
            value: state.stats.totalVehicles.toString(),
            color: AppColors.primary,
          ),
          _buildStatDivider(),
          _buildStatItem(
            icon: LucideIcons.checkCircle,
            label: 'Active',
            value: state.stats.activeVehicles.toString(),
            color: AppColors.success,
          ),
          _buildStatDivider(),
          _buildStatItem(
            icon: LucideIcons.alertTriangle,
            label: 'Alerts',
            value: state.stats.alertCount.toString(),
            color: Colors.red,
          ),
          _buildStatDivider(),
          _buildStatItem(
            icon: LucideIcons.moon,
            label: 'Drowsy',
            value: state.stats.drowsyCount.toString(),
            color: Colors.orange,
          ),
          _buildStatDivider(),
          _buildStatItem(
            icon: LucideIcons.gauge,
            label: 'Speeding',
            value: state.stats.overspeedingCount.toString(),
            color: Colors.purple,
          ),
          if (state.isSimulating) ...[
            _buildStatDivider(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.green),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.green,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Simulating',
                    style: TextStyle(
                      color: Colors.green,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatItem({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 6),
            Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildStatDivider() {
    return Container(
      width: 1,
      height: 40,
      color: AppColors.border,
    );
  }

  Widget _buildControlButtons(BuildContext context, LiveMapConnected state) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Zoom in
        _buildControlButton(
          icon: LucideIcons.plus,
          onPressed: () {
            _mapController.move(
              _mapController.camera.center,
              _mapController.camera.zoom + 1,
            );
          },
        ),
        const SizedBox(height: 8),
        // Zoom out
        _buildControlButton(
          icon: LucideIcons.minus,
          onPressed: () {
            _mapController.move(
              _mapController.camera.center,
              _mapController.camera.zoom - 1,
            );
          },
        ),
        const SizedBox(height: 16),
        // Fit all vehicles
        _buildControlButton(
          icon: LucideIcons.maximize2,
          tooltip: 'Fit all vehicles',
          onPressed: () => _fitAllVehicles(state),
        ),
        const SizedBox(height: 16),
        // Start/Stop simulation
        _buildControlButton(
          icon: state.isSimulating ? LucideIcons.pause : LucideIcons.play,
          tooltip: state.isSimulating ? 'Stop simulation' : 'Start simulation',
          color: state.isSimulating ? Colors.orange : AppColors.success,
          onPressed: () {
            if (state.isSimulating) {
              context.read<LiveMapCubit>().stopSimulation();
            } else {
              context.read<LiveMapCubit>().startSimulation();
            }
          },
        ),
        const SizedBox(height: 8),
        // Clear data
        _buildControlButton(
          icon: LucideIcons.trash2,
          tooltip: 'Clear all data',
          color: Colors.red,
          onPressed: () => context.read<LiveMapCubit>().clearData(),
        ),
      ],
    );
  }

  Widget _buildControlButton({
    required IconData icon,
    required VoidCallback onPressed,
    String? tooltip,
    Color? color,
  }) {
    final button = Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: IconButton(
        icon: Icon(icon, size: 20, color: color ?? AppColors.textPrimary),
        onPressed: onPressed,
      ),
    );

    if (tooltip != null) {
      return Tooltip(message: tooltip, child: button);
    }
    return button;
  }

  Widget _buildToggleListButton() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: IconButton(
        icon: Icon(
          _showVehicleList ? LucideIcons.panelLeftClose : LucideIcons.panelLeftOpen,
          size: 20,
        ),
        onPressed: () {
          setState(() {
            _showVehicleList = !_showVehicleList;
          });
        },
      ),
    );
  }

  Widget _buildVehicleListPanel(BuildContext context, LiveMapConnected state) {
    final vehicles = state.vehicles.values.toList()
      ..sort((a, b) {
        // Sort by alert status first, then by vehicle number
        if (a.hasAlert && !b.hasAlert) return -1;
        if (!a.hasAlert && b.hasAlert) return 1;
        return a.vehicleNo.compareTo(b.vehicleNo);
      });

    return Container(
      width: 280,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(LucideIcons.car, size: 20, color: AppColors.primary),
                const SizedBox(width: 8),
                Text(
                  'Vehicles (${vehicles.length})',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: vehicles.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          LucideIcons.car,
                          size: 48,
                          color: AppColors.textSecondary.withValues(alpha: 0.5),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'No vehicles',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: () {
                            context.read<LiveMapCubit>().startSimulation();
                          },
                          icon: const Icon(LucideIcons.play, size: 16),
                          label: const Text('Start Simulation'),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    itemCount: vehicles.length,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemBuilder: (context, index) {
                      final vehicle = vehicles[index];
                      final isSelected = state.selectedVehicleId == vehicle.deviceId;

                      return _buildVehicleListItem(context, vehicle, isSelected);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildVehicleListItem(
    BuildContext context,
    VehicleMapData vehicle,
    bool isSelected,
  ) {
    Color statusColor;
    switch (vehicle.driverStatus.toLowerCase()) {
      case 'active':
        statusColor = AppColors.success;
        break;
      case 'drowsy':
      case 'sleeping':
        statusColor = Colors.red;
        break;
      case 'fatigued':
      case 'yawning':
        statusColor = Colors.orange;
        break;
      default:
        statusColor = AppColors.primary;
    }

    return Material(
      color: isSelected ? AppColors.primary.withValues(alpha: 0.1) : Colors.transparent,
      child: InkWell(
        onTap: () {
          context.read<LiveMapCubit>().selectVehicle(vehicle.deviceId);
          _mapController.move(vehicle.position, 15);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(
                color: isSelected ? AppColors.primary : Colors.transparent,
                width: 3,
              ),
            ),
          ),
          child: Row(
            children: [
              // Status indicator
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                  border: Border.all(color: statusColor, width: 2),
                ),
                child: Icon(
                  vehicle.hasAlert ? LucideIcons.alertTriangle : LucideIcons.car,
                  size: 16,
                  color: statusColor,
                ),
              ),
              const SizedBox(width: 12),
              // Vehicle info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      vehicle.vehicleNo,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(
                          LucideIcons.gauge,
                          size: 12,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${vehicle.speed.toStringAsFixed(0)} km/h',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            vehicle.driverStatus,
                            style: TextStyle(
                              fontSize: 10,
                              color: statusColor,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              // Alert badge
              if (vehicle.hasAlert)
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.red,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    LucideIcons.alertTriangle,
                    size: 12,
                    color: Colors.white,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSelectedVehiclePopup(BuildContext context, LiveMapConnected state) {
    final vehicle = state.vehicles[state.selectedVehicleId];
    if (vehicle == null) return const SizedBox.shrink();

    return VehicleInfoPopup(
      vehicle: vehicle,
      onClose: () => context.read<LiveMapCubit>().selectVehicle(null),
      onViewDetails: () {
        // Navigate to vehicle details if needed
      },
    );
  }

  void _fitAllVehicles(LiveMapConnected state) {
    if (state.vehicles.isEmpty) return;

    final positions = state.vehicles.values.map((v) => v.position).toList();

    if (positions.length == 1) {
      _mapController.move(positions.first, 15);
      return;
    }

    double minLat = positions.first.latitude;
    double maxLat = positions.first.latitude;
    double minLng = positions.first.longitude;
    double maxLng = positions.first.longitude;

    for (final pos in positions) {
      if (pos.latitude < minLat) minLat = pos.latitude;
      if (pos.latitude > maxLat) maxLat = pos.latitude;
      if (pos.longitude < minLng) minLng = pos.longitude;
      if (pos.longitude > maxLng) maxLng = pos.longitude;
    }

    final bounds = LatLngBounds(
      LatLng(minLat, minLng),
      LatLng(maxLat, maxLng),
    );

    _mapController.fitCamera(
      CameraFit.bounds(
        bounds: bounds,
        padding: const EdgeInsets.all(50),
      ),
    );
  }
}
