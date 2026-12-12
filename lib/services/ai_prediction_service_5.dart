import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

/// Parsed metadata from `assets/ml/5_features/model_5_metadata.json`.
class AiModel5Metadata {
  final List<double> mean;
  final List<double> scale;
  final List<String> features;
  final List<String> labels;

  const AiModel5Metadata({
    required this.mean,
    required this.scale,
    required this.features,
    required this.labels,
  });

  factory AiModel5Metadata.fromJson(Map<String, dynamic> json) {
    final List<double> mean = _parseDoubleList(json['mean'], 'mean');
    final List<double> scale = _parseDoubleList(json['scale'], 'scale');
    final List<String> features = _parseStringList(json['features'], 'features');
    final List<String> labels = _parseStringList(json['labels'], 'labels');

    if (features.isEmpty) {
      throw const FormatException(
        '5-feature metadata "features" list must not be empty.',
      );
    }
    if (mean.length != features.length) {
      throw FormatException(
        '5-feature metadata "mean" length (${mean.length}) does not match '
        '"features" length (${features.length}).',
      );
    }
    if (scale.length != features.length) {
      throw FormatException(
        '5-feature metadata "scale" length (${scale.length}) does not match '
        '"features" length (${features.length}).',
      );
    }
    for (int i = 0; i < scale.length; i++) {
      if (!scale[i].isFinite || scale[i] <= 0) {
        throw FormatException(
          '5-feature metadata "scale[$i]" (${scale[i]}) must be finite and > 0.',
        );
      }
    }
    for (int i = 0; i < mean.length; i++) {
      if (!mean[i].isFinite) {
        throw FormatException('5-feature metadata "mean[$i]" must be finite.');
      }
    }
    if (labels.isEmpty) {
      throw const FormatException(
        '5-feature metadata "labels" list must not be empty.',
      );
    }

    return AiModel5Metadata(
      mean: List<double>.unmodifiable(mean),
      scale: List<double>.unmodifiable(scale),
      features: List<String>.unmodifiable(features),
      labels: List<String>.unmodifiable(labels),
    );
  }

  static List<double> _parseDoubleList(dynamic raw, String fieldName) {
    if (raw is! List) {
      throw FormatException(
        '5-feature metadata "$fieldName" must be a JSON array.',
      );
    }
    return raw.map<double>((dynamic item) {
      if (item is! num) {
        throw FormatException(
          '5-feature metadata "$fieldName" contains non-numeric entry: $item',
        );
      }
      return item.toDouble();
    }).toList(growable: false);
  }

  static List<String> _parseStringList(dynamic raw, String fieldName) {
    if (raw is! List) {
      throw FormatException(
        '5-feature metadata "$fieldName" must be a JSON array.',
      );
    }
    return raw.map<String>((dynamic item) {
      if (item is! String || item.trim().isEmpty) {
        throw FormatException(
          '5-feature metadata "$fieldName" contains invalid string entry: $item',
        );
      }
      return item.trim();
    }).toList(growable: false);
  }
}

/// Output of a single 5-feature TFLite inference pass.
class AiPrediction5Result {
  final List<String> labels;
  final Map<String, double> probabilities;
  final Map<String, double> percentages;
  final String predictedLabel;
  final double highestProbability;
  final DateTime timestamp;

