import 'dart:io';
import 'dart:typed_data';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:image/image.dart' as img;
import 'package:firebase_ml_model_downloader/firebase_ml_model_downloader.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:csv/csv.dart';

class MLService {
  static const String modelName = 'Food-Detection';
  static const int inputSize = 224;

  Interpreter? _interpreter;
  List<String>? _labels;
  String? _modelFilePath;
  int? _numClasses;
  bool _isInitialized = false;
  bool _isDownloading = false;
  double _downloadProgress = 0.0;

  bool get isInitialized => _isInitialized;
  bool get isDownloading => _isDownloading;
  double get downloadProgress => _downloadProgress;

  // Expose for isolate usage
  List<String>? get labels => _labels;
  String? get modelFilePath => _modelFilePath;
  int? get numClasses => _numClasses;

  // Initialize model from Firebase ML
  Future<bool> initializeFromFirebase() async {
    try {
      print('Starting Firebase ML model download...');
      _isDownloading = true;
      _downloadProgress = 0.0;

      final conditions = FirebaseModelDownloadConditions(
        iosAllowsCellularAccess: true,
        iosAllowsBackgroundDownloading: false,
        androidChargingRequired: false,
        androidWifiRequired: false,
        androidDeviceIdleRequired: false,
      );

      final model = await FirebaseModelDownloader.instance.getModel(
        modelName,
        FirebaseModelDownloadType.localModel,
        conditions,
      );

      print('Model downloaded to: ${model.file.path}');
      _modelFilePath = model.file.path;
      _isDownloading = false;

      // Load interpreter from downloaded model
      _interpreter = Interpreter.fromFile(model.file);
      print('Interpreter loaded successfully');

      // Print input/output tensor info for debugging
      _printTensorInfo();

      // Load labels
      await _loadLabels();

      _isInitialized = true;
      print('ML Service initialized successfully from Firebase');
      return true;
    } catch (e) {
      print('Error initializing from Firebase: $e');
      _isDownloading = false;
      // Fallback to local model
      return await initializeFromAssets();
    }
  }

  // Fallback: Initialize from local assets
  Future<bool> initializeFromAssets() async {
    try {
      print('Loading model from local assets...');

      // Load model from assets
      _interpreter = await Interpreter.fromAsset(
        'assets/models/food_model_dicoding.tflite',
      );

      // Note: When loading from assets, we can't get a file path for isolate
      _modelFilePath = null;

      print('Local model loaded successfully');

      // Print input/output tensor info for debugging
      _printTensorInfo();

      // Load labels
      await _loadLabels();

      _isInitialized = true;
      print('ML Service initialized successfully from assets');
      return true;
    } catch (e) {
      print('Error initializing from assets: $e');
      _isInitialized = false;
      return false;
    }
  }

  // Print tensor information for debugging
  void _printTensorInfo() {
    if (_interpreter == null) return;

    try {
      final inputTensors = _interpreter!.getInputTensors();
      final outputTensors = _interpreter!.getOutputTensors();

      print('=== Model Tensor Info ===');
      print('Input tensors:');
      for (var tensor in inputTensors) {
        print(
          '  Shape: ${tensor.shape}, Type: ${tensor.type}, Name: ${tensor.name}',
        );
      }
      print('Output tensors:');
      for (var tensor in outputTensors) {
        print(
          '  Shape: ${tensor.shape}, Type: ${tensor.type}, Name: ${tensor.name}',
        );
      }
      print('========================');

      // Store output size
      if (outputTensors.isNotEmpty) {
        _numClasses = outputTensors[0].shape[1];
        final outputType = outputTensors[0].type.toString();
        print('Stored numClasses: $_numClasses');
        print('Output type: $outputType');
      }
    } catch (e) {
      print('Could not print tensor info: $e');
    }
  }

