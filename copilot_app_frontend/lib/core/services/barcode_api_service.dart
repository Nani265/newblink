import 'package:flutter/foundation.dart';

import '../network/api_client.dart';

/// Service for validating scanned barcodes with the backend API
class BarcodeApiService {
  /// Validate a scanned barcode token with the backend
  /// Returns the validation result with decoded payload
  Future<BarcodeValidationResult> validateToken(String token) async {
    try {
      final response = await ApiClient.instance.post(
        '/barcode/validate',
        data: {'token': token},
      );

      if (response['success'] == true && response['data'] != null) {
        return BarcodeValidationResult.fromJson(
          response['data'] as Map<String, dynamic>,
        );
      }
      return BarcodeValidationResult(
        valid: false,
        error: response['message'] as String? ?? 'Validation failed',
      );
    } catch (e) {
      debugPrint('Barcode validation error: $e');
      return BarcodeValidationResult(
        valid: false,
        error: 'Network error: ${e.toString()}',
      );
    }
  }

  /// Scan and process a barcode with context
  /// Returns detailed information based on barcode type
  Future<BarcodeScanResult> scanBarcode(
    String token, {
    String? scannerId,
    String? context,
  }) async {
    try {
      final response = await ApiClient.instance.post(
        '/barcode/scan',
        data: {
          'token': token,
          if (scannerId != null) 'scanner_id': scannerId,
          if (context != null) 'context': context,
        },
      );

      if (response['success'] == true && response['data'] != null) {
        return BarcodeScanResult.fromJson(
          response['data'] as Map<String, dynamic>,
        );
      }
      // Even if not success, try to parse the response
      if (response['data'] != null) {
        return BarcodeScanResult.fromJson(
          response['data'] as Map<String, dynamic>,
        );
      }
      return BarcodeScanResult(
        valid: false,
        error: response['message'] as String? ?? 'Scan failed',
      );
    } catch (e) {
      debugPrint('Barcode scan error: $e');
      return BarcodeScanResult(
        valid: false,
        error: 'Network error: ${e.toString()}',
      );
    }
  }

  /// Generate a new barcode token (requires authentication)
  Future<String?> generateToken({
    required String type,
    required String identifier,
    Map<String, dynamic>? meta,
    int expiryMinutes = 5,
  }) async {
    try {
      final response = await ApiClient.instance.post(
        '/barcode/generate',
        data: {
          'type': type,
          'identifier': identifier,
          if (meta != null) 'meta': meta,
          'expiry_minutes': expiryMinutes,
        },
      );

      if (response['success'] == true && response['data'] != null) {
        final data = response['data'] as Map<String, dynamic>;
        return data['token'] as String?;
      }
      return null;
    } catch (e) {
      debugPrint('Token generation error: $e');
      return null;
    }
  }
}

/// Result of barcode token validation
class BarcodeValidationResult {
  final bool valid;
  final String? type;
  final String? identifier;
  final Map<String, dynamic>? meta;
  final int? expiresIn;
  final String? error;

  BarcodeValidationResult({
    required this.valid,
    this.type,
    this.identifier,
    this.meta,
    this.expiresIn,
    this.error,
  });

  factory BarcodeValidationResult.fromJson(Map<String, dynamic> json) {
    return BarcodeValidationResult(
      valid: json['valid'] as bool? ?? false,
      type: json['type'] as String?,
      identifier: json['identifier'] as String?,
      meta: json['meta'] as Map<String, dynamic>?,
      expiresIn: json['expires_in'] as int?,
      error: json['error'] as String?,
    );
  }

  @override
  String toString() => 'BarcodeValidationResult(valid: $valid, type: $type, id: $identifier)';
}

/// Result of barcode scan with context
class BarcodeScanResult {
  final bool valid;
  final String? type;
  final String? identifier;
  final Map<String, dynamic>? meta;
  final String? action;
  final String? message;
  final dynamic data;
  final String? error;

  BarcodeScanResult({
    required this.valid,
    this.type,
    this.identifier,
    this.meta,
    this.action,
    this.message,
    this.data,
    this.error,
  });

  factory BarcodeScanResult.fromJson(Map<String, dynamic> json) {
    return BarcodeScanResult(
      valid: json['valid'] as bool? ?? false,
      type: json['type'] as String?,
      identifier: json['identifier'] as String?,
      meta: json['meta'] as Map<String, dynamic>?,
      action: json['action'] as String?,
      message: json['message'] as String?,
      data: json['data'],
      error: json['error'] as String?,
    );
  }

  /// Check if this is a device barcode
  bool get isDevice => type == 'device';

  /// Check if this is an inventory barcode
  bool get isInventory => type == 'inventory';

  /// Check if this is a manufacturing barcode
  bool get isMfg => type == 'mfg';

  @override
  String toString() => 'BarcodeScanResult(valid: $valid, type: $type, id: $identifier, action: $action)';
}

/// Singleton instance for easy access
class BarcodeApi {
  static final BarcodeApiService _instance = BarcodeApiService();

  static BarcodeApiService get instance => _instance;

  static Future<BarcodeValidationResult> validate(String token) =>
      _instance.validateToken(token);

  static Future<BarcodeScanResult> scan(
    String token, {
    String? scannerId,
    String? context,
  }) =>
      _instance.scanBarcode(token, scannerId: scannerId, context: context);

  static Future<String?> generate({
    required String type,
    required String identifier,
    Map<String, dynamic>? meta,
    int expiryMinutes = 5,
  }) =>
      _instance.generateToken(
        type: type,
        identifier: identifier,
        meta: meta,
        expiryMinutes: expiryMinutes,
      );
}
