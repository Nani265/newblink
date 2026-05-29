import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';

/// Log levels for the application
enum LogLevel {
  debug,
  info,
  warning,
  error,
  fatal,
}

/// Logger service for structured logging
class LoggerService {
  static final LoggerService _instance = LoggerService._internal();
  factory LoggerService() => _instance;
  LoggerService._internal();

  LogLevel _minLevel = kDebugMode ? LogLevel.debug : LogLevel.info;
  final List<LogEntry> _logBuffer = [];
  static const int _maxBufferSize = 1000;

  /// Set minimum log level
  void setMinLevel(LogLevel level) {
    _minLevel = level;
  }

  /// Log a debug message
  void debug(String message, {String? tag, Map<String, dynamic>? metadata}) {
    _log(LogLevel.debug, message, tag: tag, metadata: metadata);
  }

  /// Log an info message
  void info(String message, {String? tag, Map<String, dynamic>? metadata}) {
    _log(LogLevel.info, message, tag: tag, metadata: metadata);
  }

  /// Log a warning message
  void warning(String message, {String? tag, Map<String, dynamic>? metadata}) {
    _log(LogLevel.warning, message, tag: tag, metadata: metadata);
  }

  /// Log an error message
  void error(String message, {String? tag, Object? error, StackTrace? stackTrace, Map<String, dynamic>? metadata}) {
    final meta = metadata ?? {};
    if (error != null) {
      meta['error'] = error.toString();
    }
    if (stackTrace != null) {
      meta['stackTrace'] = stackTrace.toString();
    }
    _log(LogLevel.error, message, tag: tag, metadata: meta);
  }

  /// Log a fatal message
  void fatal(String message, {String? tag, Object? error, StackTrace? stackTrace, Map<String, dynamic>? metadata}) {
    final meta = metadata ?? {};
    if (error != null) {
      meta['error'] = error.toString();
    }
    if (stackTrace != null) {
      meta['stackTrace'] = stackTrace.toString();
    }
    _log(LogLevel.fatal, message, tag: tag, metadata: meta);
  }

  void _log(LogLevel level, String message, {String? tag, Map<String, dynamic>? metadata}) {
    if (level.index < _minLevel.index) return;

    final entry = LogEntry(
      level: level,
      message: message,
      tag: tag ?? 'App',
      timestamp: DateTime.now(),
      metadata: metadata,
    );

    // Add to buffer
    _logBuffer.add(entry);
    if (_logBuffer.length > _maxBufferSize) {
      _logBuffer.removeAt(0);
    }

    // Output to console
    final logMessage = entry.toString();
    
    if (kDebugMode) {
      developer.log(
        logMessage,
        name: entry.tag,
        level: _levelToInt(level),
        error: metadata?['error'],
        stackTrace: metadata?['stackTrace'] != null 
            ? StackTrace.fromString(metadata!['stackTrace'] as String) 
            : null,
      );
    } else {
      // In release mode, use print for important logs
      if (level.index >= LogLevel.warning.index) {
        // ignore: avoid_print
        print(logMessage);
      }
    }
  }

  int _levelToInt(LogLevel level) {
    switch (level) {
      case LogLevel.debug:
        return 500;
      case LogLevel.info:
        return 800;
      case LogLevel.warning:
        return 900;
      case LogLevel.error:
        return 1000;
      case LogLevel.fatal:
        return 1200;
    }
  }

  /// Get recent logs
  List<LogEntry> getRecentLogs({int count = 100}) {
    final start = _logBuffer.length > count ? _logBuffer.length - count : 0;
    return _logBuffer.sublist(start);
  }

  /// Get logs by level
  List<LogEntry> getLogsByLevel(LogLevel level) {
    return _logBuffer.where((e) => e.level == level).toList();
  }

  /// Clear log buffer
  void clearLogs() {
    _logBuffer.clear();
  }

  /// Export logs as JSON
  List<Map<String, dynamic>> exportLogs() {
    return _logBuffer.map((e) => e.toJson()).toList();
  }
}

/// Log entry model
class LogEntry {
  final LogLevel level;
  final String message;
  final String tag;
  final DateTime timestamp;
  final Map<String, dynamic>? metadata;

  LogEntry({
    required this.level,
    required this.message,
    required this.tag,
    required this.timestamp,
    this.metadata,
  });

  @override
  String toString() {
    final buffer = StringBuffer();
    buffer.write('[${timestamp.toIso8601String()}] ');
    buffer.write('[${level.name.toUpperCase()}] ');
    buffer.write('[$tag] ');
    buffer.write(message);
    if (metadata != null && metadata!.isNotEmpty) {
      buffer.write(' | ${metadata.toString()}');
    }
    return buffer.toString();
  }

  Map<String, dynamic> toJson() {
    return {
      'level': level.name,
      'message': message,
      'tag': tag,
      'timestamp': timestamp.toIso8601String(),
      'metadata': metadata,
    };
  }
}

/// Global logger instance
final logger = LoggerService();
