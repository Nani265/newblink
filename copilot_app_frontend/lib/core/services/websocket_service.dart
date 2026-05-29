import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/api_constants.dart';

/// Represents a real-time vehicle update from WebSocket
class VehicleUpdate {
  final String type; // "location", "status", "alert", "image", "device_state", "installation_updated"
  final int vehicleId;
  final int ownerId; // Owner of the vehicle/device for filtering
  final String deviceId;
  final String? deviceState; // Device lifecycle state
  final String plateNumber;
  final String vehicleName;
  final double latitude;
  final double longitude;
  final double speed;
  final double acceleration;
  final String driverStatus;
  final String? driverId;
  final String? imageUrl;
  final String? thumbnailUrl;
  final bool isGIF;
  final int frameCount;
  final String? alertMessage;
  final bool dataVerified; // For installation_updated: whether data has been verified
  final String? event; // For installation_updated: "completed" | "verified"
  final DateTime timestamp;

  VehicleUpdate({
    required this.type,
    required this.vehicleId,
    required this.ownerId,
    required this.deviceId,
    this.deviceState,
    required this.plateNumber,
    required this.vehicleName,
    required this.latitude,
    required this.longitude,
    required this.speed,
    required this.acceleration,
    required this.driverStatus,
    this.driverId,
    this.imageUrl,
    this.thumbnailUrl,
    this.isGIF = false,
    this.frameCount = 0,
    this.alertMessage,
    this.dataVerified = false,
    this.event,
    required this.timestamp,
  });

  factory VehicleUpdate.fromJson(Map<String, dynamic> json) {
    return VehicleUpdate(
      type: json['type'] as String? ?? 'location',
      vehicleId: json['vehicle_id'] as int? ?? 0,
      ownerId: json['owner_id'] as int? ?? 0,
      deviceId: json['device_id'] as String? ?? '',
      deviceState: json['device_state'] as String?,
      plateNumber: json['plate_number'] as String? ?? '',
      vehicleName: json['vehicle_name'] as String? ?? '',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
      speed: (json['speed'] as num?)?.toDouble() ?? 0.0,
      acceleration: (json['acceleration'] as num?)?.toDouble() ?? 0.0,
      driverStatus: json['driver_status'] as String? ?? 'Active',
      driverId: json['driver_id'] as String?,
      imageUrl: json['image_url'] as String?,
      thumbnailUrl: json['thumbnail_url'] as String?,
      isGIF: json['is_gif'] as bool? ?? false,
      frameCount: json['frame_count'] as int? ?? 0,
      alertMessage: json['alert_message'] as String?,
      dataVerified: (json['data_verified'] ?? false) as bool,
      event: json['event'] as String?,
      timestamp: json['timestamp'] != null
          ? DateTime.parse(json['timestamp'] as String)
          : DateTime.now(),
    );
  }

  bool get isAlert => type == 'alert';
  bool get isLocation => type == 'location';
  bool get isImage => type == 'image';
  bool get isDeviceStateChange => type == 'device_state';
  bool get isInstallationUpdated => type == 'installation_updated';
}

/// WebSocket service for real-time vehicle updates
class WebSocketService {
  static const String _tokenKey = 'access_token';
  static const String _cachedUserKey = 'cached_user';

  WebSocketChannel? _channel;
  final SharedPreferences _prefs;

  final _updateController = StreamController<VehicleUpdate>.broadcast();
  final _alertController = StreamController<VehicleUpdate>.broadcast();
  final _connectionController = StreamController<bool>.broadcast();

  bool _isConnected = false;
  Timer? _reconnectTimer;
  int _reconnectAttempts = 0;
  static const int _maxReconnectAttempts = 5;

  int? _currentUserId;
  bool _isAdmin = false;
  String _role = '';

  WebSocketService(this._prefs);

  /// Stream of all vehicle updates
  Stream<VehicleUpdate> get updates => _updateController.stream;
  
  /// Stream of alert updates only
  Stream<VehicleUpdate> get alerts => _alertController.stream;
  
  /// Stream of connection status changes
  Stream<bool> get connectionStatus => _connectionController.stream;
  
  /// Whether currently connected
  bool get isConnected => _isConnected;

  /// Connect to WebSocket server
  Future<void> connect() async {
    if (_isConnected) return;

    final token = _prefs.getString(_tokenKey);
    if (token == null || token.isEmpty) {
      print('WebSocket: No auth token available');
      return;
    }

    _loadSessionIdentity();

    try {
      // Convert HTTP URL to WebSocket URL
      // baseUrl is like 'https://api.copilotai.click/api', we need 'wss://api.copilotai.click/api/ws'
      String baseUrl = ApiConstants.baseUrl;
      print('WebSocket: Base URL is: $baseUrl');
      
      // Ensure baseUrl ends with /api (not just /)
      if (!baseUrl.endsWith('/api')) {
        if (baseUrl.endsWith('/')) {
          baseUrl = '${baseUrl}api';
        } else {
          baseUrl = '$baseUrl/api';
        }
      }
      
      // Clean up any double slashes (except after protocol)
      String wsUrl = baseUrl
          .replaceFirst('http://', 'ws://')
          .replaceFirst('https://', 'wss://');
      
      // Remove trailing slash if present
      if (wsUrl.endsWith('/')) {
        wsUrl = wsUrl.substring(0, wsUrl.length - 1);
      }
      
      // Fix any double slashes in path (but not in protocol)
      final protocolEnd = wsUrl.indexOf('://') + 3;
      final protocol = wsUrl.substring(0, protocolEnd);
      final rest = wsUrl.substring(protocolEnd).replaceAll('//', '/');
      wsUrl = protocol + rest;
      
      final uri = Uri.parse('$wsUrl/ws?token=$token');
      print('WebSocket: Connecting to $uri');
      
      _channel = WebSocketChannel.connect(uri);
      
      _channel!.stream.listen(
        _onMessage,
        onError: _onError,
        onDone: _onDone,
      );

      _isConnected = true;
      _reconnectAttempts = 0;
      _connectionController.add(true);
      print('WebSocket: Connected');
    } catch (e) {
      print('WebSocket: Connection error: $e');
      _scheduleReconnect();
    }
  }

