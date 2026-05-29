import 'dart:developer' as developer;
import 'dart:ui';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/api_constants.dart';
import '../error/exceptions.dart';

class ApiClient {
  late final Dio _dio;
  final SharedPreferences _prefs;

  static const String _tokenKey = 'access_token';

  // In-memory session token (not persisted)
  String? _sessionToken;

  // Callback for when token expires (401)
  static VoidCallback? onTokenExpired;

  // Static instance for easy access
  static ApiClient? _instance;
  static ApiClient get instance => _instance!;
  static bool get isInitialized => _instance != null;
  static void setInstance(ApiClient client) => _instance = client;

  // Expose dio for direct access when needed
  Dio get dio => _dio;

  ApiClient(this._prefs) {
    _dio = Dio(
      BaseOptions(
        baseUrl: ApiConstants.baseUrl,
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          // Use session token if available, otherwise use persisted token
          final token = _sessionToken ?? _prefs.getString(_tokenKey);
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
        onError: (error, handler) {
          if (error.response?.statusCode == 401) {
            // Only trigger logout for protected endpoints, not public ones
            final path = error.requestOptions.path;
            final isPublicEndpoint = path.contains('/barcode/validate') ||
                path.contains('/barcode/scan') ||
                path.contains('/system/barcode-key') ||
                path.contains('/auth/login') ||
                path.contains('/auth/register') ||
                path.contains('/auth/logout');
            
            if (!isPublicEndpoint) {
              // Token expired on protected endpoint, clear it and notify
              developer.log('ApiClient: 401 on protected endpoint: $path, triggering logout');
              _prefs.remove(_tokenKey);
              onTokenExpired?.call();
            } else {
              developer.log('ApiClient: 401 on public endpoint: $path, ignoring');
            }
          }
          return handler.next(error);
        },
      ),
    );
  }

  // Save token
  Future<void> saveToken(String token) async {
    await _prefs.setString(_tokenKey, token);
  }

  // Set session token (in-memory only, not persisted)
  void setSessionToken(String token) {
    _sessionToken = token;
  }

  // Clear token
  Future<void> clearToken() async {
    _sessionToken = null;
    await _prefs.remove(_tokenKey);
  }

  // Check if logged in (persisted token only for auto-login)
  bool get isLoggedIn => _prefs.getString(_tokenKey)?.isNotEmpty ?? false;

  // GET request
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      final response = await _dio.get(path, queryParameters: queryParameters);
      return _handleResponse(response);
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // POST request
  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? data,
  }) async {
    try {
      developer.log('POST $path: $data', name: 'ApiClient');
      final response = await _dio.post(path, data: data);
      developer.log('Response: ${response.data}', name: 'ApiClient');
      return _handleResponse(response);
    } on DioException catch (e) {
      developer.log('Error: ${e.message} - ${e.response?.data}', name: 'ApiClient');
      throw _handleError(e);
    }
  }

  // PUT request
  Future<Map<String, dynamic>> put(
    String path, {
    Map<String, dynamic>? data,
  }) async {
    try {
      final response = await _dio.put(path, data: data);
      return _handleResponse(response);
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // DELETE request
  Future<Map<String, dynamic>> delete(String path) async {
    try {
      final response = await _dio.delete(path);
      return _handleResponse(response);
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // PATCH request
  Future<Map<String, dynamic>> patch(
    String path, {
    Map<String, dynamic>? data,
  }) async {
    try {
      final response = await _dio.patch(path, data: data);
      return _handleResponse(response);
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Map<String, dynamic> _handleResponse(Response response) {
    if (response.statusCode! >= 200 && response.statusCode! < 300) {
      return response.data as Map<String, dynamic>;
    }
    throw ServerException(
      message: response.data['message'] ?? 'Unknown error',
      statusCode: response.statusCode,
    );
  }

  Exception _handleError(DioException error) {
    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout) {
      return NetworkException(message: 'Connection timeout');
    }

    if (error.type == DioExceptionType.connectionError) {
      final base = ApiConstants.baseUrl;
      return NetworkException(
        message: 'Cannot connect to $base. '
            'Start the backend: open a terminal in the project folder and run .\\dev.ps1',
      );
    }

    if (error.response != null) {
      final data = error.response?.data;
      final message = data is Map ? data['message'] ?? 'Server error' : 'Server error';
      return ServerException(
        message: message,
        statusCode: error.response?.statusCode,
      );
    }

    return NetworkException(message: error.message ?? 'Unknown error');
  }
}
