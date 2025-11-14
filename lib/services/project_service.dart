// ============================================
// FILE: lib/services/project_service.dart
// Project data service with Riverpod
// ============================================
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import '../models/ar_project.dart';
import '../models/api_response.dart';
import 'api_client.dart';
import '../config/app_config.dart';

final projectServiceProvider = Provider((ref) => ProjectService());

class ProjectService {
  final _apiClient = ApiClient();
  final _cacheBox = Hive.box('ar_cache');

  // Get project by short code (from QR)
  Future<ARProject> getProjectByShortCode(String shortCode) async {
    if (AppConfig.useMockData) {
      return ARProject(
        id: 'mock-123',
        name: 'Test AR Project',
        description: 'This is a test',
        targetImage: TargetImage(
          url:
              'https://parentalcontrol.satelliteorbit.cloud/application/public/storage/captures/AP3A.2409050152_front_20251107212205.jpg',
          hash: 'mock',
          size: 1024,
        ),
        content: ARContent(
          url:
              'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
          type: 'video',
          size: 1024000,
        ),
        settings: ARSettings(
          trackingQuality: 'high',
          autoPlay: true,
          loopContent: true,
        ),
      );
    }
    // Check cache first
    final cachedProject = _getCachedProject(shortCode);
    if (cachedProject != null) {
      print('📦 Loading from cache: $shortCode');
      return cachedProject;
    }

    // Fetch from API
    print('🌐 Fetching project: $shortCode');
    final response = await _apiClient.get('/ar/short/$shortCode');

    final apiResponse = ApiResponse<Map<String, dynamic>>.fromJson(
      response.data,
      (json) => json as Map<String, dynamic>,
    );

    if (!apiResponse.success || apiResponse.data == null) {
      throw ApiException('Failed to load project');
    }

    final project = ARProject.fromJson(apiResponse.data!);

    // Cache project metadata
    _cacheProject(shortCode, project);

    return project;
  }

  // Download project files (target image + content)
  Future<void> downloadProjectFiles(
    ARProject project, {
    required Function(double) onProgress,
  }) async {
    final cacheDir = await _getCacheDir();
    final projectDir = Directory('${cacheDir.path}/${project.id}');

    // Create project directory
    if (!await projectDir.exists()) {
      await projectDir.create(recursive: true);
    }

    // Check if files already exist
    final targetPath = '${projectDir.path}/target.jpg';
    final contentPath =
        '${projectDir.path}/content.${_getExtension(project.content.url)}';

    if (await File(targetPath).exists() && await File(contentPath).exists()) {
      print('📦 Files already cached');
      onProgress(1.0);
      return;
    }

    // Download target image
    print('⬇️ Downloading target image...');
    await _downloadWithRetry(
      project.targetImage.url,
      targetPath,
      onProgress: (progress) => onProgress(progress * 0.3), // 0-30%
    );

    // Download content
    print('⬇️ Downloading content...');
    await _downloadWithRetry(
      project.content.url,
      contentPath,
      onProgress: (progress) => onProgress(0.3 + (progress * 0.7)), // 30-100%
    );

    // Save file paths to cache
    _cacheBox.put('${project.id}_target_path', targetPath);
    _cacheBox.put('${project.id}_content_path', contentPath);

    print('✅ Download complete');
  }

  // Download with retry logic
  Future<void> _downloadWithRetry(
    String url,
    String savePath, {
    required Function(double) onProgress,
    int retryCount = 0,
  }) async {
    try {
      await _apiClient.download(
        url,
        savePath,
        onReceiveProgress: (received, total) {
          if (total != -1) {
            onProgress(received / total);
          }
        },
      );
    } catch (e) {
      if (retryCount < AppConfig.maxRetries) {
        print(
          '⚠️ Download failed, retrying... (${retryCount + 1}/${AppConfig.maxRetries})',
        );
        await Future.delayed(
          Duration(seconds: AppConfig.retryDelaySeconds * (retryCount + 1)),
        );
        return _downloadWithRetry(
          url,
          savePath,
          onProgress: onProgress,
          retryCount: retryCount + 1,
        );
      } else {
        throw ApiException(
          'Download failed after ${AppConfig.maxRetries} attempts',
        );
      }
    }
  }

  // Get cached file paths
  Future<Map<String, String>> getCachedFilePaths(String projectId) async {
    final targetPath = _cacheBox.get('${projectId}_target_path') as String?;
    final contentPath = _cacheBox.get('${projectId}_content_path') as String?;

    if (targetPath == null || contentPath == null) {
      throw Exception('Project files not cached');
    }

    return {'target': targetPath, 'content': contentPath};
  }

  // Cache management
  ARProject? _getCachedProject(String shortCode) {
    final cached = _cacheBox.get('project_$shortCode');
    if (cached != null) {
      try {
        return ARProject.fromJson(Map<String, dynamic>.from(cached));
      } catch (e) {
        print('Error loading cached project: $e');
        return null;
      }
    }
    return null;
  }

  void _cacheProject(String shortCode, ARProject project) {
    _cacheBox.put('project_$shortCode', project.toJson());
  }

  Future<Directory> _getCacheDir() async {
    final appDir = await getApplicationDocumentsDirectory();
    return Directory('${appDir.path}/ar_cache');
  }

  String _getExtension(String url) {
    final uri = Uri.parse(url);
    final path = uri.path;
    final lastDot = path.lastIndexOf('.');
    if (lastDot != -1) {
      return path.substring(lastDot + 1);
    }
    return 'bin';
  }

  // Clear cache
  Future<void> clearCache() async {
    final cacheDir = await _getCacheDir();
    if (await cacheDir.exists()) {
      await cacheDir.delete(recursive: true);
    }
    await _cacheBox.clear();
    print('🗑️ Cache cleared');
  }

  // Get cache size
  Future<int> getCacheSize() async {
    final cacheDir = await _getCacheDir();
    if (!await cacheDir.exists()) return 0;

    int totalSize = 0;
    await for (var entity in cacheDir.list(recursive: true)) {
      if (entity is File) {
        totalSize += await entity.length();
      }
    }
    return totalSize;
  }
}
