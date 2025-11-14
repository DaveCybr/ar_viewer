// ============================================
// FILE: lib/services/analytics_service.dart
// Analytics tracking
// ============================================
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'dart:io';
import 'api_client.dart';
import '../config/app_config.dart';

final analyticsServiceProvider = Provider((ref) => AnalyticsService());

class AnalyticsService {
  final _apiClient = ApiClient();
  final _deviceInfo = DeviceInfoPlugin();
  String? _sessionId;
  String? _deviceId;
  String? _deviceModel;
  String? _osVersion;
  String? _appVersion;

  // Initialize session
  Future<void> initSession() async {
    _sessionId = DateTime.now().millisecondsSinceEpoch.toString();

    // Get device info
    if (Platform.isAndroid) {
      final androidInfo = await _deviceInfo.androidInfo;
      _deviceId = androidInfo.id;
      _deviceModel = '${androidInfo.manufacturer} ${androidInfo.model}';
      _osVersion = 'Android ${androidInfo.version.release}';
    } else if (Platform.isIOS) {
      final iosInfo = await _deviceInfo.iosInfo;
      _deviceId = iosInfo.identifierForVendor;
      _deviceModel = iosInfo.model;
      _osVersion = 'iOS ${iosInfo.systemVersion}';
    }

    // Get app version
    final packageInfo = await PackageInfo.fromPlatform();
    _appVersion = packageInfo.version;
  }

  // Track event
  Future<void> trackEvent({
    required String projectId,
    required String eventType,
    int? loadDuration,
    int? trackingDuration,
    double? trackingQuality,
  }) async {
    if (!AppConfig.analyticsEnabled) return;

    try {
      await _apiClient.post(
        '/ar/$projectId/track',
        data: {
          'sessionId': _sessionId,
          'deviceId': _deviceId,
          'eventType': eventType,
          'loadDuration': loadDuration,
          'trackingDuration': trackingDuration,
          'trackingQualityAvg': trackingQuality,
          'deviceModel': _deviceModel,
          'osType': Platform.isAndroid ? 'Android' : 'iOS',
          'osVersion': _osVersion,
          'appVersion': _appVersion,
        },
      );
      print('📊 Event tracked: $eventType');
    } catch (e) {
      print('⚠️ Analytics error: $e');
      // Don't throw - analytics shouldn't break app
    }
  }
}
