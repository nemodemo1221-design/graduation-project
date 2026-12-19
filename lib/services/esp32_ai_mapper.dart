import 'ai_prediction_service.dart';

/// Parsed TinyML prediction payload returned by the ESP32 /data endpoint.
class Esp32AiPrediction {
  static const List<String> classLabels = ['green', 'red', 'yellow'];

  final bool aiReady;
  final bool aiValid;
  final int? aiClass;
  final String? predictedLabel;
  final double? greenProbability;
  final double? redProbability;
  final double? yellowProbability;
  final int? inferenceTimeUs;

  const Esp32AiPrediction({
    required this.aiReady,
    required this.aiValid,
    this.aiClass,
    this.predictedLabel,
    this.greenProbability,
    this.redProbability,
    this.yellowProbability,
    this.inferenceTimeUs,
  });

  static String? labelForClassIndex(int classIndex) {
    switch (classIndex) {
      case 0:
        return 'green';
      case 1:
        return 'red';
      case 2:
        return 'yellow';
      default:
        return null;
    }
  }
}

class Esp32AiMapper {
  Esp32AiMapper._();

  static const double _probTolerance = 1e-5;

  static AiPredictionState mapToPredictionState(
      Map<String, dynamic>? data, {
        DateTime? timestamp,
      }) {
    if (data == null || data['status'] != 'online') {
      return const AiPredictionState.waiting();
    }

    final rawReady = data['ai_ready'];
    if (rawReady is! bool) {
      return const AiPredictionState.waiting(
        message: 'Waiting for ESP32 AI model status...',
        invalidFields: ['ai_ready'],
      );
    }

    if (!rawReady) {
      return const AiPredictionState.initializing(
        message: 'ESP32 TinyML model initializing...',
      );
    }

    final rawValid = data['ai_valid'];
    if (rawValid is! bool) {
      return const AiPredictionState.waiting(
        message: 'Waiting for valid sensor readings...',
        invalidFields: ['ai_valid'],
      );
    }

    if (!rawValid) {
      return const AiPredictionState.waiting(
        message: 'Waiting for valid sensor readings...',
      );
    }

    final List<String> invalidFields = [];

    final int? classIndex = _parseClassIndex(data['ai_class']);
    final String? predictedLabel = classIndex != null
        ? Esp32AiPrediction.labelForClassIndex(classIndex)
        : null;

    if (predictedLabel == null) {
      invalidFields.add('ai_class');
    }

    final double? greenProb = _parseProbability(data['ai_green']);
    if (greenProb == null) invalidFields.add('ai_green');

    final double? redProb = _parseProbability(data['ai_red']);
    if (redProb == null) invalidFields.add('ai_red');

    final double? yellowProb = _parseProbability(data['ai_yellow']);
    if (yellowProb == null) invalidFields.add('ai_yellow');

    if (invalidFields.isNotEmpty) {
      return AiPredictionState.waiting(
        message: 'Invalid ESP32 AI response',
        invalidFields: List.unmodifiable(invalidFields),
      );
    }

    final probabilities = Map<String, double>.unmodifiable({
      'green': greenProb!,
      'red': redProb!,
      'yellow': yellowProb!,
    });

    final percentages = Map<String, double>.unmodifiable({
      'green': greenProb * 100.0,
      'red': redProb * 100.0,
      'yellow': yellowProb * 100.0,
    });

    return AiPredictionState.predicted(
      AiPredictionResult(
        labels: Esp32AiPrediction.classLabels,
        probabilities: probabilities,
        percentages: percentages,
        predictedLabel: predictedLabel!,
        highestProbability: probabilities[predictedLabel]!,
        inferenceTimeUs: _parseInferenceUs(data['ai_inference_us']),
        timestamp: timestamp ?? DateTime.now(),
      ),
    );
  }

  /// Accepts numeric indices (0, 1, 2) and text labels.
  static int? _parseClassIndex(dynamic raw) {
    if (raw is num && raw.isFinite) {
      final int value = raw.toInt();
      if (raw == value && value >= 0 && value <= 2) {
        return value;
      }
      return null;
    }

    if (raw is String) {
      switch (raw.trim().toLowerCase()) {
        case 'green':
          return 0;
        case 'red':
          return 1;
        case 'yellow':
          return 2;
      }
    }

    return null;
  }

  /// Accepts either normalized probabilities (0..1)
  /// or ESP32 percentages (0..100), returning normalized values.
  static double? _parseProbability(dynamic raw) {
    if (raw is! num) return null;

    double value = raw.toDouble();
    if (!value.isFinite) return null;

    if (value < -_probTolerance || value > 100.0 + _probTolerance) {
      return null;
    }

    value = value.clamp(0.0, 100.0);

    if (value > 1.0) {
      value /= 100.0;
    }

    return value.clamp(0.0, 1.0);
  }

  static int? _parseInferenceUs(dynamic raw) {
    if (raw is! num) return null;

    final double value = raw.toDouble();
    if (!value.isFinite || value < 0) return null;

    return value.round();
  }
}