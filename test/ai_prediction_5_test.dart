import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graduation_project/helmet_service.dart';
import 'package:graduation_project/main.dart';
import 'package:graduation_project/services/ai_prediction_service.dart';
import 'package:graduation_project/services/ai_prediction_service_5.dart';

class _FakeAi5Interpreter implements Ai5Interpreter {
  final List<int> inputShape;
  final List<int> outputShape;
  final List<double> Function(Float32List normalizedInput) onRun;

  int runCount = 0;
  int closeCount = 0;
  Float32List? lastNormalizedInput;
  List<int>? lastInputShape;

  _FakeAi5Interpreter({
    this.inputShape = const <int>[1, 5],
    this.outputShape = const <int>[1, 3],
    required this.onRun,
  });

  @override
  List<int> getInputShape() => inputShape;

  @override
  List<int> getOutputShape() => outputShape;

  @override
  void run(Object input, Object output) {
    runCount++;
    final List<Float32List> inputList = input as List<Float32List>;
    lastInputShape = <int>[inputList.length, inputList.first.length];
    lastNormalizedInput = Float32List.fromList(inputList.first);

    final List<double> probs = onRun(lastNormalizedInput!);
    final List<List<double>> outputList = output as List<List<double>>;
    for (int i = 0; i < probs.length; i++) {
      outputList[0][i] = probs[i];
    }
  }

  @override
  void close() {
    closeCount++;
  }
}

class _FakeAi7Interpreter implements AiInterpreter {
  @override
  List<int> getInputShape() => const <int>[1, 7];

  @override
  List<int> getOutputShape() => const <int>[1, 3];

  @override
  void run(Object input, Object output) {
    final List<List<double>> outputList = output as List<List<double>>;
    outputList[0][0] = 0.80;
    outputList[0][1] = 0.10;
    outputList[0][2] = 0.10;
  }

