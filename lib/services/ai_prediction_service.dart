import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

/// Parsed configuration from `assets/ml/model_metadata.json`.
class AiModelMetadata {
  final List<double> mean;
  final List<double> scale;
  final List<String> features;
  final List<String> labels;

  const AiModelMetadata({
    required this.mean,
    required this.scale,
    required this.features,
    required this.labels,
  });

  factory AiModelMetadata.fromJson(Map<String, dynamic> json) {
    final List<double> mean = _parseDoubleList(json['mean'], 'mean');
    final List<double> scale = _parseDoubleList(json['scale'], 'scale');
    final List<String> features = _parseStringList(json['features'], 'features');
    final List<String> labels = _parseStringList(json['labels'], 'labels');

    if (features.isEmpty) {
      throw const FormatException('Metadata "features" list must not be empty.');
    }
    if (mean.length != features.length) {
      throw FormatException(
        'Metadata "mean" length (${mean.length}) does not match '
        '"features" length (${features.length}).',
      );
    }
    if (scale.length != features.length) {
      throw FormatException(
        'Metadata "scale" length (${scale.length}) does not match '
        '"features" length (${features.length}).',
      );
    }
    for (int i = 0; i < scale.length; i++) {
      if (!scale[i].isFinite || scale[i] <= 0) {
        throw FormatException(
          'Metadata "scale[$i]" (${scale[i]}) must be finite and > 0.',
        );
      }
    }
    for (int i = 0; i < mean.length; i++) {
      if (!mean[i].isFinite) {
        throw FormatException('Metadata "mean[$i]" must be finite.');
      }
    }
    if (labels.isEmpty) {
      throw const FormatException('Metadata "labels" list must not be empty.');
    }

    return AiModelMetadata(
      mean: List<double>.unmodifiable(mean),
      scale: List<double>.unmodifiable(scale),
      features: List<String>.unmodifiable(features),
      labels: List<String>.unmodifiable(labels),
    );
  }

  static List<double> _parseDoubleList(dynamic raw, String fieldName) {
    if (raw is! List) {
      throw FormatException('Metadata "$fieldName" must be a JSON array.');
    }
    return raw.map<double>((dynamic item) {
      if (item is! num) {
        throw FormatException(
          'Metadata "$fieldName" contains non-numeric entry: $item',
        );
      }
      return item.toDouble();
    }).toList(growable: false);
  }

  static List<String> _parseStringList(dynamic raw, String fieldName) {
    if (raw is! List) {
      throw FormatException('Metadata "$fieldName" must be a JSON array.');
    }
    return raw.map<String>((dynamic item) {
      if (item is! String || item.trim().isEmpty) {
        throw FormatException(
          'Metadata "$fieldName" contains invalid string entry: $item',
        );
      }
      return item.trim();
    }).toList(growable: false);
  }
}

/// Output of a single TFLite neural network inference pass.
class AiPredictionResult {
  final List<String> labels;
  final Map<String, double> probabilities;
  final Map<String, double> percentages;
  final String predictedLabel;
  final double highestProbability;
  final DateTime timestamp;

  const AiPredictionResult({
    required this.labels,
    required this.probabilities,
    required this.percentages,
    required this.predictedLabel,
    required this.highestProbability,
    required this.timestamp,
  });

  String get predictedLabelUpper => predictedLabel.toUpperCase();

  double get highestPercentage => highestProbability * 100.0;

  double percentageFor(String label) {
    final double? direct = percentages[label];
    if (direct != null) return direct;
    final String lower = label.toLowerCase();
    for (final MapEntry<String, double> entry in percentages.entries) {
      if (entry.key.toLowerCase() == lower) {
        return entry.value;
      }
    }
    return 0.0;
  }
}

enum AiPredictionStatus {
  initializing,
  waitingForValidData,
  predicted,
  error,
}

/// UI-facing immutable state for AI predictions.
class AiPredictionState {
  final AiPredictionStatus status;
  final AiPredictionResult? result;
  final String? message;
  final List<String> invalidFields;

  const AiPredictionState._({
    required this.status,
    this.result,
    this.message,
    this.invalidFields = const <String>[],
  });

  const AiPredictionState.initializing()
      : this._(
          status: AiPredictionStatus.initializing,
          message: 'Loading AI safety model...',
        );

