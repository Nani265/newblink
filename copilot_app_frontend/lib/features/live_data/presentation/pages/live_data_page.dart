import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_cancellable_tile_provider/flutter_map_cancellable_tile_provider.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_colors.dart';

class LiveDataPage extends StatefulWidget {
  const LiveDataPage({super.key});

  @override
  State<LiveDataPage> createState() => _LiveDataPageState();
}

class _LiveDataPageState extends State<LiveDataPage> with SingleTickerProviderStateMixin {
  final List<LiveDataEntry> _dataEntries = [];
  final Map<String, VehicleMapData> _vehicleMap = {};
  WebSocketChannel? _channel;
  bool _isConnected = false;
  bool _isLoading = false;
  bool _isSimulating = false;
  LiveDataStats? _stats;
  Timer? _statsTimer;
  Timer? _staleCheckTimer;
  late TabController _tabController;
  final MapController _mapController = MapController();
  String? _selectedVehicleId;
  String? _followingVehicleId; // Vehicle to auto-follow on map
  bool _autoFollowEnabled = true; // Auto-center map on updates

  // Use AppConfig for API URL
  String get _baseUrl {
    // Remove trailing /api if present since we add it in the calls
    final url = AppConfig.apiBaseUrl;
    if (url.endsWith('/api')) {
      return url.substring(0, url.length - 4);
    }
    return url;
  }

  String get _wsUrl {
    // Convert http(s) URL to ws(s) URL
    final apiUrl = Uri.parse(AppConfig.apiBaseUrl);
    final scheme = apiUrl.scheme == 'https' ? 'wss' : 'ws';
    final port = apiUrl.port != 80 && apiUrl.port != 443 ? ':${apiUrl.port}' : '';
    return '$scheme://${apiUrl.host}$port/api/live-data/ws';
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadRecentData();
    _connectWebSocket();
    _startStatsTimer();
    _startStaleCheckTimer();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _channel?.sink.close();
    _statsTimer?.cancel();
    _staleCheckTimer?.cancel();
    super.dispose();
  }