  /// Disconnect from WebSocket server
  void disconnect() {
    _reconnectTimer?.cancel();
    _channel?.sink.close();
    _channel = null;
    _isConnected = false;
    _connectionController.add(false);
    print('WebSocket: Disconnected');
  }

  /// Subscribe to updates for a specific vehicle
  void subscribeToVehicle(int vehicleId) {
    if (!_isConnected || _channel == null) return;
    
    _channel!.sink.add(jsonEncode({
      'action': 'subscribe',
      'vehicle_id': vehicleId,
    }));
  }

  /// Unsubscribe from specific vehicle updates
  void unsubscribeFromVehicle() {
    if (!_isConnected || _channel == null) return;
    
    _channel!.sink.add(jsonEncode({
      'action': 'unsubscribe',
    }));
  }

  /// Check if driver status indicates an alert-worthy event
  bool _isAlertStatus(String status) {
    return status == 'Sleeping' ||
        status == 'Yawning' ||
        status == 'OverSpeeding' ||
        status == 'ExtremeOverSpeeding' ||
        status == 'RashDriving';
  }

  void _loadSessionIdentity() {
    final raw = _prefs.getString(_cachedUserKey);
    if (raw == null || raw.isEmpty) {
      _currentUserId = null;
      _isAdmin = false;
      return;
    }
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final id = json['id'];
      _currentUserId = id is int ? id : (id is num ? id.toInt() : null);
      _role = (json['role'] as String?) ?? '';
      _isAdmin = _role == 'admin';
    } catch (_) {
      _currentUserId = null;
      _isAdmin = false;
      _role = '';
    }
  }

  /// Returns true if the logged-in user is authorized to receive [u].
  /// Fleet owners may only receive updates whose ownerId matches their user
  /// id. Admins are exempt. Unattributed updates (ownerId == 0) are dropped
  /// for non-admins.
  ///
  /// Note: this predicate intentionally does not model server-side
  /// vehicle-subscriptions. The server may admit a cross-owner update for a
  /// vehicle a client has explicitly subscribed to; this client-side guard
  /// will still drop it. That's conservative by design — a separate
  /// follow-up closes the "subscribe to any vehicle id" bypass on the server
  /// so both sides converge.
  bool _isAuthorizedForUpdate(VehicleUpdate u) {
    if (_isAdmin) return true;
    // Installation-team users don't own vehicles; the server already filters
    // their stream to installation_updated + device_state messages, so we
    // mirror that contract on the client. ownerId is irrelevant for these.
    if (_role == 'installation') {
      return u.type == 'installation_updated' || u.type == 'device_state';
    }
    if (_currentUserId == null || _currentUserId == 0) return false;
    if (u.ownerId == 0) return false;
    return u.ownerId == _currentUserId;
  }

  // --- Test seams (do not call from production code) ---------------------

  @visibleForTesting
  bool isAuthorizedForUpdate(VehicleUpdate u) => _isAuthorizedForUpdate(u);

  @visibleForTesting
  void loadSessionIdentityForTest() => _loadSessionIdentity();

  @visibleForTesting
  void handleMessageForTest(dynamic message) => _onMessage(message);

  void _onMessage(dynamic message) {
    try {
      // print('WebSocket: Received message: $message');
      
      // Handle multiple messages separated by newlines
      final messages = message.toString().split('\n');
      
      for (final msg in messages) {
        if (msg.trim().isEmpty) continue;

        final data = jsonDecode(msg) as Map<String, dynamic>;
        final update = VehicleUpdate.fromJson(data);

        if (!_isAuthorizedForUpdate(update)) {
          assert(() {
            // Debug-only: log dropped cross-owner frames so we can spot
            // persistent server-side leaks during development.
            // ignore: avoid_print
            print('WebSocket: dropped cross-owner update '
                'userId=$_currentUserId updateOwnerId=${update.ownerId} '
                'vehicleId=${update.vehicleId}');
            return true;
          }());
          continue;
        }

        _updateController.add(update);

        if (update.isAlert || _isAlertStatus(update.driverStatus)) {
          // ignore: avoid_print
          print('WebSocket: Emitting ALERT for status: ${update.driverStatus}');
          _alertController.add(update);
        }
      }
    } catch (e) {
      print('WebSocket: Error parsing message: $e');
    }
  }

  void _onError(dynamic error) {
    print('WebSocket: Error: $error');
    _isConnected = false;
    _connectionController.add(false);
    _scheduleReconnect();
  }

  void _onDone() {
    print('WebSocket: Connection closed');
    _isConnected = false;
    _connectionController.add(false);
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    if (_reconnectAttempts >= _maxReconnectAttempts) {
      print('WebSocket: Max reconnect attempts reached');
      return;
    }

    _reconnectTimer?.cancel();
    _reconnectAttempts++;
    
    final delay = Duration(seconds: _reconnectAttempts * 2);
    print('WebSocket: Reconnecting in ${delay.inSeconds}s (attempt $_reconnectAttempts)');
    
    _reconnectTimer = Timer(delay, connect);
  }

  /// Dispose resources
  void dispose() {
    disconnect();
    _updateController.close();
    _alertController.close();
    _connectionController.close();
  }
}
