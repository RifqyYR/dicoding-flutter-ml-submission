import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:provider/provider.dart';
import '../providers/camera_provider.dart';
import '../services/ml_service.dart';
import 'dart:async';
import 'dart:io';

class CameraStreamScreen extends StatefulWidget {
  const CameraStreamScreen({super.key});

  @override
  State<CameraStreamScreen> createState() => _CameraStreamScreenState();
}

class _CameraStreamScreenState extends State<CameraStreamScreen> {
  bool _isDetecting = false;
  Map<String, dynamic>? _currentDetection;
  Timer? _detectionTimer;
  bool _autoDetectEnabled = true;

  @override
  void initState() {
    super.initState();
    _initializeCamera();
    _startAutoDetection();
  }

  Future<void> _initializeCamera() async {
    final provider = Provider.of<CameraProvider>(context, listen: false);
    await provider.initializeCamera();
  }

  void _startAutoDetection() {
    _detectionTimer = Timer.periodic(const Duration(seconds: 3), (timer) {
      if (_autoDetectEnabled && !_isDetecting && mounted) {
        _performDetection();
      }
    });
  }

  Future<void> _performDetection() async {
    if (_isDetecting) return;

    final provider = Provider.of<CameraProvider>(context, listen: false);
    final mlService = Provider.of<MLService>(context, listen: false);

    if (!provider.isInitialized || !mlService.isInitialized) {
      return;
    }

    setState(() {
      _isDetecting = true;
      _currentDetection = null;
    });

    try {
      // Capture image dari camera
      final image = await provider.controller!.takePicture();

      // Classify image
      final result = await mlService.classifyImage(File(image.path));

      if (mounted) {
        setState(() {
          _currentDetection = result;
          _isDetecting = false;
        });
      }

      // Delete temporary image
      try {
        await File(image.path).delete();
      } catch (e) {
        print('Error deleting temp image: $e');
      }
    } catch (e) {
      print('Error during detection: $e');
      if (mounted) {
        setState(() {
          _isDetecting = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _detectionTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Camera Stream Detection',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.orange,
        foregroundColor: Colors.white,
      ),
      body: Consumer<CameraProvider>(
        builder: (context, provider, _) {
          if (!provider.isInitialized) {
            return const Center(child: CircularProgressIndicator());
          }

          return Stack(
            children: [
              // Camera Preview
              SizedBox.expand(child: CameraPreview(provider.controller!)),

              // Detection Overlay
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.7),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  padding: const EdgeInsets.all(20),
                  child: SafeArea(
                    child: Column(
                      children: [
                        // Auto-detect toggle
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.auto_awesome,
                              color: Colors.white,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              'Auto Detect',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Switch(
                              value: _autoDetectEnabled,
                              onChanged: (value) {
                                setState(() {
                                  _autoDetectEnabled = value;
                                  if (value) {
                                    _startAutoDetection();
                                  }
                                });
                              },
                              activeColor: Colors.orange,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Detection Status
                        if (_isDetecting)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.orange.withValues(alpha: 0.9),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      Colors.white,
                                    ),
                                  ),
                                ),
                                SizedBox(width: 12),
                                Text(
                                  'Mendeteksi...',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else if (_currentDetection != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.green.withValues(alpha: 0.9),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Column(
                              children: [
                                const Text(
                                  'Terdeteksi:',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                  ),
                                ),
                                Text(
                                  _currentDetection!['label'] ?? 'Unknown',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  '${(_currentDetection!['confidence'] * 100).toStringAsFixed(1)}%',
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),

              // Bottom Controls
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.7),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  padding: const EdgeInsets.all(20),
                  child: SafeArea(
                    child: Column(
                      children: [
                        // Manual Detection Button
                        if (!_autoDetectEnabled)
                          ElevatedButton.icon(
                            onPressed: _isDetecting ? null : _performDetection,
                            icon: const Icon(Icons.search),
                            label: const Text(
                              'Deteksi Manual',
                              style: TextStyle(fontSize: 16),
                            ),
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 32,
                                vertical: 16,
                              ),
                              backgroundColor: Colors.orange,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(30),
                              ),
                            ),
                          ),
                        const SizedBox(height: 12),

                        // Info Text
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.info_outline,
                                color: Colors.white.withValues(alpha: 0.8),
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _autoDetectEnabled
                                      ? 'Mode otomatis aktif. Deteksi setiap 3 detik.'
                                      : 'Tekan tombol untuk mendeteksi makanan.',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.9),
                                    fontSize: 13,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Detection Frame Overlay
              Center(
                child: Container(
                  width: 280,
                  height: 280,
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: _isDetecting
                          ? Colors.orange
                          : _currentDetection != null
                          ? Colors.green
                          : Colors.white,
                      width: 3,
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Stack(
                    children: [
                      // Corner indicators
                      Positioned(
                        top: 0,
                        left: 0,
                        child: _buildCornerIndicator(),
                      ),
                      Positioned(
                        top: 0,
                        right: 0,
                        child: Transform.rotate(
                          angle: 1.5708,
                          child: _buildCornerIndicator(),
                        ),
                      ),
                      Positioned(
                        bottom: 0,
                        left: 0,
                        child: Transform.rotate(
                          angle: -1.5708,
                          child: _buildCornerIndicator(),
                        ),
                      ),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: Transform.rotate(
                          angle: 3.14159,
                          child: _buildCornerIndicator(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCornerIndicator() {
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: _isDetecting
                ? Colors.orange
                : _currentDetection != null
                ? Colors.green
                : Colors.white,
            width: 4,
          ),
          left: BorderSide(
            color: _isDetecting
                ? Colors.orange
                : _currentDetection != null &&
                      _currentDetection != 'Tidak terdeteksi'
                ? Colors.green
                : Colors.white,
            width: 4,
          ),
        ),
      ),
    );
  }
}
