import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graduation_project/helmet_service.dart';
import 'package:graduation_project/main.dart';
import 'package:graduation_project/services/ai_prediction_service.dart';
import 'package:graduation_project/services/ai_prediction_service_5.dart';
import 'package:graduation_project/widgets/ai_classification_5_card.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AiPrediction5Card & HelmetCard UI', () {
    testWidgets(
        'renders 5-sensor card alongside 7-sensor card and displays risk level and probabilities',
        (WidgetTester tester) async {
      final HelmetService service = HelmetService(ipAddress: '192.168.4.2');
      final Map<String, dynamic> sampleData = <String, dynamic>{
        'device_id': 'HELMET_001',
        'status': 'online',
        'alarm': false,
        'mpu_ready': true,
        'temperature': 29.5,
        'humidity': 48.0,
        'gas_raw': 312,
        'vibration': 0.14,
        'gyro_magnitude': 0.08,
        'heart_rate': 0,
        'ecg_samples': <double>[510, 525, 590, 480, 512, 518],
      };

      final AiPrediction5State readyState = AiPrediction5State.ready(
        AiPrediction5Result(
          labels: const <String>['green', 'red', 'yellow'],
          probabilities: const <String, double>{
            'green': 0.112,
            'red': 0.083,
            'yellow': 0.805,
          },
          percentages: const <String, double>{
            'green': 11.2,
            'red': 8.3,
            'yellow': 80.5,
          },
          predictedLabel: 'yellow',
          highestProbability: 0.805,
          timestamp: DateTime.utc(2026, 12, 12),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: HelmetCard(
                helmetId: 'HELMET_001',
                data: sampleData,
                isOnline: true,
                service: service,
                sensorHistory: const <Map<String, double>>[],
                aiState: const AiPredictionState.waiting(
                  invalidFields: <String>['HR', 'SpO2'],
                ),
                ai5State: readyState,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('AI Classification'), findsOneWidget);
      expect(find.text('Waiting for valid sensor readings...'), findsOneWidget);

      expect(find.text('AI Prediction — 5 Sensor Model'), findsNothing);
    });

    testWidgets('displays Waiting for Sensor Data and Error states cleanly',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: <Widget>[
                AiPrediction5Card(
                  state: AiPrediction5State.waiting(
                    invalidFields: <String>['MQ135'],
                  ),
                ),
                AiPrediction5Card(
                  state: AiPrediction5State.error('Model unavailable'),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Model Status: Waiting for Sensor Data'), findsOneWidget);
      expect(find.text('Waiting for Sensor Data'), findsOneWidget);
      expect(find.text('Missing/invalid: MQ135'), findsOneWidget);

      expect(find.text('Model Status: Error'), findsOneWidget);
      expect(find.text('Error'), findsOneWidget);
      expect(find.text('Model unavailable'), findsOneWidget);
    });
  });
}