  const AiPrediction5Result({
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

enum AiPrediction5Status {
  initializing,
  waitingForSensorData,
  ready,
  error,
}

/// Immutable UI state for the independent 5-feature AI model.
class AiPrediction5State {
  final AiPrediction5Status status;
  final AiPrediction5Result? result;
  final String? message;
  final List<String> invalidFields;

  const AiPrediction5State._({
    required this.status,
    this.result,
    this.message,
    this.invalidFields = const <String>[],
  });

  const AiPrediction5State.initializing()
      : this._(
          status: AiPrediction5Status.initializing,
          message: 'Loading 5-feature AI model...',
        );

  const AiPrediction5State.waiting({
    String message = 'Waiting for Sensor Data',
    List<String> invalidFields = const <String>[],
  }) : this._(
          status: AiPrediction5Status.waitingForSensorData,
          message: message,
          invalidFields: invalidFields,
        );

  const AiPrediction5State.ready(AiPrediction5Result result)
      : this._(
          status: AiPrediction5Status.ready,
          result: result,
          message: 'Ready',
        );

  const AiPrediction5State.error(String message)
      : this._(
          status: AiPrediction5Status.error,
          message: message,
        );

  String get statusLabel {
    switch (status) {
      case AiPrediction5Status.initializing:
        return 'Initializing';
      case AiPrediction5Status.waitingForSensorData:
        return 'Waiting for Sensor Data';
      case AiPrediction5Status.ready:
        return 'Ready';
      case AiPrediction5Status.error:
        return 'Error';
    }
  }
}

/// Independent interpreter interface for the 5-feature TFLite model.
abstract interface class Ai5Interpreter {
  List<int> getInputShape();
  List<int> getOutputShape();
  void run(Object input, Object output);
  void close();
}

class _TfliteFlutter5Interpreter implements Ai5Interpreter {
  final Interpreter _interpreter;

  _TfliteFlutter5Interpreter(this._interpreter);

  @override
  List<int> getInputShape() {
    final List<Tensor> inputs = _interpreter.getInputTensors();
    if (inputs.isEmpty) {
      throw StateError('5-feature TFLite model has no input tensors.');
    }
    return inputs.first.shape;
  }

  @override
  List<int> getOutputShape() {
    final List<Tensor> outputs = _interpreter.getOutputTensors();
    if (outputs.isEmpty) {
      throw StateError('5-feature TFLite model has no output tensors.');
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

/// Independent AI prediction service for the 5-feature Smart Helmet model
/// (`env_temp`, `humidity`, `MQ135`, `acc_mag`, `gyro_mag`).
///
/// Operates completely separately from the 7-feature [AiPredictionService] and
/// does not require `HR` or `SpO2`.
class AiPredictionService5 {
  static const String defaultModelAssetPath =
      'assets/ml/5_features/model_5_features.tflite';
  static const String defaultMetadataAssetPath =
      'assets/ml/5_features/model_5_metadata.json';

  final String modelAssetPath;
  final String metadataAssetPath;
  final AssetBundle _bundle;
  final Future<Ai5Interpreter> Function(Uint8List modelBytes) _interpreterBuilder;

  AiModel5Metadata? _metadata;
  Ai5Interpreter? _interpreter;
  Future<void>? _initializingFuture;
  String? _initializationError;
  bool _isDisposed = false;
  bool _isPredicting = false;

  List<double>? _lastPredictedFeatures;
  AiPrediction5Result? _lastResult;

  AiPredictionService5({
    this.modelAssetPath = defaultModelAssetPath,
    this.metadataAssetPath = defaultMetadataAssetPath,
    AssetBundle? bundle,
    Future<Ai5Interpreter> Function(Uint8List modelBytes)? interpreterBuilder,
  })  : _bundle = bundle ?? rootBundle,
        _interpreterBuilder = interpreterBuilder ?? _defaultInterpreterBuilder;

  static Future<Ai5Interpreter> _defaultInterpreterBuilder(
    Uint8List modelBytes,
  ) async {
    final Interpreter interpreter = Interpreter.fromBuffer(modelBytes);
    return _TfliteFlutter5Interpreter(interpreter);
  }

  bool get isInitialized => _interpreter != null && _metadata != null;
  bool get isPredicting => _isPredicting;
  AiModel5Metadata? get metadata => _metadata;
  String? get initializationError => _initializationError;

  /// Loads `model_5_metadata.json` and initializes `model_5_features.tflite` once.
  Future<void> initialize() {
    if (_isDisposed) {
      throw StateError('AiPredictionService5 has been disposed.');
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
        throw const FormatException(
          '5-feature model metadata JSON root must be an object.',
        );
      }
      final AiModel5Metadata parsedMetadata =
          AiModel5Metadata.fromJson(decoded);

      if (parsedMetadata.features.length != 5) {
        throw FormatException(
          '5-feature model metadata must define 5 features; '
          'found ${parsedMetadata.features.length}.',
        );
      }

      final ByteData modelData = await _bundle.load(modelAssetPath);
      final Uint8List modelBytes = modelData.buffer.asUint8List(
        modelData.offsetInBytes,
        modelData.lengthInBytes,
      );

      final Ai5Interpreter interpreter = await _interpreterBuilder(modelBytes);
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
          'Unexpected 5-feature model input shape $inputShape; '
          'expected [1, $expectedFeatures].',
        );
      }

      if (outputShape.length != 2 ||
          outputShape[0] != 1 ||
          outputShape[1] != expectedLabels) {
        interpreter.close();
        throw StateError(
          'Unexpected 5-feature model output shape $outputShape; '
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

  /// Extracts and validates the 5 required features (`env_temp`, `humidity`,
  /// `MQ135`, `acc_mag`, `gyro_mag`) in the exact order defined by
  /// `model_5_metadata.json`. Returns `null` if any of the 5 values is missing,
  /// null, non-numeric, NaN, or infinite.
  List<double>? extractValidatedFeatures(
    Map<String, dynamic> sensorData, {
    List<String>? invalidFieldsOut,
  }) {
    final AiModel5Metadata? meta = _metadata;
    if (meta == null) {
      throw StateError('AiPredictionService5 is not initialized.');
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

  /// Applies StandardScaler normalization `(rawValue - mean[i]) / scale[i]`
  /// using the 5-feature metadata and stores values in a `Float32List`.
  Float32List normalizeFeatures(List<double> rawFeatures) {
    final AiModel5Metadata? meta = _metadata;
    if (meta == null) {
      throw StateError('AiPredictionService5 is not initialized.');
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

  /// Runs inference on [sensorData] using the 5-feature TFLite interpreter.
  Future<AiPrediction5Result> predict(Map<String, dynamic> sensorData) async {
    if (_isDisposed) {
      throw StateError('AiPredictionService5 has been disposed.');
    }
    if (!isInitialized) {
      await initialize();
    }
    if (_isPredicting) {
      throw StateError('A 5-feature inference operation is already in progress.');
    }

    final List<String> invalidFields = <String>[];
    final List<double>? rawFeatures = extractValidatedFeatures(
      sensorData,
      invalidFieldsOut: invalidFields,
    );
    if (rawFeatures == null) {
      throw FormatException(
        'Missing or invalid 5-feature sensor readings: '
        '${invalidFields.join(', ')}',
      );
    }

    return _runInference(rawFeatures);
  }

  /// Evaluates incoming ESP32 [sensorData] independently for the 5-feature UI.
  ///
  /// Returns `null` if inference is already running or if all 5 inputs match
  /// the previous completed prediction. Clears cached results when any of the
  /// 5 inputs is missing or invalid.
  Future<AiPrediction5State?> evaluateSensorData(
    Map<String, dynamic> sensorData,
  ) async {
    if (_isDisposed) return null;

    if (!isInitialized) {
      if (_initializationError != null) {
        return AiPrediction5State.error(
          'Failed to load 5-feature model: $_initializationError',
        );
      }
      try {
        await initialize();
      } catch (error) {
        return AiPrediction5State.error(
          'Failed to load 5-feature model: $error',
        );
      }
    }

    final List<String> invalidFields = <String>[];
    final List<double>? rawFeatures = extractValidatedFeatures(
      sensorData,
      invalidFieldsOut: invalidFields,
    );

    if (rawFeatures == null) {
      clearLastPrediction();
      return AiPrediction5State.waiting(
        message: 'Waiting for Sensor Data',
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
      final AiPrediction5Result result = _runInference(rawFeatures);
      _lastPredictedFeatures = List<double>.unmodifiable(rawFeatures);
      _lastResult = result;
      return AiPrediction5State.ready(result);
    } catch (error) {
      clearLastPrediction();
      return AiPrediction5State.error('5-feature prediction error: $error');
    }
  }

  void clearLastPrediction() {
    _lastPredictedFeatures = null;
    _lastResult = null;
  }

  AiPrediction5Result _runInference(List<double> rawFeatures) {
    final AiModel5Metadata meta = _metadata!;
    final Ai5Interpreter interpreter = _interpreter!;

    _isPredicting = true;
    try {
      final Float32List normalized = normalizeFeatures(rawFeatures);
      // Shape [1, 5] float32 input.
      final List<Float32List> inputTensor = <Float32List>[normalized];
      // Shape [1, 3] float32 output.
      final List<List<double>> outputTensor = <List<double>>[
        List<double>.filled(meta.labels.length, 0.0),
      ];

      interpreter.run(inputTensor, outputTensor);

      final List<double> rawOutputs = outputTensor.first;
      if (rawOutputs.length != meta.labels.length) {
        throw StateError(
          'Unexpected 5-feature output count ${rawOutputs.length}; '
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
            '5-feature model output for "${meta.labels[i]}" is not finite: $prob',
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

      return AiPrediction5Result(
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
