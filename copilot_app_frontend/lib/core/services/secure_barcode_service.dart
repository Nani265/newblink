import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:encrypt/encrypt.dart' as encrypt;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../network/api_client.dart';

/// Secure Barcode Token Service
/// Uses AES-256-GCM encryption for secure, system-only readable barcodes
/// 
/// Token format: v1.<IV_BASE64>.<CIPHERTEXT_BASE64>
/// Payload: {"device_id", "issued_at", "exp", "jti", "type", "meta"}
/// 
/// IMPORTANT: For production, the encryption key should be provisioned from
/// the backend server during device enrollment, not generated locally.
class SecureBarcodeService {
  static const String _version = 'v1';
  static const String _keyStorageKey = 'secure_barcode_key';
  static const String _keyIdStorageKey = 'secure_barcode_key_id';
  static const int _keyLength = 32; // 256 bits
  static const int _ivLength = 12; // 96 bits for GCM
  static const int _defaultExpiryMinutes = 5;
  
  final Uuid _uuid;
  SharedPreferences? _prefs;
  
  // Cached key for performance
  Uint8List? _cachedKey;
  String? _cachedKeyId;
  bool _isInitialized = false;
  Future<void>? _initFuture; // Lock to prevent concurrent initialization
  
  SecureBarcodeService() : _uuid = const Uuid();

  /// Initialize service and load/generate encryption key
  /// Uses a lock to prevent multiple concurrent initializations
  Future<void> initialize() async {
    // Already initialized
    if (_isInitialized && _cachedKey != null) {
      return;
    }
    
    // If initialization is in progress, wait for it
    if (_initFuture != null) {
      await _initFuture;
      return;
    }
    
    // Start initialization with lock
    _initFuture = _doInitialize();
    await _initFuture;
  }
  
  Future<void> _doInitialize() async {
    if (_isInitialized && _cachedKey != null) {
      return;
    }
    
    _prefs = await SharedPreferences.getInstance();
    await _loadOrGenerateKey();
    _isInitialized = true;
    debugPrint('SecureBarcodeService: Initialization complete (key_id: $_cachedKeyId)');
  }

  /// Check if service is initialized with a valid key
  bool get isReady => _isInitialized && _cachedKey != null;

  /// Load existing key from local storage, or fetch from backend, or generate new one
  Future<void> _loadOrGenerateKey() async {
    try {
      // 1. Try to load from local storage first
      final storedKey = _prefs?.getString(_keyStorageKey);
      final storedKeyId = _prefs?.getString(_keyIdStorageKey);
      
      if (storedKey != null && storedKey.isNotEmpty && 
          storedKeyId != null && storedKeyId.isNotEmpty) {
        _cachedKey = base64Decode(storedKey);
        _cachedKeyId = storedKeyId;
        debugPrint('SecureBarcodeService: Loaded existing key from local storage (id: $_cachedKeyId)');
        return;
      }
      
      // 2. Try to fetch from backend API
      debugPrint('SecureBarcodeService: No local key, trying to fetch from backend...');
      final fetched = await _fetchKeyFromBackend();
      if (fetched) {
        debugPrint('SecureBarcodeService: Key loaded from backend (id: $_cachedKeyId)');
        return;
      }
      
      // 3. Fallback: generate new key locally
      debugPrint('SecureBarcodeService: No key from backend, generating new one locally');
      await _generateAndStoreKey();
    } catch (e) {
      debugPrint('SecureBarcodeService: Error loading key: $e');
      await _generateAndStoreKey();
    }
  }
  
  /// Fetch barcode master key from backend API
  Future<bool> _fetchKeyFromBackend() async {
    try {
      // Check if ApiClient is initialized before trying to use it
      if (!ApiClient.isInitialized) {
        debugPrint('SecureBarcodeService: ApiClient not initialized, skipping backend fetch');
        return false;
      }
      
      final response = await ApiClient.instance.get('/system/barcode-key');
      if (response['success'] == true && response['data'] != null) {
        final data = response['data'] as Map<String, dynamic>;
        final keyBase64 = data['key'] as String?;
        final keyId = data['key_id'] as String? ?? 'master';
        
        if (keyBase64 != null && keyBase64.isNotEmpty) {
          final keyBytes = base64Decode(keyBase64);
          if (keyBytes.length == _keyLength) {
            // Store locally for future use
            await _prefs?.setString(_keyStorageKey, keyBase64);
            await _prefs?.setString(_keyIdStorageKey, keyId);
            
            _cachedKey = Uint8List.fromList(keyBytes);
            _cachedKeyId = keyId;
            return true;
          }
        }
      }
    } catch (e) {
      debugPrint('SecureBarcodeService: Failed to fetch key from backend: $e');
    }
    return false;
  }
  
  /// Refresh key from backend (call this when key might have changed)
  Future<bool> refreshKeyFromBackend() async {
    final fetched = await _fetchKeyFromBackend();
    if (fetched) {
      debugPrint('SecureBarcodeService: Key refreshed from backend (id: $_cachedKeyId)');
    }
    return fetched;
  }