  const AiPredictionState.waiting({
    String message = 'Waiting for valid sensor readings...',
    List<String> invalidFields = const <String>[],
  }) : this._(
          status: AiPredictionStatus.waitingForValidData,
          message: message,
          invalidFields: invalidFields,
        );

  const AiPredictionState.predicted(AiPredictionResult result)
      : this._(
          status: AiPredictionStatus.predicted,
          result: result,
        );

  const AiPredictionState.error(String message)
      : this._(
          status: AiPredictionStatus.error,
          message: message,
        );
}

/// Thin abstraction over [Interpreter] so production uses `tflite_flutter`
/// while unit tests can inject a fake interpreter on hosts without native `.dll`.
abstract interface class AiInterpreter {
  List<int> getInputShape();
  List<int> getOutputShape();
  void run(Object input, Object output);
  void close();
}

class _TfliteFlutterInterpreter implements AiInterpreter {
  final Interpreter _interpreter;

  _TfliteFlutterInterpreter(this._interpreter);

  @override
  List<int> getInputShape() {
    final List<Tensor> inputs = _interpreter.getInputTensors();
    if (inputs.isEmpty) {
      throw StateError('TFLite model has no input tensors.');
    }
    return inputs.first.shape;
  }

  @override
  List<int> getOutputShape() {
    final List<Tensor> outputs = _interpreter.getOutputTensors();
    if (outputs.isEmpty) {
      throw StateError('TFLite model has no output tensors.');
    }
    return outputs.first.shape;
  }

  @override
  void run(Object input, Object output) {
    _interpreter.run(input, output);
  }

  @override
  void close() {
    _interpreter.close();
  }
}

/// Loads the trained TFLite model and StandardScaler metadata, validates and
/// normalizes ESP32 sensor readings, and produces 3-class safety probabilities.
class AiPredictionService {
  static const String defaultModelAssetPath = 'assets/ml/model.tflite';
  static const String defaultMetadataAssetPath = 'assets/ml/model_metadata.json';

  final String modelAssetPath;
  final String metadataAssetPath;
  final AssetBundle _bundle;
  final Future<AiInterpreter> Function(Uint8List modelBytes) _interpreterBuilder;

  AiModelMetadata? _metadata;
  AiInterpreter? _interpreter;
  Future<void>? _initializingFuture;
  String? _initializationError;
  bool _isDisposed = false;
  bool _isPredicting = false;

  List<double>? _lastPredictedFeatures;
  AiPredictionResult? _lastResult;

  AiPredictionService({
    this.modelAssetPath = defaultModelAssetPath,
    this.metadataAssetPath = defaultMetadataAssetPath,
    AssetBundle? bundle,
    Future<AiInterpreter> Function(Uint8List modelBytes)? interpreterBuilder,
  })  : _bundle = bundle ?? rootBundle,
        _interpreterBuilder = interpreterBuilder ?? _defaultInterpreterBuilder;

  static Future<AiInterpreter> _defaultInterpreterBuilder(
    Uint8List modelBytes,
  ) async {
    final Interpreter interpreter = Interpreter.fromBuffer(modelBytes);
    return _TfliteFlutterInterpreter(interpreter);
  }

  bool get isInitialized => _interpreter != null && _metadata != null;
  bool get isPredicting => _isPredicting;
  AiModelMetadata? get metadata => _metadata;
  String? get initializationError => _initializationError;

  /// Loads metadata and initializes the TFLite interpreter once.
  Future<void> initialize() {
    if (_isDisposed) {
      throw StateError('AiPredictionService has been disposed.');
    }
    if (isInitialized) {
      return Future<void>.value();
    }
    if (_initializingFuture != null) {
      return _initializingFuture!;
    }

    final Future<void> future = _initializeInternal();
    _initializingFuture = future;
    return future.whenComplete(() {
      if (identical(_initializingFuture, future)) {
        _initializingFuture = null;
      }
    });
  }

