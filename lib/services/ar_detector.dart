// ============================================
// FILE: lib/services/ar_detector.dart
// Image detection service
// ============================================
import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'package:image/image.dart' as img;
import 'dart:ui' as ui;

class ARDetector {
  img.Image? targetTemplate;
  int frameSkipCount = 0;
  static const int frameSkip = 2; // Process every 3rd frame

  // Detection settings
  static const double minConfidence = 0.6;
  static const int minContrastDiff = 30;

  // Load target image template
  Future<void> loadTemplate(Uint8List imageBytes) async {
    try {
      targetTemplate = img.decodeImage(imageBytes);

      if (targetTemplate != null) {
        // Resize template for faster processing (max 300px)
        if (targetTemplate!.width > 300) {
          targetTemplate = img.copyResize(targetTemplate!, width: 300);
        }

        // Convert to grayscale for better matching
        targetTemplate = img.grayscale(targetTemplate!);

        print(
          '✅ Template loaded: ${targetTemplate!.width}x${targetTemplate!.height}',
        );
      }
    } catch (e) {
      print('❌ Error loading template: $e');
    }
  }

  // Detect marker in camera frame
  Future<DetectionResult> detectMarker(CameraImage cameraImage) async {
    // Skip frames for performance
    frameSkipCount++;
    if (frameSkipCount % frameSkip != 0) {
      return DetectionResult(detected: false);
    }

    if (targetTemplate == null) {
      return DetectionResult(detected: false);
    }

    try {
      // Convert camera image to img.Image
      final processedImage = await _convertCameraImage(cameraImage);
      if (processedImage == null) {
        return DetectionResult(detected: false);
      }

      // Simple detection based on image statistics
      // In production, use proper feature matching or ML Kit
      final detected = _simpleDetection(processedImage);

      if (detected) {
        return DetectionResult(
          detected: true,
          confidence: 0.85,
          position: ui.Offset(
            processedImage.width / 2,
            processedImage.height / 2,
          ),
        );
      }

      return DetectionResult(detected: false);
    } catch (e) {
      print('Detection error: $e');
      return DetectionResult(detected: false);
    }
  }

  // Convert CameraImage to img.Image
  Future<img.Image?> _convertCameraImage(CameraImage cameraImage) async {
    try {
      // YUV to RGB conversion (simplified)
      if (cameraImage.format.group == ImageFormatGroup.yuv420) {
        return _convertYUV420(cameraImage);
      } else if (cameraImage.format.group == ImageFormatGroup.bgra8888) {
        return _convertBGRA8888(cameraImage);
      }

      return null;
    } catch (e) {
      print('Conversion error: $e');
      return null;
    }
  }

  img.Image? _convertYUV420(CameraImage image) {
    final width = image.width;
    final height = image.height;

    final img.Image rgbImage = img.Image(width: width, height: height);

    final int uvRowStride = image.planes[1].bytesPerRow;
    final int uvPixelStride = image.planes[1].bytesPerPixel ?? 1;

    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        final int uvIndex =
            uvPixelStride * (x / 2).floor() + uvRowStride * (y / 2).floor();
        final int index = y * width + x;

        final yp = image.planes[0].bytes[index];
        final up = image.planes[1].bytes[uvIndex];
        final vp = image.planes[2].bytes[uvIndex];

        // YUV to RGB conversion
        int r = (yp + vp * 1.4075 - 179.45).round().clamp(0, 255);
        int g = (yp - up * 0.3455 - vp * 0.7169 + 135.45).round().clamp(0, 255);
        int b = (yp + up * 1.7790 - 226.82).round().clamp(0, 255);

        rgbImage.setPixelRgba(x, y, r, g, b, 255);
      }
    }

    return rgbImage;
  }

  img.Image? _convertBGRA8888(CameraImage image) {
    return img.Image.fromBytes(
      width: image.width,
      height: image.height,
      bytes: image.planes[0].bytes.buffer,
      order: img.ChannelOrder.bgra,
    );
  }

  // Simplified detection algorithm
  bool _simpleDetection(img.Image frame) {
    // Resize frame to match template size for comparison
    final resizedFrame = img.copyResize(
      frame,
      width: targetTemplate!.width,
      height: targetTemplate!.height,
    );

    // Convert to grayscale
    final grayFrame = img.grayscale(resizedFrame);

    // Calculate correlation score
    double score = _calculateCorrelation(grayFrame, targetTemplate!);

    // Check if score exceeds threshold
    return score > minConfidence;
  }

  // Calculate correlation between two images
  double _calculateCorrelation(img.Image img1, img.Image img2) {
    if (img1.width != img2.width || img1.height != img2.height) {
      return 0.0;
    }

    int totalPixels = img1.width * img1.height;
    double sum = 0.0;

    for (int y = 0; y < img1.height; y++) {
      for (int x = 0; x < img1.width; x++) {
        final pixel1 = img1.getPixel(x, y);
        final pixel2 = img2.getPixel(x, y);

        // Get grayscale values (red channel for grayscale image)
        final val1 = pixel1.r.toInt();
        final val2 = pixel2.r.toInt();

        // Calculate absolute difference
        final diff = (val1 - val2).abs();

        // Normalize to 0-1 range (255 - diff) / 255
        sum += (255 - diff) / 255;
      }
    }

    return sum / totalPixels;
  }
}

class DetectionResult {
  final bool detected;
  final double confidence;
  final ui.Offset? position;

  DetectionResult({
    required this.detected,
    this.confidence = 0.0,
    this.position,
  });
}