  // Check for stale vehicles and keep them visible but mark as stale
  void _startStaleCheckTimer() {
    _staleCheckTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (!mounted) return;
      // Don't remove vehicles, just update UI to show they're stale if needed
      // This prevents markers from vanishing
      setState(() {});
    });
  }

  void _startStatsTimer() {
    _statsTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      _loadStats();
    });
    _loadStats();
  }

  Future<void> _loadStats() async {
    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/api/live-data/stats'),
      );
      if (response.statusCode == 200) {
        setState(() {
          _stats = LiveDataStats.fromJson(jsonDecode(response.body));
        });
      }
    } catch (e) {
      debugPrint('Error loading stats: $e');
    }
  }

  Future<void> _loadRecentData() async {
    setState(() => _isLoading = true);
    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/api/live-data/recent'),
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final entries = (data['data'] as List)
            .map((e) => LiveDataEntry.fromJson(e))
            .toList();
        setState(() {
          _dataEntries.clear();
          _dataEntries.addAll(entries);
        });
      }
    } catch (e) {
      debugPrint('Error loading recent data: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _connectWebSocket() {
    try {
      _channel = WebSocketChannel.connect(Uri.parse(_wsUrl));
      setState(() => _isConnected = true);

      _channel!.stream.listen(
        (message) {
          final entry = LiveDataEntry.fromJson(jsonDecode(message));
          setState(() {
            _dataEntries.insert(0, entry);
            if (_dataEntries.length > 100) {
              _dataEntries.removeLast();
            }
            // Update vehicle map for live map view
            _updateVehicleMap(entry);
          });
        },
        onError: (error) {
          debugPrint('WebSocket error: $error');
          setState(() => _isConnected = false);
          _reconnectWebSocket();
        },
        onDone: () {
          setState(() => _isConnected = false);
          _reconnectWebSocket();
        },
      );
    } catch (e) {
      debugPrint('WebSocket connection error: $e');
      setState(() => _isConnected = false);
    }
  }

  void _reconnectWebSocket() {
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted && !_isConnected) {
        _connectWebSocket();
      }
    });
  }

  void _updateVehicleMap(LiveDataEntry entry) {
    final lat = double.tryParse(entry.lat);
    final lng = double.tryParse(entry.long);
    if (lat == null || lng == null || lat == 0 || lng == 0) return;

    final newPosition = LatLng(lat, lng);
    final existingVehicle = _vehicleMap[entry.deviceId];

    // Calculate heading only if position actually changed
    double heading = existingVehicle?.heading ?? 0;
    if (existingVehicle != null) {
      final distance = _calculateDistance(existingVehicle.position, newPosition);
      // Only update heading if moved more than 5 meters
      if (distance > 5) {
        heading = _calculateHeading(existingVehicle.position, newPosition);
      }
    }

    final alerts = _getActiveAlerts(entry.driverStatus);
    String status = 'Active';
    if (entry.driverStatus.sleeping > 0) {
      status = 'Drowsy';
    } else if (entry.driverStatus.yawning > 0) {
      status = 'Fatigued';
    }

    // Parse speed, keep previous speed if new speed is 0 and we're still moving
    double newSpeed = double.tryParse(entry.speed) ?? 0;
    if (newSpeed == 0 && existingVehicle != null) {
      // If speed suddenly becomes 0, use a smoothed value
      final timeDiff = DateTime.now().difference(existingVehicle.timestamp).inSeconds;
      if (timeDiff < 3) {
        // Keep previous speed for short gaps
        newSpeed = existingVehicle.speed * 0.8; // Gradual decrease
      }
    }

    _vehicleMap[entry.deviceId] = VehicleMapData(
      deviceId: entry.deviceId,
      vehicleNo: entry.vehicleNo,
      driverId: entry.driverId,
      position: newPosition,
      previousPosition: existingVehicle?.position,
      heading: heading,
      speed: newSpeed,
      status: status,
      hasAlert: alerts.isNotEmpty,
      alertType: alerts.isNotEmpty ? alerts.first : null,
      timestamp: DateTime.now(),
    );

    // Auto-follow: center map on the vehicle if enabled
    if (_autoFollowEnabled && _tabController.index == 1) {
      // If following a specific vehicle, center on it
      if (_followingVehicleId == entry.deviceId || 
          (_followingVehicleId == null && _vehicleMap.length == 1)) {
        _centerOnVehicle(newPosition);
      }
    }
  }

  // Calculate distance between two points in meters
  double _calculateDistance(LatLng from, LatLng to) {
    const double earthRadius = 6371000; // meters
    final dLat = (to.latitude - from.latitude) * math.pi / 180;
    final dLon = (to.longitude - from.longitude) * math.pi / 180;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(from.latitude * math.pi / 180) *
            math.cos(to.latitude * math.pi / 180) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadius * c;
  }

  // Center map on a position smoothly
  void _centerOnVehicle(LatLng position) {
    try {
      _mapController.move(position, _mapController.camera.zoom);
    } catch (e) {
      // Map controller might not be ready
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

  Future<void> _simulateData() async {
    try {
      await http.post(Uri.parse('$_baseUrl/api/live-data/simulate'));
    } catch (e) {
      debugPrint('Error simulating data: $e');
    }
  }

  Future<void> _startSimulation() async {
    setState(() => _isSimulating = true);
    try {
      await http.post(Uri.parse('$_baseUrl/api/live-data/simulate/start'));
    } catch (e) {
      debugPrint('Error starting simulation: $e');
    }
  }

  Future<void> _stopSimulation() async {
    setState(() => _isSimulating = false);
    try {
      await http.post(Uri.parse('$_baseUrl/api/live-data/simulate/stop'));
    } catch (e) {
      debugPrint('Error stopping simulation: $e');
    }
  }

  Future<void> _clearData() async {
    try {
      await http.post(Uri.parse('$_baseUrl/api/live-data/clear'));
      setState(() {
        _dataEntries.clear();
        _vehicleMap.clear();
        _selectedVehicleId = null;
      });
      _loadStats();
    } catch (e) {
      debugPrint('Error clearing data: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Live Data Monitor'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(LucideIcons.list), text: 'Data List'),
            Tab(icon: Icon(LucideIcons.map), text: 'Live Map'),
          ],
        ),
        actions: [
          // Connection status indicator
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: _isConnected ? Colors.green : Colors.red,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _isConnected ? Icons.wifi : Icons.wifi_off,
                  color: Colors.white,
                  size: 16,
                ),
                const SizedBox(width: 4),
                Text(
                  _isConnected ? 'Connected' : 'Disconnected',
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadRecentData,
            tooltip: 'Refresh',
          ),
          IconButton(
            icon: Icon(_isSimulating ? Icons.stop : Icons.play_arrow),
            onPressed: _isSimulating ? _stopSimulation : _startSimulation,
            tooltip: _isSimulating ? 'Stop Simulation' : 'Start Simulation',
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: _clearData,
            tooltip: 'Clear Data',
          ),
        ],
      ),
      body: Column(
        children: [
          // Stats bar
          if (_stats != null) _buildStatsBar(),
          // Tab content
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                // Tab 1: Data List
                _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _dataEntries.isEmpty
                        ? _buildEmptyState()
                        : _buildDataList(),
                // Tab 2: Live Map
                _buildMapView(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMapView() {
    final vehicles = _vehicleMap.values.toList();

    return Stack(
      children: [
        // Map
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: const LatLng(12.9716, 77.5946), // Bangalore
            initialZoom: 12,
            onTap: (_, __) => setState(() => _selectedVehicleId = null),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.sapience.dashboard',
              tileProvider: CancellableNetworkTileProvider(),
            ),
            MarkerLayer(
              markers: vehicles.map((vehicle) => _buildVehicleMarker(vehicle)).toList(),
            ),
          ],
        ),

        // Vehicle count badge
        Positioned(
          top: 16,
          left: 16,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.1),
                  blurRadius: 8,
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(LucideIcons.car, size: 16, color: AppColors.primary),
                const SizedBox(width: 8),
                Text(
                  '${vehicles.length} vehicles',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),

        // Map controls
        Positioned(
          top: 16,
          right: 16,
          child: Column(
            children: [
              _buildMapButton(
                icon: LucideIcons.plus,
                onPressed: () => _mapController.move(
                  _mapController.camera.center,
                  _mapController.camera.zoom + 1,
                ),
              ),
              const SizedBox(height: 8),
              _buildMapButton(
                icon: LucideIcons.minus,
                onPressed: () => _mapController.move(
                  _mapController.camera.center,
                  _mapController.camera.zoom - 1,
                ),
              ),
              const SizedBox(height: 8),
              _buildMapButton(
                icon: LucideIcons.maximize2,
                onPressed: _fitAllVehicles,
                tooltip: 'Fit all vehicles',
              ),
              const SizedBox(height: 8),
              // Auto-follow toggle
              Container(
                decoration: BoxDecoration(
                  color: _autoFollowEnabled ? AppColors.primary : AppColors.surface,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.1),
                      blurRadius: 4,
                    ),
                  ],
                ),
                child: IconButton(
                  icon: Icon(
                    LucideIcons.crosshair,
                    size: 20,
                    color: _autoFollowEnabled ? Colors.white : AppColors.textPrimary,
                  ),
                  onPressed: () {
                    setState(() => _autoFollowEnabled = !_autoFollowEnabled);
                    if (_autoFollowEnabled && _vehicleMap.isNotEmpty) {
                      // Center on first vehicle when enabling
                      final firstVehicle = _vehicleMap.values.first;
                      _centerOnVehicle(firstVehicle.position);
                    }
                  },
                  tooltip: _autoFollowEnabled ? 'Auto-follow ON' : 'Auto-follow OFF',
                  constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                ),
              ),
            ],
          ),
        ),

        // Selected vehicle info
        if (_selectedVehicleId != null && _vehicleMap.containsKey(_selectedVehicleId))
          Positioned(
            bottom: 16,
            left: 16,
            right: 16,
            child: _buildVehicleInfoCard(_vehicleMap[_selectedVehicleId]!),
          ),

        // Empty state for map
        if (vehicles.isEmpty)
          Center(
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 8,
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    LucideIcons.mapPin,
                    size: 48,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'No vehicles on map',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Start simulation to see vehicles',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: _startSimulation,
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Start Simulation'),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Marker _buildVehicleMarker(VehicleMapData vehicle) {
    Color markerColor;
    switch (vehicle.status) {
      case 'Drowsy':
        markerColor = Colors.red;
        break;
      case 'Fatigued':
        markerColor = Colors.orange;
        break;
      default:
        markerColor = Colors.green;
    }

    return Marker(
      point: vehicle.position,
      width: 40,
      height: 40,
      child: GestureDetector(
        onTap: () => setState(() => _selectedVehicleId = vehicle.deviceId),
        child: AnimatedVehicleMarkerWidget(
          vehicle: vehicle,
          color: markerColor,
          isSelected: _selectedVehicleId == vehicle.deviceId,
        ),
      ),
    );
  }

  Widget _buildMapButton({
    required IconData icon,
    required VoidCallback onPressed,
    String? tooltip,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 4,
          ),
        ],
      ),
      child: IconButton(
        icon: Icon(icon, size: 20),
        onPressed: onPressed,
        tooltip: tooltip,
        constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
      ),
    );
  }

  void _fitAllVehicles() {
    if (_vehicleMap.isEmpty) return;

    final positions = _vehicleMap.values.map((v) => v.position).toList();
    if (positions.length == 1) {
      _mapController.move(positions.first, 15);
      return;
    }

    double minLat = positions.first.latitude;
    double maxLat = positions.first.latitude;
    double minLng = positions.first.longitude;
    double maxLng = positions.first.longitude;

    for (final pos in positions) {
      minLat = math.min(minLat, pos.latitude);
      maxLat = math.max(maxLat, pos.latitude);
      minLng = math.min(minLng, pos.longitude);
      maxLng = math.max(maxLng, pos.longitude);
    }

    final bounds = LatLngBounds(
      LatLng(minLat, minLng),
      LatLng(maxLat, maxLng),
    );

    _mapController.fitCamera(
      CameraFit.bounds(bounds: bounds, padding: const EdgeInsets.all(50)),
    );
  }

  Widget _buildVehicleInfoCard(VehicleMapData vehicle) {
    // Extract vehicle ID from deviceId (e.g., "DC01000" -> "1000")
    String? vehicleIdForNavigation;
    if (vehicle.deviceId.startsWith('DC')) {
      final numPart = vehicle.deviceId.substring(2);
      final parsed = int.tryParse(numPart);
      if (parsed != null) {
        vehicleIdForNavigation = parsed.toString();
      }
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 12,
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: _getStatusColor(vehicle.status).withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              LucideIcons.car,
              color: _getStatusColor(vehicle.status),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  vehicle.vehicleNo.isNotEmpty ? vehicle.vehicleNo : vehicle.deviceId,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Driver: ${vehicle.driverId} • ${vehicle.speed.toStringAsFixed(1)} km/h',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: _getStatusColor(vehicle.status).withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              vehicle.status,
              style: TextStyle(
                color: _getStatusColor(vehicle.status),
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(width: 8),
          // Follow button
          IconButton(
            icon: Icon(
              LucideIcons.crosshair,
              color: _followingVehicleId == vehicle.deviceId 
                  ? AppColors.primary 
                  : AppColors.textSecondary,
            ),
            onPressed: () {
              setState(() {
                if (_followingVehicleId == vehicle.deviceId) {
                  _followingVehicleId = null;
                } else {
                  _followingVehicleId = vehicle.deviceId;
                  _autoFollowEnabled = true;
                  _centerOnVehicle(vehicle.position);
                }
              });
            },
            tooltip: _followingVehicleId == vehicle.deviceId 
                ? 'Stop following' 
                : 'Follow this vehicle',
            iconSize: 20,
          ),
          // View Details button
          if (vehicleIdForNavigation != null)
            TextButton.icon(
              onPressed: () => context.go('/vehicles/$vehicleIdForNavigation'),
              icon: const Icon(LucideIcons.externalLink, size: 16),
              label: const Text('Details'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
            ),
          IconButton(
            icon: const Icon(LucideIcons.x),
            onPressed: () => setState(() => _selectedVehicleId = null),
            iconSize: 20,
          ),
        ],
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'Drowsy':
        return Colors.red;
      case 'Fatigued':
        return Colors.orange;
      default:
        return Colors.green;
    }
  }

  Widget _buildStatsBar() {
    return Container(
      padding: const EdgeInsets.all(16),
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildStatItem('Total', _stats!.totalReceived.toString(), Icons.inbox),
          _buildStatItem('Devices', _stats!.uniqueDevices.toString(), Icons.devices),
          _buildStatItem(
            'Sleeping',
            (_stats!.alertCounts['Sleeping/Drowsy'] ?? 0).toString(),
            Icons.bedtime,
            color: Colors.red,
          ),
          _buildStatItem(
            'Yawning',
            (_stats!.alertCounts['Yawning/Fatigued'] ?? 0).toString(),
            Icons.sentiment_dissatisfied,
            color: Colors.orange,
          ),
          _buildStatItem(
            'Overspeeding',
            (_stats!.alertCounts['Overspeeding'] ?? 0).toString(),
            Icons.speed,
            color: Colors.red,
          ),
          _buildStatItem(
            'Phone',
            (_stats!.alertCounts['Phone-Usage'] ?? 0).toString(),
            Icons.phone_android,
            color: Colors.orange,
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon, {Color? color}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color ?? Theme.of(context).colorScheme.primary),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.inbox_outlined,
            size: 80,
            color: Theme.of(context).colorScheme.outline,
          ),
          const SizedBox(height: 16),
          Text(
            'No data received yet',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: Theme.of(context).colorScheme.outline,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            'Send data to /api/live-data/receive or click Simulate',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.outline,
                ),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _simulateData,
            icon: const Icon(Icons.play_arrow),
            label: const Text('Simulate Data'),
          ),
        ],
      ),
    );
  }

  Widget _buildDataList() {
    return ListView.builder(
      itemCount: _dataEntries.length,
      itemBuilder: (context, index) {
        final entry = _dataEntries[index];
        return _buildDataCard(entry, index == 0);
      },
    );
  }

  Widget _buildDataCard(LiveDataEntry entry, bool isLatest) {
    final alerts = _getActiveAlerts(entry.driverStatus);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: isLatest
          ? Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.3)
          : null,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header row
            Row(
              children: [
                if (isLatest)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      color: Colors.green,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text(
                      'LATEST',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                Expanded(
                  child: Text(
                    entry.deviceId,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
                Text(
                  _formatTime(entry.receivedAt),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.outline,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Info grid
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                _buildInfoChip(Icons.directions_car, entry.vehicleNo.isNotEmpty ? entry.vehicleNo : 'N/A'),
                _buildInfoChip(Icons.person, 'Driver: ${entry.driverId}'),
                _buildInfoChip(Icons.speed, '${entry.speed} km/h'),
                _buildInfoChip(Icons.location_on, '${entry.lat}, ${entry.long}'),
                if (entry.alertId.isNotEmpty)
                  _buildInfoChip(Icons.warning, entry.alertId, color: Colors.orange),
                if (entry.hasImage)
                  _buildInfoChip(Icons.image, 'Has Image', color: Colors.blue),
              ],
            ),

            // Alerts
            if (alerts.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: alerts.map((alert) {
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _getAlertColor(alert).withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: _getAlertColor(alert)),
                    ),
                    child: Text(
                      alert,
                      style: TextStyle(
                        color: _getAlertColor(alert),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],

            // Raw JSON toggle
            const SizedBox(height: 8),
            ExpansionTile(
              title: const Text('View Raw JSON', style: TextStyle(fontSize: 12)),
              tilePadding: EdgeInsets.zero,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: SelectableText(
                    const JsonEncoder.withIndent('  ').convert(entry.toJson()),
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoChip(IconData icon, String text, {Color? color}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color ?? Theme.of(context).colorScheme.outline),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(
            fontSize: 12,
            color: color ?? Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ],
    );
  }

  List<String> _getActiveAlerts(DriverStatus status) {
    final alerts = <String>[];
    if (status.sleeping > 0) alerts.add('Sleeping/Drowsy');
    if (status.yawning > 0) alerts.add('Yawning/Fatigued');
    if (status.overspeeding > 0) alerts.add('Overspeeding');
    if (status.rashDriving > 0) alerts.add('Rash-driving');
    if (status.smoking > 0) alerts.add('Smoking');
    if (status.noSeatBelt > 0) alerts.add('No-SeatBelt');
    if (status.phoneUsage > 0) alerts.add('Phone-Usage');
    if (status.noFace > 0) alerts.add('No Face');
    return alerts;
  }

  Color _getAlertColor(String alert) {
    switch (alert) {
      case 'Sleeping/Drowsy':
        return Colors.red;
      case 'Overspeeding':
        return Colors.red;
      case 'Rash-driving':
        return Colors.red;
      case 'Yawning/Fatigued':
        return Colors.orange;
      case 'Smoking':
        return Colors.orange;
      case 'Phone-Usage':
        return Colors.orange;
      case 'No-SeatBelt':
        return Colors.amber;
      case 'No Face':
        return Colors.grey;
      default:
        return Colors.grey;
    }
  }

  String _formatTime(DateTime? time) {
    if (time == null) return '';
    final now = DateTime.now();
    final diff = now.difference(time);
    if (diff.inSeconds < 60) return '${diff.inSeconds}s ago';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    return '${diff.inHours}h ago';
  }
}

// Data models
class LiveDataEntry {
  final String deviceId;
  final String vehicleNo;
  final String lat;
  final String long;
  final String timestamp;
  final String speed;
  final String acceleration;
  final DriverStatus driverStatus;
  final String alertId;
  final String driverId;
  final bool hasImage;
  final DateTime? receivedAt;

  LiveDataEntry({
    required this.deviceId,
    required this.vehicleNo,
    required this.lat,
    required this.long,
    required this.timestamp,
    required this.speed,
    required this.acceleration,
    required this.driverStatus,
    required this.alertId,
    required this.driverId,
    this.hasImage = false,
    this.receivedAt,
  });

  factory LiveDataEntry.fromJson(Map<String, dynamic> json) {
    return LiveDataEntry(
      deviceId: json['device_id'] ?? '',
      vehicleNo: json['vehicle_no'] ?? '',
      lat: json['lat'] ?? '',
      long: json['long'] ?? '',
      timestamp: json['timestamp'] ?? '',
      speed: json['speed'] ?? '',
      acceleration: json['acceleration'] ?? '',
      driverStatus: DriverStatus.fromJson(json['driver_status'] ?? {}),
      alertId: json['alert_id'] ?? '',
      driverId: json['driver_id'] ?? '',
      hasImage: json['image'] == '[image_data]' || (json['image'] ?? '').toString().isNotEmpty,
      receivedAt: json['received_at'] != null ? DateTime.tryParse(json['received_at']) : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'device_id': deviceId,
        'vehicle_no': vehicleNo,
        'lat': lat,
        'long': long,
        'timestamp': timestamp,
        'speed': speed,
        'acceleration': acceleration,
        'driver_status': driverStatus.toJson(),
        'alert_id': alertId,
        'driver_id': driverId,
      };
}

class DriverStatus {
  final int sleeping;
  final int yawning;
  final int active;
  final int noFace;
  final int overspeeding;
  final int rashDriving;
  final int smoking;
  final int noSeatBelt;
  final int phoneUsage;

  DriverStatus({
    this.sleeping = 0,
    this.yawning = 0,
    this.active = 0,
    this.noFace = 0,
    this.overspeeding = 0,
    this.rashDriving = 0,
    this.smoking = 0,
    this.noSeatBelt = 0,
    this.phoneUsage = 0,
  });

  factory DriverStatus.fromJson(Map<String, dynamic> json) {
    return DriverStatus(
      sleeping: json['Sleeping/Drowsy'] ?? 0,
      yawning: json['Yawning/Fatigued'] ?? 0,
      active: json['Active'] ?? 0,
      noFace: json['No Face'] ?? 0,
      overspeeding: json['Overspeeding'] ?? 0,
      rashDriving: json['Rash-driving'] ?? 0,
      smoking: json['Smoking'] ?? 0,
      noSeatBelt: json['No-SeatBelt'] ?? 0,
      phoneUsage: json['Phone-Usage'] ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'Sleeping/Drowsy': sleeping,
        'Yawning/Fatigued': yawning,
        'Active': active,
        'No Face': noFace,
        'Overspeeding': overspeeding,
        'Rash-driving': rashDriving,
        'Smoking': smoking,
        'No-SeatBelt': noSeatBelt,
        'Phone-Usage': phoneUsage,
      };
}

class LiveDataStats {
  final int totalReceived;
  final int uniqueDevices;
  final Map<String, int> alertCounts;
  final DateTime? lastReceivedAt;

  LiveDataStats({
    required this.totalReceived,
    required this.uniqueDevices,
    required this.alertCounts,
    this.lastReceivedAt,
  });

  factory LiveDataStats.fromJson(Map<String, dynamic> json) {
    return LiveDataStats(
      totalReceived: json['total_received'] ?? 0,
      uniqueDevices: json['unique_devices'] ?? 0,
      alertCounts: Map<String, int>.from(json['alert_counts'] ?? {}),
      lastReceivedAt: json['last_received_at'] != null
          ? DateTime.tryParse(json['last_received_at'])
          : null,
    );
  }
}

// Vehicle data for map display
class VehicleMapData {
  final String deviceId;
  final String vehicleNo;
  final String driverId;
  final LatLng position;
  final LatLng? previousPosition;
  final double heading;
  final double speed;
  final String status;
  final bool hasAlert;
  final String? alertType;
  final DateTime timestamp;

  VehicleMapData({
    required this.deviceId,
    required this.vehicleNo,
    required this.driverId,
    required this.position,
    this.previousPosition,
    required this.heading,
    required this.speed,
    required this.status,
    required this.hasAlert,
    this.alertType,
    required this.timestamp,
  });
}

// Animated vehicle marker widget
class AnimatedVehicleMarkerWidget extends StatefulWidget {
  final VehicleMapData vehicle;
  final Color color;
  final bool isSelected;

  const AnimatedVehicleMarkerWidget({
    super.key,
    required this.vehicle,
    required this.color,
    this.isSelected = false,
  });

  @override
  State<AnimatedVehicleMarkerWidget> createState() => _AnimatedVehicleMarkerWidgetState();
}

class _AnimatedVehicleMarkerWidgetState extends State<AnimatedVehicleMarkerWidget>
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
    _currentRotation = widget.vehicle.heading;
    _rotationAnimation = Tween<double>(
      begin: _currentRotation,
      end: _currentRotation,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
  }

  @override
  void didUpdateWidget(AnimatedVehicleMarkerWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.vehicle.heading != widget.vehicle.heading) {
      _rotationAnimation = Tween<double>(
        begin: _currentRotation,
        end: widget.vehicle.heading,
      ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
      _controller.forward(from: 0).then((_) {
        _currentRotation = widget.vehicle.heading;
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
    return AnimatedBuilder(
      animation: _rotationAnimation,
      builder: (context, child) {
        return Transform.rotate(
          angle: _rotationAnimation.value * math.pi / 180,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Selection ring
              if (widget.isSelected)
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: widget.color, width: 3),
                  ),
                ),
              // Vehicle icon
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: widget.color,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: widget.color.withValues(alpha: 0.4),
                      blurRadius: 8,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: const Icon(
                  LucideIcons.navigation,
                  color: Colors.white,
                  size: 18,
                ),
              ),
              // Alert badge
              if (widget.vehicle.hasAlert)
                Positioned(
                  top: 0,
                  right: 0,
                  child: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