  // Load labels from file
  Future<void> _loadLabels() async {
    try {
      final raw = await rootBundle.loadString(
        'assets/labels/aiy_food_V1_labelmap.csv',
      );
      final rows = const CsvToListConverter().convert(raw);

      // Skip header row (first row) if exists
      final dataRows = rows.length > 1 ? rows.skip(1).toList() : rows;
      _labels = dataRows.map((row) => row[1].toString()).toList();

      print('Labels loaded: ${_labels!.length} classes');
      print('First label: ${_labels!.isNotEmpty ? _labels![0] : "none"}');
      print(
        'Last label: ${_labels!.isNotEmpty ? _labels![_labels!.length - 1] : "none"}',
      );
    } catch (e) {
      print('Error loading labels from CSV: $e');
      _labels = [];
    }
  }

  // Preprocess image for model - UINT8 version (0-255)
  Uint8List _preprocessImageUint8(img.Image image) {
    final resized = img.copyResize(
      image,
      width: inputSize,
      height: inputSize,
      interpolation: img.Interpolation.linear,
    );

    final input = Uint8List(1 * inputSize * inputSize * 3);
    int pixelIndex = 0;

    for (int y = 0; y < inputSize; y++) {
      for (int x = 0; x < inputSize; x++) {
        final pixel = resized.getPixel(x, y);
        // Keep values as uint8 (0-255)
        input[pixelIndex++] = pixel.r.toInt();
        input[pixelIndex++] = pixel.g.toInt();
        input[pixelIndex++] = pixel.b.toInt();
      }
    }

    return input;
  }

  // Run inference on image (main thread)
  Future<Map<String, dynamic>> classifyImage(File imageFile) async {
    if (!_isInitialized || _interpreter == null) {
      throw Exception('Model not initialized');
    }

    try {
      final imageBytes = await imageFile.readAsBytes();
      img.Image? image = img.decodeImage(imageBytes);

      if (image == null) {
        throw Exception('Failed to decode image');
      }

      // Use uint8 preprocessing
      final input = _preprocessImageUint8(image);
      final inputTensor = input.reshape([1, inputSize, inputSize, 3]);

      // Use stored numClasses or get from model
      final numClasses =
          _numClasses ?? _interpreter!.getOutputTensors()[0].shape[1];

      print('Using num classes: $numClasses');
      print('Labels count: ${_labels?.length}');

      // Try to create uint8 output first, fallback to double if it fails
      dynamic output;
      bool isQuantized = false;

      try {
        // Try uint8 output (for quantized models)
        output = Uint8List(1 * numClasses).reshape([1, numClasses]);
        isQuantized = true;
      } catch (e) {
        // Fallback to float output
        output = List.filled(1 * numClasses, 0.0).reshape([1, numClasses]);
        isQuantized = false;
      }

      _interpreter!.run(inputTensor, output);

      // Convert to probabilities
      final rawOutput = output[0];
      final probabilities = <double>[];

      if (isQuantized) {
        // Quantized model output - normalize uint8 (0-255) to (0.0-1.0)
        for (var i = 0; i < rawOutput.length; i++) {
          probabilities.add(rawOutput[i].toDouble() / 255.0);
        }
      } else {
        // Float output - use as is
        for (var i = 0; i < rawOutput.length; i++) {
          probabilities.add((rawOutput[i] as num).toDouble());
        }
      }

      double maxProb = 0.0;
      int maxIndex = 0;
      for (int i = 0; i < probabilities.length; i++) {
        if (probabilities[i] > maxProb) {
          maxProb = probabilities[i];
          maxIndex = i;
        }
      }

      final List<MapEntry<String, double>> sortedPredictions = [];
      for (int i = 0; i < probabilities.length; i++) {
        if (_labels != null && i < _labels!.length) {
          sortedPredictions.add(MapEntry(_labels![i], probabilities[i]));
        } else {
          // If labels not enough, use index
          sortedPredictions.add(MapEntry('Class_$i', probabilities[i]));
        }
      }
      sortedPredictions.sort((a, b) => b.value.compareTo(a.value));

      return {
        'label': (_labels != null && maxIndex < _labels!.length)
            ? _labels![maxIndex]
            : 'Class_$maxIndex',
        'confidence': maxProb,
        'topPredictions': sortedPredictions
            .take(3)
            .map((e) => {'label': e.key, 'confidence': e.value})
            .toList(),
      };
    } catch (e) {
      print('Error during inference: $e');
      rethrow;
    }
  }

