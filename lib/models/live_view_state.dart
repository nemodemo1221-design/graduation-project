import '../helmet_service.dart';
import '../services/ai_prediction_service.dart';
import '../services/ai_prediction_service_5.dart';
import 'sensor_snapshot.dart';

/// Immutable UI snapshot consumed by Home, Analysis, and the live Analysis
/// Bottom Sheet whenever ESP32 telemetry or AI inference updates.
class HelmindLiveViewState {
  final bool isLoading;
  final bool isOnline;
  final bool hasAlarm;
  final String helmetId;
  final String? ipAddress;
  final String? errorMessage;
  final Map<String, dynamic>? helmetData;
  final HelmetService? helmetService;
  final AiPredictionState ai7State;
  final AiPrediction5State ai5State;
  final HelmindSensorHistory history;
  final int revision;

  const HelmindLiveViewState({
    required this.isLoading,
    required this.isOnline,
    required this.hasAlarm,
    required this.helmetId,
    required this.ipAddress,
    required this.errorMessage,
    required this.helmetData,
    required this.helmetService,
    required this.ai7State,
    required this.ai5State,
    required this.history,
    required this.revision,
  });
}