  /// Generate a new 256-bit key and store
  Future<void> _generateAndStoreKey() async {
    final random = Random.secure();
    final keyBytes = Uint8List.fromList(
      List<int>.generate(_keyLength, (_) => random.nextInt(256)),
    );
    final keyId = _uuid.v4().substring(0, 8); // Short key ID
    
    final keyB64 = base64Encode(keyBytes);
    await _prefs?.setString(_keyStorageKey, keyB64);
    await _prefs?.setString(_keyIdStorageKey, keyId);
    
    _cachedKey = keyBytes;
    _cachedKeyId = keyId;
    debugPrint('SecureBarcodeService: Generated new key (id: $keyId, len: ${keyBytes.length})');
    debugPrint('SecureBarcodeService: Key (for backend sync): $keyB64');
  }

  /// Set key from server provisioning (during device enrollment)
  Future<void> setKeyFromServer(String keyBase64, String keyId) async {
    final keyBytes = base64Decode(keyBase64);
    if (keyBytes.length != _keyLength) {
      throw ArgumentError('Key must be $_keyLength bytes (256 bits)');
    }
    
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs?.setString(_keyStorageKey, keyBase64);
    await _prefs?.setString(_keyIdStorageKey, keyId);
    
    _cachedKey = Uint8List.fromList(keyBytes);
    _cachedKeyId = keyId;
    _isInitialized = true;
    debugPrint('SecureBarcodeService: Key provisioned from server (id: $keyId)');
  }

  /// Get current key ID (for server to identify which key to use)
  String? get keyId => _cachedKeyId;

  /// Generate random 12-byte IV for AES-GCM
  Uint8List _generateIv() {
    final random = Random.secure();
    return Uint8List.fromList(
      List<int>.generate(_ivLength, (_) => random.nextInt(256)),
    );
  }

  /// Create encrypted barcode token
  /// 
  /// [type] - Token type (e.g., 'device', 'inventory', 'mfg', 'qc')
  /// [identifier] - Primary identifier (device_id, inventory_id, etc.)
  /// [meta] - Optional metadata map
  /// [expiryMinutes] - Token validity duration (default 5 minutes)
  /// 
  /// Returns encrypted token string: v1.<IV>.<CIPHERTEXT>
  String createToken({
    required String type,
    required String identifier,
    Map<String, dynamic>? meta,
    int expiryMinutes = _defaultExpiryMinutes,
  }) {
    if (_cachedKey == null) {
      throw StateError('SecureBarcodeService not initialized. Call initialize() first.');
    }

    final now = DateTime.now().toUtc();
    final payload = BarcodePayload(
      type: type,
      identifier: identifier,
      issuedAt: now.millisecondsSinceEpoch ~/ 1000,
      exp: now.add(Duration(minutes: expiryMinutes)).millisecondsSinceEpoch ~/ 1000,
      jti: _uuid.v4(), // Unique token ID for replay protection
      keyId: _cachedKeyId,
      meta: meta,
    );

    return _encryptPayload(payload);
  }

  /// Create device barcode token
  String createDeviceToken(String deviceId, {Map<String, dynamic>? meta}) {
    return createToken(type: 'device', identifier: deviceId, meta: meta);
  }

  /// Create inventory barcode token
  String createInventoryToken(String inventoryId, {Map<String, dynamic>? meta}) {
    return createToken(type: 'inventory', identifier: inventoryId, meta: meta);
  }

  /// Create manufacturing barcode token
  String createMfgToken(String mfgId, {Map<String, dynamic>? meta}) {
    return createToken(type: 'mfg', identifier: mfgId, meta: meta);
  }

  /// Encrypt payload using AES-256-GCM
  String _encryptPayload(BarcodePayload payload) {
    // 1. JSON encode payload
    final plaintext = utf8.encode(jsonEncode(payload.toJson()));
    
    // 2. Prepare key and IV
    final key = encrypt.Key(Uint8List.fromList(_cachedKey!));
    final ivBytes = _generateIv();
    final iv = encrypt.IV(ivBytes);
    
    // 3. Encrypt with AES-GCM
    final encrypter = encrypt.Encrypter(encrypt.AES(key, mode: encrypt.AESMode.gcm));
    final encrypted = encrypter.encryptBytes(plaintext, iv: iv);
    
    // 4. Build token: version.iv_b64.cipher_b64
    final ivB64 = base64UrlEncode(ivBytes);
    final ctB64 = base64UrlEncode(encrypted.bytes);
    
    return '$_version.$ivB64.$ctB64';
  }