  Future<void> _initializeInternal() async {
    try {
      final String metadataJson = await _bundle.loadString(metadataAssetPath);
      final dynamic decoded = jsonDecode(metadataJson);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Model metadata JSON root must be an object.');
      }
      final AiModelMetadata parsedMetadata = AiModelMetadata.fromJson(decoded);

      final ByteData modelData = await _bundle.load(modelAssetPath);
      final Uint8List modelBytes = modelData.buffer.asUint8List(
        modelData.offsetInBytes,
        modelData.lengthInBytes,
      );

      final AiInterpreter interpreter = await _interpreterBuilder(modelBytes);
      if (_isDisposed) {
        interpreter.close();
        return;
      }

      final List<int> inputShape = interpreter.getInputShape();
      final List<int> outputShape = interpreter.getOutputShape();
      final int expectedFeatures = parsedMetadata.features.length;
      final int expectedLabels = parsedMetadata.labels.length;

      if (inputShape.length != 2 ||
          inputShape[0] != 1 ||
          inputShape[1] != expectedFeatures) {
        interpreter.close();
        throw StateError(
          'Unexpected model input tensor shape $inputShape; '
          'expected [1, $expectedFeatures].',
        );
      }

      if (outputShape.length != 2 ||
          outputShape[0] != 1 ||
          outputShape[1] != expectedLabels) {
        interpreter.close();
        throw StateError(
          'Unexpected model output tensor shape $outputShape; '
          'expected [1, $expectedLabels].',
        );
      }

      _metadata = parsedMetadata;
      _interpreter = interpreter;
      _initializationError = null;
    } catch (error) {
      _initializationError = error.toString();
      rethrow;
    }
  }

  /// Validates and extracts the 7 sensor values in the exact metadata order.
  /// Returns `null` if any required reading is missing, null, non-numeric,
  /// NaN, or infinite.
  List<double>? extractValidatedFeatures(
    Map<String, dynamic> sensorData, {
    List<String>? invalidFieldsOut,
  }) {
    final AiModelMetadata? meta = _metadata;
    if (meta == null) {
      throw StateError('AiPredictionService is not initialized.');
    }

    final List<double> values = <double>[];
    final List<String> invalid = <String>[];

    for (final String featureKey in meta.features) {
      if (!sensorData.containsKey(featureKey)) {
        invalid.add(featureKey);
        continue;
      }

      final dynamic raw = sensorData[featureKey];
      if (raw == null || raw is! num) {
        invalid.add(featureKey);
        continue;
      }

      final double numericValue = raw.toDouble();
      if (!numericValue.isFinite) {
        invalid.add(featureKey);
        continue;
      }

      values.add(numericValue);
    }

    if (invalid.isNotEmpty) {
      invalidFieldsOut?.addAll(invalid);
      return null;
    }

    return values;
  }

  /// Applies StandardScaler normalization `(x - mean[i]) / scale[i]` and
  /// stores the result as float32 values.
  Float32List normalizeFeatures(List<double> rawFeatures) {
    final AiModelMetadata? meta = _metadata;
    if (meta == null) {
      throw StateError('AiPredictionService is not initialized.');
    }
    if (rawFeatures.length != meta.features.length) {
      throw ArgumentError(
        'Expected ${meta.features.length} features, got ${rawFeatures.length}.',
      );
    }

    final Float32List normalized = Float32List(rawFeatures.length);
    for (int i = 0; i < rawFeatures.length; i++) {
      final double raw = rawFeatures[i];
      if (!raw.isFinite) {
        throw ArgumentError('Feature "${meta.features[i]}" is not finite: $raw');
      }
      final double scaled = (raw - meta.mean[i]) / meta.scale[i];
      if (!scaled.isFinite) {
        throw StateError(
          'Normalized value for "${meta.features[i]}" is not finite: $scaled',
        );
      }
      normalized[i] = scaled;
    }
    return normalized;
  }

  /// Runs a prediction on [sensorData] using the reused TFLite interpreter.
  /// Throws if the service is not initialized, sensor data is invalid, or
  /// inference is already in progress.
  Future<AiPredictionResult> predict(Map<String, dynamic> sensorData) async {
    if (_isDisposed) {
      throw StateError('AiPredictionService has been disposed.');
    }
    if (!isInitialized) {
      await initialize();
    }
    if (_isPredicting) {
      throw StateError('An inference operation is already in progress.');
    }

    final List<String> invalidFields = <String>[];
    final List<double>? rawFeatures = extractValidatedFeatures(
      sensorData,
      invalidFieldsOut: invalidFields,
    );
    if (rawFeatures == null) {
      throw FormatException(
        'Missing or invalid sensor readings: ${invalidFields.join(', ')}',
      );
    }

    return _runInference(rawFeatures);
  }

  /// Evaluates incoming ESP32 [sensorData] for UI consumption.
  ///
  /// Returns `null` when an inference call is already running or when the 7
  /// required sensor values are identical to the previous completed prediction,
  /// preventing overlapping or duplicate predictions.
  ///
  /// When any required reading is missing or invalid, clears cached prediction
  /// tracking and returns [AiPredictionState.waiting] so stale results are not
  /// displayed as new predictions.
  Future<AiPredictionState?> evaluateSensorData(
    Map<String, dynamic> sensorData,
  ) async {
    if (_isDisposed) return null;

    if (!isInitialized) {
      if (_initializationError != null) {
        return AiPredictionState.error(
          'Failed to load AI model: $_initializationError',
        );
      }
      try {
        await initialize();
      } catch (error) {
        return AiPredictionState.error('Failed to load AI model: $error');
      }
    }

    final List<String> invalidFields = <String>[];
    final List<double>? rawFeatures = extractValidatedFeatures(
      sensorData,
      invalidFieldsOut: invalidFields,
    );

    if (rawFeatures == null) {
      clearLastPrediction();
      return AiPredictionState.waiting(
        message: 'Waiting for valid sensor readings...',
        invalidFields: List<String>.unmodifiable(invalidFields),
      );
    }

    if (_isPredicting) {
      return null;
    }

    if (_lastResult != null &&
        _featuresEqual(_lastPredictedFeatures, rawFeatures)) {
      return null;
    }

    try {
      final AiPredictionResult result = _runInference(rawFeatures);
      _lastPredictedFeatures = List<double>.unmodifiable(rawFeatures);
      _lastResult = result;
      return AiPredictionState.predicted(result);
    } catch (error) {
      clearLastPrediction();
      return AiPredictionState.error('AI prediction error: $error');
    }
  }

  /// Clears cached feature deduplication state (e.g. when helmet disconnects).
  void clearLastPrediction() {
    _lastPredictedFeatures = null;
    _lastResult = null;
  }

  AiPredictionResult _runInference(List<double> rawFeatures) {
    final AiModelMetadata meta = _metadata!;
    final AiInterpreter interpreter = _interpreter!;

    _isPredicting = true;
    try {
      final Float32List normalized = normalizeFeatures(rawFeatures);
      // Shape [1, 7] float32 input.
      final List<Float32List> inputTensor = <Float32List>[normalized];
      // Shape [1, 3] float32 output.
      final List<List<double>> outputTensor = <List<double>>[
        List<double>.filled(meta.labels.length, 0.0),
      ];

      interpreter.run(inputTensor, outputTensor);

      final List<double> rawOutputs = outputTensor.first;
      if (rawOutputs.length != meta.labels.length) {
        throw StateError(
          'Unexpected output count ${rawOutputs.length}; '
          'expected ${meta.labels.length}.',
        );
      }

      final Map<String, double> probabilities = <String, double>{};
      final Map<String, double> percentages = <String, double>{};

      int bestIndex = 0;
      double bestProbability = double.negativeInfinity;

      for (int i = 0; i < meta.labels.length; i++) {
        final double prob = rawOutputs[i];
        if (!prob.isFinite) {
          throw StateError(
            'Model output for "${meta.labels[i]}" is not finite: $prob',
          );
        }
        final String label = meta.labels[i];
        probabilities[label] = prob;
        percentages[label] = prob * 100.0;

        if (prob > bestProbability) {
          bestProbability = prob;
          bestIndex = i;
        }
      }

      return AiPredictionResult(
        labels: meta.labels,
        probabilities: Map<String, double>.unmodifiable(probabilities),
        percentages: Map<String, double>.unmodifiable(percentages),
        predictedLabel: meta.labels[bestIndex],
        highestProbability: bestProbability,
        timestamp: DateTime.now(),
      );
    } finally {
      _isPredicting = false;
    }
  }

  static bool _featuresEqual(List<double>? a, List<double> b) {
    if (a == null || a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _interpreter?.close();
    _interpreter = null;
    clearLastPrediction();
  }
}
