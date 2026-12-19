/// Output of a 5-feature safety prediction.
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

/// Immutable UI state for the 5-feature AI card.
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
