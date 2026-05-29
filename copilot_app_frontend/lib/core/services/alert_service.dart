import 'dart:async';

import '../constants/api_constants.dart';
import '../network/api_client.dart';
import 'websocket_service.dart';

/// Alert item model
class AlertItem {
  final String id;
  final AlertType type;
  final String message;
  final int? vehicleId;
  final String? vehicleName;
  final String? plateNumber;
  final String? driverStatus;
  final String? deviceId; // For device-level alerts
  final DateTime timestamp;
  bool isRead;
  int occurrenceCount; // Number of times this alert occurred (grouped)
  DateTime? lastOccurrence; // Last time this alert type occurred
  List<String> groupedIds; // IDs of all notifications in this group (for batch mark-as-read)

  AlertItem({
    required this.id,
    required this.type,
    required this.message,
    this.vehicleId,
    this.vehicleName,
    this.plateNumber,
    this.driverStatus,
    this.deviceId,
    required this.timestamp,
    this.isRead = false,
    this.occurrenceCount = 1,
    this.lastOccurrence,
    List<String>? groupedIds,
  }) : groupedIds = groupedIds ?? [];

  /// Check if this is a device-level alert (not vehicle-related)
  bool get isDeviceAlert => type == AlertType.deviceInactive12h || 
                            type == AlertType.deviceInactive24h || 
                            type == AlertType.deviceInactive48h;

  factory AlertItem.fromVehicleUpdate(VehicleUpdate update) {
    AlertType type;
    switch (update.driverStatus) {
      case 'Sleeping':
      case 'RashDriving':
      case 'ExtremeOverSpeeding':
        type = AlertType.superCritical;
        break;
      case 'Yawning':
      case 'OverSpeeding':
        type = AlertType.critical;
        break;
      default:
        type = AlertType.generic;
    }

    return AlertItem(
      id: '${update.vehicleId}_${update.driverStatus}_${update.timestamp.millisecondsSinceEpoch}',
      type: type,
      message: update.alertMessage ?? _getDefaultMessage(update.driverStatus, update.vehicleName, update.plateNumber),
      vehicleId: update.vehicleId,
      vehicleName: update.vehicleName,
      plateNumber: update.plateNumber,
      driverStatus: update.driverStatus,
      timestamp: update.timestamp,
    );
  }

  /// Key for grouping similar alerts (same vehicle + same status)
  String get groupKey => '${vehicleId}_$driverStatus';

  /// Key for grouping old alerts by type only (for notifications older than 1 hour)
  String get typeGroupKey => driverStatus ?? type.toString();

  static String _getDefaultMessage(String status, String vehicleName, String plateNumber) {
    final name = plateNumber.isNotEmpty ? plateNumber : (vehicleName.isNotEmpty ? vehicleName : 'Vehicle');
    switch (status) {
      case 'Sleeping':
        return '$name - Driver sleeping/distracted';
      case 'Yawning':
        return '$name - Driver fatigued';
      case 'OverSpeeding':
        return '$name - Over-speeding detected';
      case 'ExtremeOverSpeeding':
        return '$name - Extreme over-speeding (2x limit)';
      case 'RashDriving':
        return '$name - Rash driving detected';
      case 'NoFace':
        return '$name - Driver face not detected';
      default:
        return '$name - Alert detected';
    }
  }

  /// Create AlertItem from backend event JSON
  factory AlertItem.fromJson(Map<String, dynamic> json) {
    final driverStatus = json['driver_status'] as String? ?? '';
    AlertType type;
    switch (driverStatus) {
      case 'Sleeping':
      case 'RashDriving':
      case 'ExtremeOverSpeeding':
        type = AlertType.superCritical;
        break;
      case 'Yawning':
      case 'OverSpeeding':
        type = AlertType.critical;
        break;
      default:
        type = AlertType.generic;
    }

    final vehicle = json['vehicle'] as Map<String, dynamic>?;
    final vehicleName = vehicle?['vehicle_name'] as String? ?? '';
    final plateNumber = vehicle?['plate_number'] as String? ?? '';

    return AlertItem(
      id: json['id'].toString(),
      type: type,
      message: json['message'] as String? ?? '',
      vehicleId: json['vehicle_id'] as int?,
      vehicleName: vehicleName,
      plateNumber: plateNumber,
      timestamp: json['event_time'] != null
          ? DateTime.parse(json['event_time'] as String)
          : DateTime.now(),
      isRead: json['is_read'] as bool? ?? false,
    );
  }

