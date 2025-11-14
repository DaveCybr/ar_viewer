// ============================================
// FILE: lib/screens/loading_screen.dart
// Loading screen while downloading project
// ============================================
import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/project_service.dart';
// import '../models/ar_project.dart';
import '../utils/extensions.dart';
import 'ar_viewer_screen.dart';
// import 'ar_viewer_screen.dart';

class LoadingScreen extends ConsumerStatefulWidget {
  final String projectId;

  const LoadingScreen({super.key, required this.projectId});

  @override
  ConsumerState<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends ConsumerState<LoadingScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  double _downloadProgress = 0.0;
  String _statusMessage = 'Loading project...';
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();

    _loadProject();
  }

  Future<void> _loadProject() async {
    try {
      setState(() {
        _statusMessage = 'Fetching project data...';
        _downloadProgress = 0.1;
      });

      // Get project data from API
      final projectService = ref.read(projectServiceProvider);
      final project = await projectService.getProjectByShortCode(
        widget.projectId,
      );

      setState(() {
        _statusMessage = 'Downloading AR content...';
        _downloadProgress = 0.3;
      });

      // Download files
      await projectService.downloadProjectFiles(
        project,
        onProgress: (progress) {
          setState(() {
            _downloadProgress = 0.3 + (progress * 0.6); // 30% to 90%
            _statusMessage = 'Downloading... ${(progress * 100).toInt()}%';
          });
        },
      );

      setState(() {
        _statusMessage = 'Preparing AR...';
        _downloadProgress = 0.95;
      });

      await Future.delayed(const Duration(milliseconds: 500));

      setState(() {
        _downloadProgress = 1.0;
        _statusMessage = 'Ready!';
      });

      // Navigate to AR viewer
      if (mounted) {
        developer.log('berhasil mengambil data project');
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => ARViewerScreen(project: project)),
        );
      }
    } catch (e) {
      setState(() {
        _hasError = true;
        _statusMessage = 'Failed to load project';
      });

      context.showSnackBar('Error: ${e.toString()}', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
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
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              children: [
                // Close button
                Align(
                  alignment: Alignment.topRight,
                  child: IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),

                Expanded(
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Animated icon
                        RotationTransition(
                          turns: _animationController,
                          child: Container(
                            width: 120,
                            height: 120,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: context.colors.primary.withOpacity(
                                    0.3,
                                  ),
                                  blurRadius: 20,
                                  spreadRadius: 5,
                                ),
                              ],
                            ),
                            child: Icon(
                              Icons.view_in_ar_rounded,
                              size: 60,
                              color: context.colors.primary,
                            ),
                          ),
                        ),

                        const SizedBox(height: 40),

                        // Progress bar
                        Container(
                          width: double.infinity,
                          height: 8,
                          decoration: BoxDecoration(
                            color: Colors.grey[200],
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: _downloadProgress,
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    context.colors.primary,
                                    context.colors.secondary,
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 16),

                        // Status message
                        Text(
                          _statusMessage,
                          style: context.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),

                        const SizedBox(height: 8),

                        Text(
                          '${(_downloadProgress * 100).toInt()}%',
                          style: context.textTheme.bodyLarge?.copyWith(
                            color: Colors.grey[600],
                          ),
                        ),

                        if (_hasError) ...[
                          const SizedBox(height: 32),
                          ElevatedButton.icon(
                            onPressed: () {
                              setState(() {
                                _hasError = false;
                                _downloadProgress = 0;
                              });
                              _loadProject();
                            },
                            icon: const Icon(Icons.refresh),
                            label: const Text('Retry'),
                          ),
                        ],
                      ],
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

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }
}
