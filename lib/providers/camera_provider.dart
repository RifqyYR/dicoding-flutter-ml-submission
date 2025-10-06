import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'dart:io';
import 'dart:isolate';
import '../services/ml_service.dart';

class CameraProvider extends ChangeNotifier {
  final List<CameraDescription> cameras;
  final MLService mlService;

  CameraController? _controller;
  File? _selectedImage;
  bool _isInitialized = false;
  bool _isDetecting = false;
  Map<String, dynamic>? _detectionResult;

  CameraProvider(this.cameras, this.mlService);

  CameraController? get controller => _controller;
  File? get selectedImage => _selectedImage;
  bool get isInitialized => _isInitialized;
  bool get isDetecting => _isDetecting;
  Map<String, dynamic>? get detectionResult => _detectionResult;

  Future<void> initializeCamera() async {
    if (cameras.isEmpty) {
      return;
    }

    _controller = CameraController(
      cameras[0],
      ResolutionPreset.high,
      enableAudio: false,
    );

    try {
      await _controller!.initialize();
      _isInitialized = true;
      notifyListeners();
    } catch (e) {
      print('Error initializing camera: $e');
    }
  }

  void setSelectedImage(File? image) {
    _selectedImage = image;
    _detectionResult = null;
    notifyListeners();
  }

  void setDetecting(bool value) {
    _isDetecting = value;
    notifyListeners();
  }

  // Classify image - use isolate only if we have the necessary data
  Future<void> classifyImage(File imageFile) async {
    if (!mlService.isInitialized) {
      throw Exception('ML Service not initialized');
    }

    _isDetecting = true;
    _detectionResult = null;
    notifyListeners();

    try {
      Map<String, dynamic> result;

      // Check if we can use isolate (need model file path, not asset)
      if (mlService.modelFilePath != null && mlService.labels != null) {
        // Run in isolate for better performance
        result = await _runInferenceInIsolate(imageFile);
      } else {
        // Run on main thread (fallback for asset-based model)
        result = await mlService.classifyImage(imageFile);
      }

      _detectionResult = result;
      _isDetecting = false;
      notifyListeners();
    } catch (e) {
      print('Error classifying image: $e');
      _isDetecting = false;
      notifyListeners();
      rethrow;
    }
  }

  // Run inference in background isolate
  Future<Map<String, dynamic>> _runInferenceInIsolate(File imageFile) async {
    final receivePort = ReceivePort();

    try {
      // Get numClasses from MLService
      final numClasses =
          mlService.numClasses ?? mlService.labels?.length ?? 2024;

      // Prepare data to send to isolate
      final params = {
        'imagePath': imageFile.path,
        'modelPath': mlService.modelFilePath!,
        'labels': mlService.labels!,
        'numClasses': numClasses,
        'sendPort': receivePort.sendPort,
      };

      print(
        'Sending to isolate - numClasses: $numClasses, labels: ${mlService.labels!.length}',
      );

      // Spawn isolate
      await Isolate.spawn(_isolateInference, params);

      // Wait for result
      final result = await receivePort.first;

      if (result is Map<String, dynamic>) {
        if (result.containsKey('error')) {
          throw Exception(result['error']);
        }
        return result;
      } else {
        throw Exception('Invalid result from isolate');
      }
    } catch (e) {
      print('Error in isolate: $e');
      // Fallback to main thread inference
      return await mlService.classifyImage(imageFile);
    } finally {
      receivePort.close();
    }
  }

  // Static method to run in isolate
  static void _isolateInference(Map<String, dynamic> params) async {
    final SendPort sendPort = params['sendPort'];

    try {
      final result = await MLService.classifyImageInIsolate(params);
      sendPort.send(result);
    } catch (e) {
      print('Error in isolate inference: $e');
      sendPort.send({'error': e.toString()});
    }
  }

  void clearDetection() {
    _detectionResult = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }
}