  /// Create AlertItem from notification JSON
  factory AlertItem.fromNotification(Map<String, dynamic> json) {
    final notificationType = json['type'] as String? ?? '';
    AlertType type;
    switch (notificationType) {
      case 'Sleeping':
      case 'RashDriving':
      case 'ExtremeOverSpeeding':
        type = AlertType.superCritical;
        break;
      case 'Yawning':
      case 'OverSpeeding':
        type = AlertType.critical;
        break;
      case 'DeviceInactive12h':
        type = AlertType.deviceInactive12h;
        break;
      case 'DeviceInactive24h':
        type = AlertType.deviceInactive24h;
        break;
      case 'DeviceInactive48h':
        type = AlertType.deviceInactive48h;
        break;
      case 'DeviceInactive': // Legacy support
        type = AlertType.deviceInactive24h;
        break;
      default:
        type = AlertType.generic;
    }

    // Extract device ID for DeviceInactive alerts
    String? deviceId;
    final message = json['message'] as String? ?? '';
    if (notificationType == 'DeviceInactive') {
      // Device ID is stored in the title field
      deviceId = json['title'] as String?;
      // Fallback: try to extract from message for old notifications
      if (deviceId == null || deviceId.isEmpty || deviceId == 'Device Inactive') {
        final deviceMatch = RegExp(r'Device\s+(\S+)\s+').firstMatch(message);
        deviceId = deviceMatch?.group(1);
      }
    }

    // Don't use vehicleId if it's 0 (device-level alert)
    final vehicleId = json['vehicle_id'] as int?;
    final effectiveVehicleId = (vehicleId == null || vehicleId == 0) ? null : vehicleId;

    return AlertItem(
      id: json['id'].toString(),
      type: type,
      message: message,
      vehicleId: effectiveVehicleId,
      deviceId: deviceId,
      driverStatus: notificationType,
      timestamp: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
      isRead: json['is_read'] as bool? ?? false,
    );
  }
}

enum AlertType { superCritical, critical, generic, deviceInactive12h, deviceInactive24h, deviceInactive48h }

/// Service to manage alerts across the app
class AlertService {
  final WebSocketService _wsService;
  final ApiClient _apiClient;
  
  final List<AlertItem> _alerts = [];
  final _alertsController = StreamController<List<AlertItem>>.broadcast();
  final _unreadCountController = StreamController<int>.broadcast();
  
  // Track last alert time per vehicle+status for grouping
  final Map<String, DateTime> _lastAlertTime = {};
  static const Duration _groupingWindow = Duration(seconds: 10);
  static const Duration _oldAlertThreshold = Duration(hours: 1); // Combine alerts older than this
  
  // NoFace tracking - only show alert after 3 continuous seconds
  final Map<int, DateTime> _noFaceStartTime = {}; // vehicleId -> start time
  final Map<int, VehicleUpdate> _pendingNoFaceUpdate = {}; // vehicleId -> pending update
  final Map<int, Timer> _noFaceTimers = {}; // vehicleId -> timer
  static const Duration _noFaceDuration = Duration(seconds: 3);
  
  StreamSubscription<VehicleUpdate>? _wsSubscription;
  static const int _maxAlerts = 50;
  bool _isLoading = false;

  AlertService(this._wsService, this._apiClient) {
    _subscribeToAlerts();
    loadEventsFromBackend();
  }

  /// Stream of all alerts
  Stream<List<AlertItem>> get alerts => _alertsController.stream;
  
  /// Stream of unread count
  Stream<int> get unreadCount => _unreadCountController.stream;
  
  /// Current list of alerts
  List<AlertItem> get currentAlerts => List.unmodifiable(_alerts);
  
  /// Current unread count
  int get currentUnreadCount => _alerts.where((a) => !a.isRead).length;

  void _subscribeToAlerts() {
    _wsSubscription = _wsService.alerts.listen(_onAlert);
  }