  @override
  void close() {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Payload without HR and SpO2 (simulating MAX30102 with no finger detected).
  const Map<String, dynamic> fiveFeatureOnlyPayload = <String, dynamic>{
    'device_id': 'HELMET_001',
    'status': 'online',
    'alarm': false,
    'gyro_mag': 94.49305594588498,
    'acc_mag': 10.67825811698266,
    'MQ135': 445.06735947244033,
    'humidity': 50.05641141666054,
    'env_temp': 33.714744466833565,
  };

  group('5-Feature Assets & Metadata', () {
    test('model_5_metadata.json and model_5_features.tflite load from rootBundle',
        () async {
      final String metadataRaw = await rootBundle
          .loadString('assets/ml/5_features/model_5_metadata.json');
      expect(metadataRaw, contains('env_temp'));
      expect(metadataRaw, isNot(contains('"HR"')));
      expect(metadataRaw, isNot(contains('"SpO2"')));

      final ByteData modelBytes = await rootBundle
          .load('assets/ml/5_features/model_5_features.tflite');
      expect(modelBytes.lengthInBytes, 12488);
    });
  });

  group('AiPredictionService5', () {
    test(
        'loads once, accepts 5 features in exact order without HR/SpO2, normalizes [1,5] float32, and outputs 3 probabilities',
        () async {
      int builderCalls = 0;
      late _FakeAi5Interpreter fakeInterpreter;

      final AiPredictionService5 service5 = AiPredictionService5(
        interpreterBuilder: (Uint8List modelBytes) async {
          builderCalls++;
          expect(modelBytes.length, 12488);
          fakeInterpreter = _FakeAi5Interpreter(
            onRun: (_) => <double>[0.855, 0.045, 0.100],
          );
          return fakeInterpreter;
        },
      );

      await service5.initialize();
      await service5.initialize();
      expect(builderCalls, 1);
      expect(service5.isInitialized, isTrue);
      expect(service5.metadata!.features, <String>[
        'env_temp',
        'humidity',
        'MQ135',
        'acc_mag',
        'gyro_mag',
      ]);
      expect(service5.metadata!.labels, <String>['green', 'red', 'yellow']);

      // Predict without HR or SpO2 present at all
      final AiPrediction5Result result =
          await service5.predict(fiveFeatureOnlyPayload);
      expect(fakeInterpreter.runCount, 1);
      expect(fakeInterpreter.lastInputShape, <int>[1, 5]);
      expect(fakeInterpreter.lastNormalizedInput, isA<Float32List>());
      for (final double v in fakeInterpreter.lastNormalizedInput!) {
        expect(v, closeTo(0.0, 1e-5));
      }
      expect(result.predictedLabelUpper, 'GREEN');
      expect(result.percentageFor('green'), closeTo(85.5, 1e-6));
      expect(result.percentageFor('red'), closeTo(4.5, 1e-6));
      expect(result.percentageFor('yellow'), closeTo(10.0, 1e-6));

      // Verify StandardScaler calculation matches metadata mean & scale
      final Map<String, dynamic> shiftedPayload = <String, dynamic>{
        'HR': null,
        'SpO2': double.nan,
        'env_temp':
            service5.metadata!.mean[0] + service5.metadata!.scale[0] * 1.25,
        'humidity':
            service5.metadata!.mean[1] - service5.metadata!.scale[1] * 0.5,
        'MQ135':
            service5.metadata!.mean[2] + service5.metadata!.scale[2] * 2.0,
        'acc_mag':
            service5.metadata!.mean[3] - service5.metadata!.scale[3] * 1.5,
        'gyro_mag':
            service5.metadata!.mean[4] + service5.metadata!.scale[4] * 0.75,
      };
      await service5.predict(shiftedPayload);
      expect(fakeInterpreter.runCount, 2);

      final List<double> expected = <double>[1.25, -0.5, 2.0, -1.5, 0.75];
      for (int i = 0; i < 5; i++) {
        expect(
          fakeInterpreter.lastNormalizedInput![i],
          closeTo(expected[i], 1e-5),
        );
      }

      service5.dispose();
      expect(fakeInterpreter.closeCount, 1);
    });

    test(
        'runs independently when 7-feature model is waiting for HR/SpO2, and rejects invalid 5-feature inputs',
        () async {
      final AiPredictionService service7 = AiPredictionService(
        interpreterBuilder: (_) async => _FakeAi7Interpreter(),
      );
      final AiPredictionService5 service5 = AiPredictionService5(
        interpreterBuilder: (_) async => _FakeAi5Interpreter(
          onRun: (_) => <double>[0.12, 0.73, 0.15],
        ),
      );

      final AiPredictionState? state7 =
          await service7.evaluateSensorData(fiveFeatureOnlyPayload);
      final AiPrediction5State? state5 =
          await service5.evaluateSensorData(fiveFeatureOnlyPayload);

      expect(state7!.status, AiPredictionStatus.waitingForValidData);
      expect(state7.invalidFields, <String>['HR', 'SpO2']);

      expect(state5!.status, AiPrediction5Status.ready);
      expect(state5.result!.predictedLabelUpper, 'RED');
      expect(state5.result!.percentageFor('red'), closeTo(73.0, 1e-6));

      // Duplicate identical valid readings are skipped
      expect(await service5.evaluateSensorData(fiveFeatureOnlyPayload), isNull);

      // Invalid/missing 5-feature readings clear state cleanly
      final List<Map<String, dynamic>> invalidPayloads = <Map<String, dynamic>>[
        Map<String, dynamic>.from(fiveFeatureOnlyPayload)..remove('MQ135'),
        Map<String, dynamic>.from(fiveFeatureOnlyPayload)..['env_temp'] = null,
        Map<String, dynamic>.from(fiveFeatureOnlyPayload)
          ..['humidity'] = double.nan,
        Map<String, dynamic>.from(fiveFeatureOnlyPayload)
          ..['acc_mag'] = double.infinity,
        Map<String, dynamic>.from(fiveFeatureOnlyPayload)
          ..['gyro_mag'] = 'invalid',
      ];

      for (final Map<String, dynamic> bad in invalidPayloads) {
        final AiPrediction5State? badState =
            await service5.evaluateSensorData(bad);
        expect(badState!.status, AiPrediction5Status.waitingForSensorData);
        expect(badState.result, isNull);
        expect(badState.statusLabel, 'Waiting for Sensor Data');
      }

      service7.dispose();
      service5.dispose();
    });

    test('rejects wrong input or output tensor shapes cleanly', () async {
      final AiPredictionService5 badInput = AiPredictionService5(
        interpreterBuilder: (_) async => _FakeAi5Interpreter(
          inputShape: const <int>[1, 7],
          onRun: (_) => <double>[0.33, 0.33, 0.34],
        ),
      );
      await expectLater(badInput.initialize(), throwsStateError);
      expect(badInput.initializationError, contains('[1, 5]'));

      final AiPredictionService5 badOutput = AiPredictionService5(
        interpreterBuilder: (_) async => _FakeAi5Interpreter(
          outputShape: const <int>[1, 2],
          onRun: (_) => <double>[0.5, 0.5],
        ),
      );
      await expectLater(badOutput.initialize(), throwsStateError);
      expect(badOutput.initializationError, contains('[1, 3]'));
    });
  });

  group('AiPrediction5Card & HelmetCard independent UI', () {
    testWidgets(
        'renders independent 5-sensor card alongside 7-sensor card and updates risk level and probabilities',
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

      // Existing 7-feature card remains independent in waiting state
      expect(find.text('AI Classification'), findsOneWidget);
      expect(find.text('Waiting for valid sensor readings...'), findsOneWidget);

      // New 5-feature card displays its own predictions independently
      expect(find.text('AI Prediction — 5 Sensor Model'), findsOneWidget);
      expect(find.text('Model Status: Ready'), findsOneWidget);
      expect(find.text('Predicted Risk Level: YELLOW'), findsOneWidget);
      expect(find.text('11.2%'), findsOneWidget);
      expect(find.text('8.3%'), findsOneWidget);
      expect(find.text('80.5%'), findsNWidgets(2));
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
                  state: AiPrediction5State.error('Model file missing'),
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
      expect(find.text('Model file missing'), findsOneWidget);
    });
  });
}