  // Static method for isolate inference
  static Future<Map<String, dynamic>> classifyImageInIsolate(
    Map<String, dynamic> params,
  ) async {
    final String imagePath = params['imagePath'];
    final String modelPath = params['modelPath'];
    final List<String> labels = List<String>.from(params['labels']);
    final int numClasses = params['numClasses'] as int;

    try {
      final options = InterpreterOptions()
        ..useNnApiForAndroid = true
        ..useMetalDelegateForIOS = true;

      final interpreter = Interpreter.fromFile(
        File(modelPath),
        options: options,
      );

      final imageFile = File(imagePath);
      final imageBytes = await imageFile.readAsBytes();
      img.Image? image = img.decodeImage(imageBytes);

      if (image == null) {
        throw Exception('Failed to decode image');
      }

      final resized = img.copyResize(
        image,
        width: inputSize,
        height: inputSize,
        interpolation: img.Interpolation.linear,
      );

      // Use UINT8 (0-255) instead of Float32 (0.0-1.0)
      final input = Uint8List(1 * inputSize * inputSize * 3);
      int pixelIndex = 0;

      for (int y = 0; y < inputSize; y++) {
        for (int x = 0; x < inputSize; x++) {
          final pixel = resized.getPixel(x, y);
          input[pixelIndex++] = pixel.r.toInt();
          input[pixelIndex++] = pixel.g.toInt();
          input[pixelIndex++] = pixel.b.toInt();
        }
      }

      final inputTensor = input.reshape([1, inputSize, inputSize, 3]);

      // Try to create uint8 output first, fallback to double if it fails
      dynamic output;
      bool isQuantized = false;

      try {
        // Try uint8 output (for quantized models)
        output = Uint8List(1 * numClasses).reshape([1, numClasses]);
        isQuantized = true;
      } catch (e) {
        // Fallback to float output
        output = List.filled(1 * numClasses, 0.0).reshape([1, numClasses]);
        isQuantized = false;
      }

      interpreter.run(inputTensor, output);

      // Convert to probabilities
      final rawOutput = output[0];
      final probabilities = <double>[];

      if (isQuantized) {
        // Quantized model output - normalize uint8 (0-255) to (0.0-1.0)
        for (var i = 0; i < rawOutput.length; i++) {
          probabilities.add(rawOutput[i].toDouble() / 255.0);
        }
      } else {
        // Float output - use as is
        for (var i = 0; i < rawOutput.length; i++) {
          probabilities.add((rawOutput[i] as num).toDouble());
        }
      }

      double maxProb = 0.0;
      int maxIndex = 0;
      for (int i = 0; i < probabilities.length; i++) {
        if (probabilities[i] > maxProb) {
          maxProb = probabilities[i];
          maxIndex = i;
        }
      }

      final List<MapEntry<String, double>> sortedPredictions = [];
      for (int i = 0; i < probabilities.length; i++) {
        if (i < labels.length) {
          sortedPredictions.add(MapEntry(labels[i], probabilities[i]));
        } else {
          sortedPredictions.add(MapEntry('Class_$i', probabilities[i]));
        }
      }
      sortedPredictions.sort((a, b) => b.value.compareTo(a.value));

      interpreter.close();

      return {
        'label': (maxIndex < labels.length)
            ? labels[maxIndex]
            : 'Class_$maxIndex',
        'confidence': maxProb,
        'topPredictions': sortedPredictions
            .take(3)
            .map((e) => {'label': e.key, 'confidence': e.value})
            .toList(),
      };
    } catch (e) {
      print('Error in isolate: $e');
      rethrow;
    }
  }

  void dispose() {
    _interpreter?.close();
    _isInitialized = false;
  }
}
