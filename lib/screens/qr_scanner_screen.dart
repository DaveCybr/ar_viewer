// ============================================
// FILE: lib/screens/qr_scanner_screen.dart
// QR code scanner with camera
// ============================================
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';
import 'loading_screen.dart';
import '../utils/extensions.dart';

class QRScannerScreen extends StatefulWidget {
  const QRScannerScreen({super.key});

  @override
  State<QRScannerScreen> createState() => _QRScannerScreenState();
}

class _QRScannerScreenState extends State<QRScannerScreen> {
  MobileScannerController? _controller;
  bool _isProcessing = false;
  bool _hasPermission = false;
  bool _flashOn = false;

  @override
  void initState() {
    super.initState();
    _checkPermission();
  }

  Future<void> _checkPermission() async {
    final status = await Permission.camera.status;

    if (status.isGranted) {
      setState(() => _hasPermission = true);
      _initializeController();
    } else if (status.isDenied) {
      final result = await Permission.camera.request();
      setState(() => _hasPermission = result.isGranted);
      if (result.isGranted) {
        _initializeController();
      }
    } else if (status.isPermanentlyDenied) {
      _showPermissionDialog();
    }
  }

  void _initializeController() {
    _controller = MobileScannerController(
      detectionSpeed: DetectionSpeed.normal,
      facing: CameraFacing.back,
    );
  }

  void _showPermissionDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Camera Permission Required'),
        content: const Text(
          'This app needs camera access to scan QR codes. '
          'Please enable camera permission in Settings.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              openAppSettings();
            },
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }

  void _onDetect(BarcodeCapture capture) {
    if (_isProcessing) return;

    final List<Barcode> barcodes = capture.barcodes;

    for (final barcode in barcodes) {
      final String? code = barcode.rawValue;

      if (code != null && code.isNotEmpty) {
        setState(() => _isProcessing = true);
        _processQRCode(code);
        break;
      }
    }
  }

  void _processQRCode(String code) {
    // Vibrate on success
    // HapticFeedback.mediumImpact();

    // Parse QR code
    final projectId = _parseQRCode(code);

    if (projectId != null) {
      // Navigate to loading screen
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => LoadingScreen(projectId: projectId)),
      );
    } else {
      // Invalid QR code
      setState(() => _isProcessing = false);
      context.showSnackBar('Invalid QR code', isError: true);
    }
  }

  String? _parseQRCode(String code) {
    // Expected formats:
    // 1. https://ar.yourdomain.com/a/Abc12Xyz (short code)
    // 2. https://ar.yourdomain.com/ar?id=550e8400-... (direct ID)
    // 3. Abc12Xyz (just short code)

    try {
      // Check if it's a URL
      if (code.startsWith('http')) {
        final uri = Uri.parse(code);

        // Extract from path: /a/Abc12Xyz
        if (uri.pathSegments.length >= 2 && uri.pathSegments[0] == 'a') {
          return uri.pathSegments[1]; // short code
        }

        // Extract from query: ?id=xxx
        final id = uri.queryParameters['id'];
        if (id != null && id.isNotEmpty) {
          return id;
        }
      } else {
        // Assume it's a short code (8 characters alphanumeric)
        if (code.length == 8 && RegExp(r'^[a-zA-Z0-9]+$').hasMatch(code)) {
          return code;
        }
      }
    } catch (e) {
      debugPrint('Error parsing QR code: $e');
    }

    return null;
  }

  void _toggleFlash() {
    setState(() => _flashOn = !_flashOn);
    _controller?.toggleTorch();
  }

  @override
  Widget build(BuildContext context) {
    if (!_hasPermission) {
      return Scaffold(
        appBar: AppBar(title: const Text('QR Scanner')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.camera_alt_outlined,
                size: 80,
                color: Colors.grey[400],
              ),
              const SizedBox(height: 24),
              Text(
                'Camera Permission Required',
                style: context.textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Text(
                'Please grant camera access\nto scan QR codes',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey[600]),
              ),
              const SizedBox(height: 32),
              ElevatedButton.icon(
                onPressed: _checkPermission,
                icon: const Icon(Icons.camera_alt),
                label: const Text('Grant Permission'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Camera view
          if (_controller != null)
            MobileScanner(controller: _controller, onDetect: _onDetect),

          // Overlay
          _buildOverlay(),

          // Top bar
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Back button
                  _buildIconButton(
                    icon: Icons.arrow_back,
                    onPressed: () => Navigator.pop(context),
                  ),

                  // Flash button
                  _buildIconButton(
                    icon: _flashOn ? Icons.flash_on : Icons.flash_off,
                    onPressed: _toggleFlash,
                  ),
                ],
              ),
            ),
          ),

          // Bottom instruction
          Positioned(
            left: 0,
            right: 0,
            bottom: 60,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 16,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.7),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.qr_code_scanner,
                      color: Colors.white.withOpacity(0.9),
                      size: 24,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Point camera at QR code',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.9),
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOverlay() {
    return Container(
      decoration: BoxDecoration(color: Colors.black.withOpacity(0.5)),
      child: Center(
        child: Container(
          width: 300,
          height: 300,
          decoration: BoxDecoration(
            border: Border.all(color: Colors.white, width: 3),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Stack(
            children: [
              // Corner decorations
              _buildCorner(Alignment.topLeft),
              _buildCorner(Alignment.topRight),
              _buildCorner(Alignment.bottomLeft),
              _buildCorner(Alignment.bottomRight),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCorner(Alignment alignment) {
    return Align(
      alignment: alignment,
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          border: Border(
            top: alignment.y < 0
                ? BorderSide(color: context.colors.primary, width: 4)
                : BorderSide.none,
            bottom: alignment.y > 0
                ? BorderSide(color: context.colors.primary, width: 4)
                : BorderSide.none,
            left: alignment.x < 0
                ? BorderSide(color: context.colors.primary, width: 4)
                : BorderSide.none,
            right: alignment.x > 0
                ? BorderSide(color: context.colors.primary, width: 4)
                : BorderSide.none,
          ),
        ),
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
      ),
    );
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }
}
