// ============================================
// FILE: lib/config/app_config.dart
// App configuration
// ============================================
class AppConfig {
  // API Configuration
  static const String apiBaseUrl =
      'http://172.23.144.1:3000/api/v1'; // Android emulator
  // static const String apiBaseUrl = 'http://localhost:3000/api/v1'; // iOS simulator
  // static const String apiBaseUrl = 'https://your-api.com/api/v1'; // Production

  static const String apiTimeout = '30';

  // App Info
  static const String appName = 'AR Viewer';
  static const String appVersion = '1.0.0';

  // Cache Settings
  static const int cacheMaxSizeMB = 500; // 500MB
  static const int cacheMaxAgeDays = 30; // 30 days

  // Download Settings
  static const int maxRetries = 3;
  static const int retryDelaySeconds = 2;

  // AR Settings
  static const double minTrackingConfidence = 0.75;
  static const int stableFramesRequired = 3;

  // Analytics
  static const bool analyticsEnabled = true;
  static const int analyticsBatchSize = 10;

  static const bool useMockData = true;
}
