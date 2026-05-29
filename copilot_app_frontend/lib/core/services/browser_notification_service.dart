import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

import 'alert_service.dart';

/// Service to handle browser notifications with sound for critical alerts
class BrowserNotificationService {
  final AlertService _alertService;
  StreamSubscription<List<AlertItem>>? _alertSubscription;
  
  bool _permissionGranted = false;
  bool _soundEnabled = true;
  web.AudioContext? _audioContext;
  
  // Track notified alert IDs to avoid duplicates
  final Set<String> _notifiedAlertIds = {};

  BrowserNotificationService(this._alertService) {
    if (kIsWeb) {
      _initialize();
    }
  }

  Future<void> _initialize() async {
    // Request notification permission
    await _requestPermission();
    
    // Subscribe to alerts
    _alertSubscription = _alertService.alerts.listen(_onAlertsUpdated);
  }

  Future<void> _requestPermission() async {
    if (!kIsWeb) return;
    
    try {
      final permission = web.Notification.permission;
      if (permission == 'granted') {
        _permissionGranted = true;
      } else if (permission != 'denied') {
        final result = await web.Notification.requestPermission().toDart;
        _permissionGranted = result == 'granted';
      }
      debugPrint('BrowserNotificationService: Permission granted: $_permissionGranted');
    } catch (e) {
      debugPrint('BrowserNotificationService: Failed to request permission: $e');
    }
  }

  void _initializeAudioContext() {
    if (_audioContext != null) return;
    try {
      _audioContext = web.AudioContext();
      debugPrint('BrowserNotificationService: AudioContext initialized');
    } catch (e) {
      debugPrint('BrowserNotificationService: Failed to initialize AudioContext: $e');
    }
  }

  void _onAlertsUpdated(List<AlertItem> alerts) {
    if (alerts.isEmpty) return;
    
    // Get the most recent alert
    final latestAlert = alerts.first;
    
    // Check if we already notified for this alert
    if (_notifiedAlertIds.contains(latestAlert.id)) return;
    
    // Only notify for unread alerts
    if (latestAlert.isRead) return;
    
    // Mark as notified
    _notifiedAlertIds.add(latestAlert.id);
    
    // Keep the set from growing too large
    if (_notifiedAlertIds.length > 100) {
      final oldIds = _notifiedAlertIds.take(50).toList();
      for (final id in oldIds) {
        _notifiedAlertIds.remove(id);
      }
    }
    
    // Show notification
    _showNotification(latestAlert);
  }

  void _showNotification(AlertItem alert) {
    if (!kIsWeb) return;
    
    final isCritical = alert.type == AlertType.superCritical || 
                       alert.type == AlertType.critical;
    
    // Show browser notification if permission granted
    if (_permissionGranted) {
      _showBrowserNotification(alert, isCritical);
    }
    
    // Play sound for critical alerts
    if (_soundEnabled && isCritical) {
      _playAlertSound(alert.type == AlertType.superCritical);
    }
  }

  void _showBrowserNotification(AlertItem alert, bool isCritical) {
    try {
      final title = _getNotificationTitle(alert);
      final body = alert.message;
      final icon = isCritical 
          ? 'assets/images/alert-critical.png'
          : 'assets/images/alert.png';
      
      final options = web.NotificationOptions(
        body: body,
        icon: icon,
        tag: alert.id,
        requireInteraction: isCritical,
      );
      
      final notification = web.Notification(title, options);
      
      // Auto-close non-critical notifications after 5 seconds
      if (!isCritical) {
        Future.delayed(const Duration(seconds: 5), () {
          notification.close();
        });
      }
      
      debugPrint('BrowserNotificationService: Showed notification for ${alert.id}');
    } catch (e) {
      debugPrint('BrowserNotificationService: Failed to show notification: $e');
    }
  }

  String _getNotificationTitle(AlertItem alert) {
    switch (alert.type) {
      case AlertType.superCritical:
        return '🚨 CRITICAL ALERT';
      case AlertType.critical:
        return '⚠️ Alert';
      case AlertType.deviceInactive12h:
        return '⏰ Device Inactive (12h)';
      case AlertType.deviceInactive24h:
        return '📡 Device Inactive (24h)';
      case AlertType.deviceInactive48h:
        return '🚨 Device Inactive (48h)';
      case AlertType.generic:
        return 'Notification';
    }
  }

  void _playAlertSound(bool isSuperCritical) {
    if (!kIsWeb) return;
    
    try {
      _initializeAudioContext();
      final ctx = _audioContext;
      if (ctx == null) return;
      
      // Create oscillator for alert beep
      final oscillator = ctx.createOscillator();
      final gainNode = ctx.createGain();
      
      oscillator.connect(gainNode);
      gainNode.connect(ctx.destination);
      
      // Configure sound based on criticality
      if (isSuperCritical) {
        // Super critical: Higher pitch, longer duration, multiple beeps
        oscillator.frequency.value = 880.0; // A5 note
        gainNode.gain.value = 0.5;
        
        // Play 3 beeps
        final now = ctx.currentTime;
        oscillator.start(now);
        
        // Beep pattern: on-off-on-off-on
        gainNode.gain.setValueAtTime(0.5, now);
        gainNode.gain.setValueAtTime(0.0, now + 0.15);
        gainNode.gain.setValueAtTime(0.5, now + 0.25);
        gainNode.gain.setValueAtTime(0.0, now + 0.4);
        gainNode.gain.setValueAtTime(0.5, now + 0.5);
        gainNode.gain.setValueAtTime(0.0, now + 0.65);
        
        oscillator.stop(now + 0.7);
      } else {
        // Critical: Medium pitch, single beep
        oscillator.frequency.value = 660.0; // E5 note
        gainNode.gain.value = 0.3;
        
        final now = ctx.currentTime;
        oscillator.start(now);
        oscillator.stop(now + 0.3);
      }
      
      debugPrint('BrowserNotificationService: Playing ${isSuperCritical ? "critical" : "normal"} alert sound');
    } catch (e) {
      debugPrint('BrowserNotificationService: Failed to play sound: $e');
    }
  }

  /// Enable or disable sound notifications
  void setSoundEnabled(bool enabled) {
    _soundEnabled = enabled;
  }

  /// Check if sound is enabled
  bool get isSoundEnabled => _soundEnabled;

  /// Check if notifications are permitted
  bool get isPermissionGranted => _permissionGranted;

  /// Clear notified alert IDs (call on logout)
  void clearNotifiedAlerts() {
    _notifiedAlertIds.clear();
  }

  /// Request permission again (for settings page)
  Future<bool> requestPermission() async {
    await _requestPermission();
    return _permissionGranted;
  }

  void dispose() {
    _alertSubscription?.cancel();
  }
}
