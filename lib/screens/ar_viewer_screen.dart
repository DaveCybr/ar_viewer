// ============================================
// FILE: lib/screens/ar_viewer_screen.dart
// FINAL AR Viewer Implementation
// ============================================
import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:video_player/video_player.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/ar_project.dart';
import '../services/project_service.dart';
import '../services/analytics_service.dart';
import '../services/ar_detector.dart';
import '../utils/extensions.dart';

class ARViewerScreen extends ConsumerStatefulWidget {
  final ARProject project;

  const ARViewerScreen({super.key, required this.project});

  @override
  ConsumerState<ARViewerScreen> createState() => _ARViewerScreenState();
}

class _ARViewerScreenState extends ConsumerState<ARViewerScreen>
    with WidgetsBindingObserver {
  CameraController? _cameraController;
  VideoPlayerController? _videoController;
  ARDetector? _detector;

  bool _isInitialized = false;
  bool _isTracking = false;
  double _trackingConfidence = 0.0;
  int _stableFrames = 0;
  int _trackingStartTime = 0;

  // UI state
  Size? _contentSize;
  Offset? _contentPosition;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeAR();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) {
      return;
    }

    if (state == AppLifecycleState.inactive) {
      controller.dispose();
    } else if (state == AppLifecycleState.resumed) {
      _initializeCamera();
    }
  }

  Future<void> _initializeAR() async {
    await Future.wait([_initializeCamera(), _initializeDetector()]);

    // Track AR start
    final analyticsService = ref.read(analyticsServiceProvider);
    await analyticsService.trackEvent(
      projectId: widget.project.id,
      eventType: 'ar_start',
    );

    _trackingStartTime = DateTime.now().millisecondsSinceEpoch;
  }

  Future<void> _initializeCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw Exception('No cameras available');
      }

      final camera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      _cameraController = CameraController(
        camera,
        ResolutionPreset.medium, // Medium for better performance
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.yuv420,
      );

      await _cameraController!.initialize();

      if (!mounted) return;

      // Start image stream
      await _cameraController!.startImageStream(_processFrame);

      setState(() => _isInitialized = true);

      developer.log('✅ Camera initialized');
    } catch (e) {
      developer.log('❌ Camera error: $e');
      if (mounted) {
        context.showSnackBar('Camera initialization failed', isError: true);
      }
    }
  }

  Future<void> _initializeDetector() async {
    try {
      _detector = ARDetector();

      // Load target template
      final projectService = ref.read(projectServiceProvider);
      final filePaths = await projectService.getCachedFilePaths(
        widget.project.id,
      );
      final targetPath = filePaths['target']!;

      final bytes = await File(targetPath).readAsBytes();
      await _detector!.loadTemplate(bytes);

      developer.log('✅ Detector initialized');
    } catch (e) {
      developer.log('❌ Detector error: $e');
    }
  }

  void _processFrame(CameraImage image) async {
    if (_detector == null) return;
    int _frameCounter = 1;
    _frameCounter++;
    if (_frameCounter % 3 != 0) return;

    try {
      final result = await _detector!.detectMarker(image);

      // Debugging: log confidence setiap frame
      developer.log(
        'Frame: detected=${result.detected}, confidence=${result.confidence.toStringAsFixed(2)}, stableFrames=$_stableFrames',
      );

      if (result.detected) {
        _stableFrames++;
        if (_stableFrames >= 2 && !_isTracking) {
          _isTracking = true;
          _trackingConfidence = result.confidence;
          developer.log('🎯 Tracking established!');
          _onTrackingStarted();
        } else if (_isTracking) {
          _trackingConfidence = result.confidence;
        }
      } else {
        if (_stableFrames > 0) _stableFrames = (_stableFrames - 1).clamp(0, 10);

        if (_stableFrames == 0 && _isTracking) {
          _isTracking = false;
          _trackingConfidence = 0.0;
          developer.log('⚠️ Tracking lost!');
          _onTrackingLost();
        }
      }
    } catch (e, s) {
      developer.log('❌ Frame processing error: $e\n$s');
    }

    if (mounted) setState(() {});
  }

  Future<void> _onTrackingStarted() async {
    developer.log('🎯 Tracking started!');

    // Analytics
    final analyticsService = ref.read(analyticsServiceProvider);
    await analyticsService.trackEvent(
      projectId: widget.project.id,
      eventType: 'tracking_success',
      trackingQuality: _trackingConfidence,
    );

    // Calculate content position (center of screen)
    if (mounted) {
      final size = MediaQuery.of(context).size;
      setState(() {
        _contentPosition = Offset(size.width / 2, size.height / 2);

        // Content size based on screen size and scale
        final baseSize = size.width * 0.5;
        _contentSize = Size(
          baseSize * widget.project.settings.contentScale,
          baseSize * 0.75 * widget.project.settings.contentScale, // 4:3 ratio
        );
      });
    }

    // Initialize content
    if (widget.project.content.type == 'video') {
      await _initializeVideo();
    }
  }

  void _onTrackingLost() {
    developer.log('⚠️ Tracking lost');

    final analyticsService = ref.read(analyticsServiceProvider);
    analyticsService.trackEvent(
      projectId: widget.project.id,
      eventType: 'tracking_lost',
    );

    // Pause video
    if (_videoController != null && _videoController!.value.isPlaying) {
      _videoController!.pause();
    }
  }

  Future<void> _initializeVideo() async {
    try {
      final projectService = ref.read(projectServiceProvider);
      final filePaths = await projectService.getCachedFilePaths(
        widget.project.id,
      );
      final videoPath = filePaths['content']!;

      if (!File(videoPath).existsSync()) {
        developer.log('❌ Video file not found: $videoPath');
        return;
      }

      _videoController = VideoPlayerController.file(File(videoPath));
      await _videoController!.initialize();
      _videoController!.setLooping(widget.project.settings.loopContent);

      if (widget.project.settings.autoPlay) {
        _videoController!.play();
        developer.log('▶️ Video autoplay started');
      }

      if (mounted) setState(() {});
    } catch (e, s) {
      developer.log('❌ Video initialization failed: $e\n$s');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isInitialized || _cameraController == null) {
      return Scaffold(
        body: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                context.colors.primary.withOpacity(0.1),
                context.colors.secondary.withOpacity(0.1),
              ],
            ),
          ),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 60,
                  height: 60,
                  child: CircularProgressIndicator(
                    strokeWidth: 4,
                    color: context.colors.primary,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Initializing AR Camera...',
                  style: context.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Camera Preview
          Positioned.fill(child: CameraPreview(_cameraController!)),

          // AR Content Overlay
          if (_isTracking && _contentPosition != null && _contentSize != null)
            _buildARContent(),

          // UI Overlay
          _buildUIOverlay(),
        ],
      ),
    );
  }

  Widget _buildARContent() {
    if (widget.project.content.type == 'video') {
      return _buildVideoOverlay();
    } else if (widget.project.content.type == 'image') {
      return _buildImageOverlay();
    }
    return const SizedBox.shrink();
  }

  Widget _buildVideoOverlay() {
    if (_videoController == null || !_videoController!.value.isInitialized) {
      return const SizedBox.shrink();
    }

    return Positioned(
      left: _contentPosition!.dx - (_contentSize!.width / 2),
      top: _contentPosition!.dy - (_contentSize!.height / 2),
      width: _contentSize!.width,
      height: _contentSize!.height,
      child: GestureDetector(
        onTap: () {
          // Toggle play/pause
          if (_videoController!.value.isPlaying) {
            _videoController!.pause();
          } else {
            _videoController!.play();
          }
          setState(() {});
        },
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: context.colors.primary.withOpacity(0.5),
                blurRadius: 30,
                spreadRadius: 10,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(
              children: [
                VideoPlayer(_videoController!),

                // Play/Pause indicator
                if (!_videoController!.value.isPlaying)
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.6),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.play_arrow,
                        color: Colors.white,
                        size: 40,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildImageOverlay() {
    return Positioned(
      left: _contentPosition!.dx - (_contentSize!.width / 2),
      top: _contentPosition!.dy - (_contentSize!.height / 2),
      width: _contentSize!.width,
      height: _contentSize!.height,
      child: FutureBuilder<String>(
        future: ref
            .read(projectServiceProvider)
            .getCachedFilePaths(widget.project.id)
            .then((paths) => paths['content']!),
        builder: (context, snapshot) {
          if (snapshot.hasData) {
            return Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: context.colors.primary.withOpacity(0.5),
                    blurRadius: 30,
                    spreadRadius: 10,
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.file(File(snapshot.data!), fit: BoxFit.cover),
              ),
            );
          }
          return const SizedBox.shrink();
        },
      ),
    );
  }

  Widget _buildUIOverlay() {
    return SafeArea(
      child: Column(
        children: [
          // Top bar
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                _buildIconButton(
                  icon: Icons.close,
                  onPressed: () {
                    _trackAnalytics('ar_end');
                    Navigator.pop(context);
                  },
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.6),
                      borderRadius: BorderRadius.circular(25),
                    ),
                    child: Text(
                      widget.project.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                _buildIconButton(
                  icon: Icons.info_outline,
                  onPressed: _showInfo,
                ),
              ],
            ),
          ),

          const Spacer(),

          // Status indicator
          Padding(
            padding: const EdgeInsets.only(bottom: 40),
            child: _isTracking
                ? _buildTrackingIndicator()
                : _buildScanningIndicator(),
          ),
        ],
      ),
    );
  }

  Widget _buildIconButton({
    required IconData icon,
    required VoidCallback onPressed,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.5),
        shape: BoxShape.circle,
      ),
      child: IconButton(
        icon: Icon(icon, color: Colors.white),
        onPressed: onPressed,
        iconSize: 24,
      ),
    );
  }

  Widget _buildScanningIndicator() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.7),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withOpacity(0.3), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              valueColor: AlwaysStoppedAnimation<Color>(context.colors.primary),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            'Scanning for marker...',
            style: TextStyle(
              color: Colors.white.withOpacity(0.95),
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrackingIndicator() {
    final confidence = (_trackingConfidence * 100).toInt();
    final color = confidence > 70
        ? Colors.green
        : confidence > 40
        ? Colors.orange
        : Colors.red;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.7),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: color.withOpacity(0.5), width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: color.withOpacity(0.5),
                  blurRadius: 8,
                  spreadRadius: 2,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            'Tracking Active',
            style: TextStyle(
              color: Colors.white.withOpacity(0.95),
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  void _showInfo() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: context.colors.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.view_in_ar,
                    color: context.colors.primary,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    widget.project.name,
                    style: context.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            if (widget.project.description != null) ...[
              const SizedBox(height: 16),
              Text(
                widget.project.description!,
                style: TextStyle(color: Colors.grey[700], height: 1.5),
              ),
            ],
            const SizedBox(height: 24),
            const Divider(),
            const SizedBox(height: 16),
            Text(
              '💡 Tips for Best Experience',
              style: context.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            _buildTip('Keep phone steady'),
            _buildTip('Ensure good lighting'),
            _buildTip('Hold target image flat'),
            _buildTip('Distance: 20-50cm from camera'),
          ],
        ),
      ),
    );
  }

  Widget _buildTip(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(Icons.check_circle, size: 20, color: context.colors.primary),
          const SizedBox(width: 12),
          Text(text, style: TextStyle(color: Colors.grey[700])),
        ],
      ),
    );
  }

  void _trackAnalytics(String eventType) async {
    try {
      final analyticsService = ref.read(analyticsServiceProvider);
      final duration =
          DateTime.now().millisecondsSinceEpoch - _trackingStartTime;

      final event = {
        "projectId": widget.project.id,
        "eventType": eventType,
        "trackingDuration": duration ~/ 1000,
        "trackingQuality": _trackingConfidence,
      };

      developer.log('📊 Tracking event: $event');

      await analyticsService.trackEvent(
        projectId: widget.project.id,
        eventType: eventType,
        trackingDuration: duration ~/ 1000,
        trackingQuality: _trackingConfidence,
      );
    } catch (e, s) {
      developer.log('❌ Analytics tracking failed: $e\n$s');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cameraController?.stopImageStream();
    _cameraController?.dispose();
    _videoController?.dispose();
    super.dispose();
  }
}
