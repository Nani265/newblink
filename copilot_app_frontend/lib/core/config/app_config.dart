/// Application configuration for different environments
class AppConfig {
  static const String appName = 'Sapience Dashboard';
  static const String appVersion = '1.0.0';
  
  /// API Base URL - Configure via --dart-define=API_URL=your_url
  /// Default is local backend; production builds must pass API_URL explicitly.
  static const String apiBaseUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'http://localhost:8081/api',
  );
  
  /// Environment - Configure via --dart-define=ENV=production
  static const String environment = String.fromEnvironment(
    'ENV',
    defaultValue: 'production',
  );
  
  /// Check if running in production
  static bool get isProduction => environment == 'production';
  
  /// Check if running in development
  static bool get isDevelopment => environment == 'development';
  
  /// Enable debug logging
  static const bool enableLogging = bool.fromEnvironment(
    'ENABLE_LOGGING',
    defaultValue: false,
  );
}