  /// Load notifications from backend
  Future<void> loadEventsFromBackend() async {
    if (_isLoading) return;
    _isLoading = true;
    
    print('AlertService: Loading notifications from backend...');
    
    try {
      final response = await _apiClient.dio.get(
        ApiConstants.notifications,
        queryParameters: {
          'limit': _maxAlerts,
          'unread_only': 'true',
        },
      );
      
      print('AlertService: Response status: ${response.statusCode}');
      print('AlertService: Response data: ${response.data}');
      
      if (response.statusCode == 200) {
        final data = response.data['data'] as List<dynamic>?;
        if (data != null) {
          print('AlertService: Found ${data.length} notifications');
          _alerts.clear();
          _lastAlertTime.clear();
          
          final now = DateTime.now();
          final List<AlertItem> recentAlerts = [];
          final Map<String, AlertItem> oldAlertsByType = {};
          
          // Separate recent alerts from old alerts
          for (final item in data) {
            final alert = AlertItem.fromNotification(item as Map<String, dynamic>);
            final age = now.difference(alert.timestamp);
            
            if (age < _oldAlertThreshold) {
              // Recent alert - keep as individual
              recentAlerts.add(alert);
            } else {
              // Old alert - group by type
              final typeKey = alert.typeGroupKey;
              if (oldAlertsByType.containsKey(typeKey)) {
                final existing = oldAlertsByType[typeKey]!;
                existing.occurrenceCount++;
                existing.groupedIds.add(alert.id);
                // Keep the most recent timestamp for the group
                if (alert.timestamp.isAfter(existing.timestamp)) {
                  existing.lastOccurrence = alert.timestamp;
                }
              } else {
                // Create new group with this alert
                alert.groupedIds.add(alert.id);
                oldAlertsByType[typeKey] = alert;
              }
            }
          }
          
          // Group recent alerts by vehicle+status within time window
          final Map<String, AlertItem> groupedRecentAlerts = {};
          for (final alert in recentAlerts) {
            final groupKey = alert.groupKey;
            
            if (groupedRecentAlerts.containsKey(groupKey)) {
              final existing = groupedRecentAlerts[groupKey]!;
              final timeDiff = existing.timestamp.difference(alert.timestamp).abs();
              
              if (timeDiff < _groupingWindow) {
                // Group together - increment count and track ID
                existing.occurrenceCount++;
                existing.groupedIds.add(alert.id);
                if (alert.timestamp.isAfter(existing.timestamp)) {
                  existing.lastOccurrence = alert.timestamp;
                }
              } else {
                // Outside window - keep the more recent one
                if (alert.timestamp.isAfter(existing.timestamp)) {
                  alert.groupedIds.add(alert.id);
                  groupedRecentAlerts[groupKey] = alert;
                }
              }
            } else {
              alert.groupedIds.add(alert.id);
              groupedRecentAlerts[groupKey] = alert;
            }
          }
          
          // Combine recent and old alerts
          final allAlerts = <AlertItem>[
            ...groupedRecentAlerts.values,
            ...oldAlertsByType.values,
          ];
          
          // Sort by timestamp (newest first)
          allAlerts.sort((a, b) => b.timestamp.compareTo(a.timestamp));
          
          _alerts.addAll(allAlerts);
          _notifyListeners();
          print('AlertService: Processed ${_alerts.length} alerts (${groupedRecentAlerts.length} recent, ${oldAlertsByType.length} old grouped)');
        } else {
          print('AlertService: No data in response');
        }
      }
    } catch (e) {
      print('AlertService: Failed to load notifications: $e');
    } finally {
      _isLoading = false;
    }
  }

  void _onAlert(VehicleUpdate update) {
    // Special handling for NoFace: only show alert after 3 continuous seconds
    if (update.driverStatus == 'NoFace') {
      _handleNoFaceAlert(update);
      return;
    }

    // For non-NoFace status, reset the noface tracking for this vehicle
    _resetNoFaceTracking(update.vehicleId);

    // Process the alert immediately for other statuses
    _processAlert(update);
  }

  /// Handle NoFace alerts - only show after 3 continuous seconds
  void _handleNoFaceAlert(VehicleUpdate update) {
    final vehicleId = update.vehicleId;
    final now = DateTime.now();

    if (!_noFaceStartTime.containsKey(vehicleId)) {
      // First NoFace detection for this vehicle - start tracking
      _noFaceStartTime[vehicleId] = now;
      _pendingNoFaceUpdate[vehicleId] = update;
      
      // Start a timer to check after 3 seconds
      _noFaceTimers[vehicleId]?.cancel();
      _noFaceTimers[vehicleId] = Timer(_noFaceDuration, () {
        // Timer fired - check if we still have a pending noface update
        if (_pendingNoFaceUpdate.containsKey(vehicleId) && _noFaceStartTime.containsKey(vehicleId)) {
          // 3 seconds of continuous noface - show the alert
          _processAlert(_pendingNoFaceUpdate[vehicleId]!);
          _resetNoFaceTracking(vehicleId);
        }
      });
    } else {
      // Continuing NoFace detection - update the pending update with latest data
      _pendingNoFaceUpdate[vehicleId] = update;
      
      // Check if 3 seconds have passed since first detection
      final elapsed = now.difference(_noFaceStartTime[vehicleId]!);
      if (elapsed >= _noFaceDuration) {
        // 3 seconds reached - show the alert
        _noFaceTimers[vehicleId]?.cancel();
        _processAlert(update);
        _resetNoFaceTracking(vehicleId);
      }
    }
  }

  /// Reset NoFace tracking state for a specific vehicle
  void _resetNoFaceTracking(int vehicleId) {
    _noFaceTimers[vehicleId]?.cancel();
    _noFaceTimers.remove(vehicleId);
    _noFaceStartTime.remove(vehicleId);
    _pendingNoFaceUpdate.remove(vehicleId);
  }

