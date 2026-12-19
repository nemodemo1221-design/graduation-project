/// Output of a single ESP32 TinyML safety classification received from `/data`.
class AiPredictionResult {
  final List<String> labels;
  final Map<String, double> probabilities;
  final Map<String, double> percentages;
  final String predictedLabel;
  final double highestProbability;
  final int? inferenceTimeUs;
  final DateTime timestamp;

  const AiPredictionResult({
    required this.labels,
    required this.probabilities,
    required this.percentages,
    required this.predictedLabel,
    required this.highestProbability,
    this.inferenceTimeUs,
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

  const AiPredictionState.initializing({
    String message = 'Loading AI safety model...',
  }) : this._(
          status: AiPredictionStatus.initializing,
          message: message,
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
