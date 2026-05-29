// ignore_for_file: avoid_web_libraries_in_flutter

import 'dart:async';
import 'dart:html' as html;
import 'dart:js_util' as js_util;
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';

typedef ScanCallback = void Function(String code);
typedef ErrorCallback = void Function(String error);

// Store active scanners
final Map<String, dynamic> _scanners = {};
final Set<String> _registeredViews = {};
bool _isStarting = false;

/// Start the QR scanner
Future<void> startScanner(
  String elementId, {
  required ScanCallback onSuccess,
  required ErrorCallback onError,
}) async {
  // Prevent multiple simultaneous starts
  if (_isStarting) {
    return;
  }
  _isStarting = true;
  
  try {
    // Register view factory only once per elementId
    if (!_registeredViews.contains(elementId)) {
      ui_web.platformViewRegistry.registerViewFactory(
        elementId,
        (int viewId) {
          final container = html.DivElement()
            ..id = elementId
            ..style.width = '100%'
            ..style.height = '100%'
            ..style.backgroundColor = '#000';
          return container;
        },
      );
      _registeredViews.add(elementId);
    }

    // Wait for DOM to be ready - longer initial delay for first load
    await Future.delayed(const Duration(milliseconds: 800));
    
    // Verify element exists in DOM with retries
    var element = html.document.getElementById(elementId);
    int retries = 0;
    while (element == null && retries < 20) {
      await Future.delayed(const Duration(milliseconds: 150));
      element = html.document.getElementById(elementId);
      retries++;
    }
    
    if (element == null) {
      _isStarting = false;
      onError('Camera initialization failed. Please click "Try Again" to allow camera access.');
      return;
    }

    // Check if library is loaded
    final html5QrcodeClass = js_util.getProperty(html.window, 'Html5Qrcode');
    if (html5QrcodeClass == null) {
      _isStarting = false;
      onError('Scanner library not loaded. Please refresh the page.');
      return;
    }

    // Create scanner instance
    final scanner = js_util.callConstructor(html5QrcodeClass, [elementId]);
    _scanners[elementId] = scanner;

    // Config object - disable qrbox border since we have custom overlay
    final config = js_util.jsify({
      'fps': 10,
      'qrbox': {'width': 280, 'height': 280},
      'aspectRatio': 1.0,
      'disableFlip': false,
      'experimentalFeatures': {
        'useBarCodeDetectorIfSupported': true,
      },
    });
    
    // Hide the default qrbox border via CSS
    _injectScannerStyles(elementId);

    // Success callback
    successCallback(String decodedText, dynamic decodedResult) {
      onSuccess(decodedText);
    }

    // Error callback (called for each frame without QR - ignore most)
    errorCallback(String errorMessage, dynamic error) {
      // Only report critical permission errors
      if (errorMessage.contains('NotAllowedError') || 
          errorMessage.contains('NotFoundError') ||
          errorMessage.contains('NotReadableError')) {
        onError(_parseError(errorMessage));
      }
    }

    // Camera config - prefer back camera
    final cameraConfig = js_util.jsify({'facingMode': 'environment'});

    // Start scanning
    final startPromise = js_util.callMethod(
      scanner, 
      'start', 
      [
        cameraConfig,
        config,
        js_util.allowInterop(successCallback),
        js_util.allowInterop(errorCallback),
      ],
    );

    // Wait for start to complete
    try {
      await js_util.promiseToFuture(startPromise);
      _isStarting = false;
    } catch (e) {
      _isStarting = false;
      _scanners.remove(elementId);
      onError(_parseError(e.toString()));
    }
  } catch (e) {
    _isStarting = false;
    onError('Failed to start camera: ${e.toString().split('\n').first}');
  }
}

String _parseError(String error) {
  if (error.contains('NotAllowedError')) {
    return 'Camera permission denied. Please allow camera access in browser settings.';
  } else if (error.contains('NotFoundError')) {
    return 'No camera found on this device.';
  } else if (error.contains('NotReadableError')) {
    return 'Camera is in use by another application.';
  } else if (error.contains('OverconstrainedError')) {
    return 'Camera does not support required settings.';
  }
  return 'Camera error. Please try again.';
}

/// Inject CSS to hide the default Html5Qrcode qrbox border
void _injectScannerStyles(String elementId) {
  final styleId = 'scanner-styles-$elementId';
  
  // Check if styles already injected
  if (html.document.getElementById(styleId) != null) return;
  
  final style = html.StyleElement()
    ..id = styleId
    ..text = '''
      #$elementId video {
        object-fit: cover !important;
      }
      #$elementId #qr-shaded-region {
        border: none !important;
        box-shadow: none !important;
      }
      #$elementId [id*="qr-shaded-region"] {
        border: none !important;
        display: none !important;
      }
      #$elementId canvas {
        display: none !important;
      }
    ''';
  
  html.document.head?.append(style);
}

/// Stop the scanner
Future<void> stopScanner(String elementId) async {
  try {
    final scanner = _scanners[elementId];
    if (scanner != null) {
      try {
        final state = js_util.callMethod(scanner, 'getState', []);
        // State 2 = scanning
        if (state == 2) {
          final stopPromise = js_util.callMethod(scanner, 'stop', []);
          await js_util.promiseToFuture(stopPromise);
        }
      } catch (e) {
        // Ignore stop errors
      }
      _scanners.remove(elementId);
    }
  } catch (e) {
    // Ignore
  }
  _isStarting = false;
}

/// Build the scanner view widget
Widget buildScannerView(String elementId) {
  return HtmlElementView(viewType: elementId);
}