  /// Process an alert (original _onAlert logic)
  void _processAlert(VehicleUpdate update) {
    final alert = AlertItem.fromVehicleUpdate(update);
    final groupKey = alert.groupKey;
    final now = DateTime.now();
    
    // Check if we have a recent alert of the same type for this vehicle
    final lastTime = _lastAlertTime[groupKey];
    if (lastTime != null && now.difference(lastTime) < _groupingWindow) {
      // Find existing alert and increment count
      final existingIndex = _alerts.indexWhere(
        (a) => a.groupKey == groupKey && !a.isRead,
      );
      
      if (existingIndex != -1) {
        // Update existing alert's occurrence count and last occurrence time
        _alerts[existingIndex].occurrenceCount++;
        _alerts[existingIndex].lastOccurrence = now;
        
        // Move to top of list
        final existingAlert = _alerts.removeAt(existingIndex);
        _alerts.insert(0, existingAlert);
        
        _lastAlertTime[groupKey] = now;
        _notifyListeners();
        return;
      }
    }
    
    // New alert or outside grouping window
    _lastAlertTime[groupKey] = now;
    
    // Check if alert already exists by ID (avoid exact duplicates)
    if (_alerts.any((a) => a.id == alert.id)) return;
    
    _alerts.insert(0, alert);
    
    // Keep only the most recent alerts
    if (_alerts.length > _maxAlerts) {
      _alerts.removeLast();
    }
    
    _notifyListeners();
  }

  /// Mark an alert as read (keeps it in the list)
  /// If the alert is a grouped notification, all notifications in the group will be marked as read
  Future<void> markAsRead(String id) async {
    final index = _alerts.indexWhere((a) => a.id == id);
    if (index != -1 && !_alerts[index].isRead) {
      final alert = _alerts[index];
      alert.isRead = true;
      _notifyListeners();
      
      // Get all IDs to mark as read (grouped or single)
      final idsToMarkAsRead = alert.groupedIds.isNotEmpty 
          ? alert.groupedIds 
          : [id];
      
      // Mark all grouped notifications as read in backend
      for (final notificationId in idsToMarkAsRead) {
        // Only call backend API for notifications with numeric IDs
        // WebSocket alerts have composite IDs like "123_Sleeping_1707849600000"
        final numericId = int.tryParse(notificationId);
        if (numericId != null) {
          try {
            await _apiClient.dio.put('${ApiConstants.notifications}/$notificationId/read');
          } catch (e) {
            print('AlertService: Failed to mark notification $notificationId as read: $e');
          }
        }
      }
    }
  }

  /// Dismiss an alert (marks as read and removes from list)
  /// If the alert is a grouped notification, all notifications in the group will be marked as read
  Future<void> dismissAlert(String id) async {
    print('AlertService.dismissAlert: Dismissing alert with id: $id');
    
    // Find the alert and get all grouped IDs
    final index = _alerts.indexWhere((a) => a.id == id);
    print('AlertService.dismissAlert: Found alert at index: $index');
    
    List<String> idsToMarkAsRead = [id];
    
    if (index != -1) {
      // Get all grouped IDs if this is a grouped notification
      final alert = _alerts[index];
      if (alert.groupedIds.isNotEmpty) {
        idsToMarkAsRead = List.from(alert.groupedIds);
        print('AlertService.dismissAlert: Found ${idsToMarkAsRead.length} grouped notifications');
      }
      
      alert.isRead = true;
      _alerts.removeAt(index);
      print('AlertService.dismissAlert: Removed alert, remaining alerts: ${_alerts.length}');
      _notifyListeners();
    }
    
    // Mark all grouped notifications as read in backend
    for (final notificationId in idsToMarkAsRead) {
      // Only call backend API for notifications with numeric IDs
      // WebSocket alerts have composite IDs like "123_Sleeping_1707849600000"
      final numericId = int.tryParse(notificationId);
      
      if (numericId != null) {
        try {
          print('AlertService.dismissAlert: Marking notification $notificationId as read');
          await _apiClient.dio.put('${ApiConstants.notifications}/$notificationId/read');
        } catch (e) {
          print('AlertService: Failed to mark notification $notificationId as read: $e');
        }
      }
    }
    print('AlertService.dismissAlert: Completed marking ${idsToMarkAsRead.length} notifications as read');
  }

  /// Mark all alerts as read
  void markAllAsRead() {
    for (final alert in _alerts) {
      alert.isRead = true;
    }
    _notifyListeners();
  }

  /// Clear all alerts
  void clearAll() {
    _alerts.clear();
    _notifyListeners();
  }

  void _notifyListeners() {
    _alertsController.add(List.unmodifiable(_alerts));
    _unreadCountController.add(currentUnreadCount);
  }

  void dispose() {
    _wsSubscription?.cancel();
    // Cancel all noface timers
    for (final timer in _noFaceTimers.values) {
      timer.cancel();
    }
    _noFaceTimers.clear();
    _alertsController.close();
    _unreadCountController.close();
  }
}
