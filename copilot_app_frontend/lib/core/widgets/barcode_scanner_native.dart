import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

typedef ScanCallback = void Function(String code);
typedef ErrorCallback = void Function(String error);

// Store controllers
final Map<String, MobileScannerController> _controllers = {};

/// Start the scanner (native implementation using mobile_scanner)
Future<void> startScanner(
  String elementId, {
  required ScanCallback onSuccess,
  required ErrorCallback onError,
}) async {
  try {
    final controller = MobileScannerController(
      detectionSpeed: DetectionSpeed.normal,
      facing: CameraFacing.back,
    );
    
    _controllers[elementId] = controller;

    // Listen for barcodes
    controller.barcodes.listen((capture) {
      final barcodes = capture.barcodes;
      if (barcodes.isNotEmpty) {
        final code = barcodes.first.rawValue;
        if (code != null && code.isNotEmpty) {
          onSuccess(code);
        }
      }
    });

    // Start the scanner
    await controller.start();
  } catch (e) {
    onError('Failed to start camera: $e');
  }
}

/// Stop the scanner
Future<void> stopScanner(String elementId) async {
  try {
    final controller = _controllers[elementId];
    if (controller != null) {
      await controller.stop();
      await controller.dispose();
      _controllers.remove(elementId);
    }
  } catch (e) {
    // Ignore
  }
}

/// Build the scanner view widget
Widget buildScannerView(String elementId) {
  final controller = _controllers[elementId];
  if (controller == null) {
    return const Center(
      child: Text('Scanner not initialized', style: TextStyle(color: Colors.white)),
    );
  }
  
  return MobileScanner(
    controller: controller,
    fit: BoxFit.cover,
  );
}