  /// Decrypt token locally (for testing/debugging only)
  /// In production, decryption should happen on the server
  BarcodePayload? decryptToken(String token) {
    if (_cachedKey == null) {
      throw StateError('SecureBarcodeService not initialized');
    }

    try {
      final parts = token.split('.');
      if (parts.length != 3) {
        debugPrint('Invalid token format');
        return null;
      }

      final version = parts[0];
      if (version != _version) {
        debugPrint('Unsupported token version: $version');
        return null;
      }

      final ivBytes = base64Url.decode(parts[1]);
      final ctBytes = base64Url.decode(parts[2]);

      if (ivBytes.length != _ivLength) {
        debugPrint('Invalid IV length');
        return null;
      }

      // Decrypt
      final key = encrypt.Key(Uint8List.fromList(_cachedKey!));
      final iv = encrypt.IV(Uint8List.fromList(ivBytes));
      final encrypter = encrypt.Encrypter(encrypt.AES(key, mode: encrypt.AESMode.gcm));
      
      final decrypted = encrypter.decryptBytes(
        encrypt.Encrypted(Uint8List.fromList(ctBytes)),
        iv: iv,
      );

      // Parse JSON
      final json = jsonDecode(utf8.decode(decrypted)) as Map<String, dynamic>;
      final payload = BarcodePayload.fromJson(json);

      // Validate expiry
      final now = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
      if (payload.exp < now) {
        debugPrint('Token expired');
        return null;
      }

      return payload;
    } catch (e) {
      debugPrint('Token decryption failed: $e');
      return null;
    }
  }

  /// Validate token format (without decryption)
  bool isValidTokenFormat(String token) {
    final parts = token.split('.');
    if (parts.length != 3) return false;
    if (parts[0] != _version) return false;
    
    try {
      final ivBytes = base64Url.decode(parts[1]);
      if (ivBytes.length != _ivLength) return false;
      base64Url.decode(parts[2]); // Validate ciphertext is valid base64
      return true;
    } catch (e) {
      return false;
    }
  }

  /// Export key for server provisioning (admin only, use with caution)
  Future<String?> exportKeyBase64() async {
    if (_cachedKey == null) return null;
    return base64Encode(_cachedKey!);
  }

  /// Clear stored key (for logout/reset)
  Future<void> clearKey() async {
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs?.remove(_keyStorageKey);
    await _prefs?.remove(_keyIdStorageKey);
    _cachedKey = null;
    _cachedKeyId = null;
    _isInitialized = false;
  }
}

/// Barcode payload structure
class BarcodePayload {
  final String type;        // Token type: device, inventory, mfg, qc
  final String identifier;  // Primary identifier
  final int issuedAt;       // Unix timestamp (seconds)
  final int exp;            // Expiry timestamp (seconds)
  final String jti;         // Unique token ID (for replay protection)
  final String? keyId;      // Key ID used for encryption
  final Map<String, dynamic>? meta; // Optional metadata

  BarcodePayload({
    required this.type,
    required this.identifier,
    required this.issuedAt,
    required this.exp,
    required this.jti,
    this.keyId,
    this.meta,
  });

  Map<String, dynamic> toJson() => {
    't': type,           // Short keys to reduce QR size
    'id': identifier,
    'iat': issuedAt,
    'exp': exp,
    'jti': jti,
    if (keyId != null) 'kid': keyId,
    if (meta != null && meta!.isNotEmpty) 'm': meta,
  };

  factory BarcodePayload.fromJson(Map<String, dynamic> json) => BarcodePayload(
    type: json['t'] as String,
    identifier: json['id'] as String,
    issuedAt: json['iat'] as int,
    exp: json['exp'] as int,
    jti: json['jti'] as String,
    keyId: json['kid'] as String?,
    meta: json['m'] as Map<String, dynamic>?,
  );

  /// Check if token is expired
  bool get isExpired {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
    return exp < now;
  }

  /// Remaining validity in seconds
  int get remainingSeconds {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
    return exp - now;
  }

  @override
  String toString() => 'BarcodePayload(type: $type, id: $identifier, exp: $exp, jti: $jti)';
}

/// Singleton instance for easy access
class SecureBarcode {
  static final SecureBarcodeService _instance = SecureBarcodeService();
  
  static SecureBarcodeService get instance => _instance;
  
  static Future<void> initialize() => _instance.initialize();
  
  static String createToken({
    required String type,
    required String identifier,
    Map<String, dynamic>? meta,
    int expiryMinutes = 5,
  }) => _instance.createToken(
    type: type,
    identifier: identifier,
    meta: meta,
    expiryMinutes: expiryMinutes,
  );
  
  static String createDeviceToken(String deviceId, {Map<String, dynamic>? meta}) =>
      _instance.createDeviceToken(deviceId, meta: meta);
  
  static String createInventoryToken(String inventoryId, {Map<String, dynamic>? meta}) =>
      _instance.createInventoryToken(inventoryId, meta: meta);
  
  static String createMfgToken(String mfgId, {Map<String, dynamic>? meta}) =>
      _instance.createMfgToken(mfgId, meta: meta);
  
  static bool isValidFormat(String token) => _instance.isValidTokenFormat(token);
}
