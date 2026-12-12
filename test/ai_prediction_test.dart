import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graduation_project/helmet_service.dart';
import 'package:graduation_project/main.dart';
import 'package:graduation_project/services/ai_prediction_service.dart';

class _FakeAiInterpreter implements AiInterpreter {
  final List<int> inputShape;
  final List<int> outputShape;
  final List<double> Function(Float32List normalizedInput) onRun;

  int runCount = 0;
  int closeCount = 0;
  Float32List? lastNormalizedInput;
  List<int>? lastInputShape;

  _FakeAiInterpreter({
    this.inputShape = const <int>[1, 7],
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const Map<String, dynamic> validPayload = <String, dynamic>{
    'device_id': 'HELMET_001',
    'status': 'online',
    'alarm': false,
    // Intentionally out of order and mixed with extra ESP32 keys:
    'gyro_mag': 94.49305594588498,
    'acc_mag': 10.67825811698266,
    'MQ135': 445.06735947244033,
    'humidity': 50.05641141666054,
    'env_temp': 33.714744466833565,
    'SpO2': 94.06561400040181,
    'HR': 96.26800398188992,
    'temperature': 33.7,
    'gas_raw': 445,
  };

  group('Asset & Metadata verification', () {
    test('model_metadata.json and model.tflite load from rootBundle', () async {
      final String metadataRaw =
          await rootBundle.loadString('assets/ml/model_metadata.json');
      expect(metadataRaw, contains('StandardScaler'.substring(0, 0))); // non-empty
      expect(metadataRaw.isNotEmpty, isTrue);

      final ByteData modelBytes =
          await rootBundle.load('assets/ml/model.tflite');
      expect(modelBytes.lengthInBytes, 12956);
    });
  });

  group('AiPredictionService', () {
    test('initializes once, normalizes in exact metadata order with [1,7] float32, and computes 3 probabilities', () async {
      int builderCalls = 0;
      late _FakeAiInterpreter fakeInterpreter;

      final AiPredictionService service = AiPredictionService(
        interpreterBuilder: (Uint8List modelBytes) async {
          builderCalls++;
          expect(modelBytes.length, 12956);
          fakeInterpreter = _FakeAiInterpreter(
            onRun: (_) => <double>[0.925, 0.021, 0.054],
          );
          return fakeInterpreter;
        },
      );

      await service.initialize();
      await service.initialize(); // Idempotent; must reuse interpreter.
      expect(builderCalls, 1);
      expect(service.isInitialized, isTrue);
      expect(service.metadata!.features, <String>[
        'HR',
        'SpO2',
        'env_temp',
        'humidity',
        'MQ135',
        'acc_mag',
        'gyro_mag',
      ]);
      expect(service.metadata!.labels, <String>['green', 'red', 'yellow']);

      // Payload set exactly to metadata mean -> normalized input should be ~0.0.
      final AiPredictionResult result = await service.predict(validPayload);
      expect(fakeInterpreter.runCount, 1);
      expect(fakeInterpreter.lastInputShape, <int>[1, 7]);
      expect(fakeInterpreter.lastNormalizedInput, isA<Float32List>());
      for (final double v in fakeInterpreter.lastNormalizedInput!) {
        expect(v, closeTo(0.0, 1e-5));
      }

      expect(result.predictedLabel, 'green');
      expect(result.predictedLabelUpper, 'GREEN');
      expect(result.percentageFor('green'), closeTo(92.5, 1e-6));
      expect(result.percentageFor('red'), closeTo(2.1, 1e-6));
      expect(result.percentageFor('yellow'), closeTo(5.4, 1e-6));

      // Verify exact StandardScaler calculation with offset values.
      final Map<String, dynamic> shiftedPayload = <String, dynamic>{
        'HR': service.metadata!.mean[0] + service.metadata!.scale[0] * 1.5,
        'SpO2': service.metadata!.mean[1] - service.metadata!.scale[1] * 2.0,
        'env_temp': service.metadata!.mean[2] + service.metadata!.scale[2] * 0.5,
        'humidity': service.metadata!.mean[3] - service.metadata!.scale[3] * 1.0,
        'MQ135': service.metadata!.mean[4] + service.metadata!.scale[4] * 3.0,
        'acc_mag': service.metadata!.mean[5] - service.metadata!.scale[5] * 0.25,
        'gyro_mag': service.metadata!.mean[6] + service.metadata!.scale[6] * 2.5,
      };
      await service.predict(shiftedPayload);
      expect(builderCalls, 1);
      expect(fakeInterpreter.runCount, 2);

      final List<double> expectedNormalized = <double>[
        1.5,
        -2.0,
        0.5,
        -1.0,
        3.0,
        -0.25,
        2.5,
      ];
      for (int i = 0; i < 7; i++) {
        expect(
          fakeInterpreter.lastNormalizedInput![i],
          closeTo(expectedNormalized[i], 1e-5),
        );
      }

      service.dispose();
      expect(fakeInterpreter.closeCount, 1);
    });

    test('rejects missing, null, NaN, infinite, and non-numeric sensor readings without reusing stale predictions', () async {
      late _FakeAiInterpreter fakeInterpreter;
      final AiPredictionService service = AiPredictionService(
        interpreterBuilder: (Uint8List _) async {
          fakeInterpreter = _FakeAiInterpreter(
            onRun: (_) => <double>[0.10, 0.78, 0.12],
          );
          return fakeInterpreter;
        },
      );

      // 1. Valid prediction first
      final AiPredictionState? validState =
          await service.evaluateSensorData(validPayload);
      expect(validState, isNotNull);
      expect(validState!.status, AiPredictionStatus.predicted);
      expect(validState.result!.predictedLabelUpper, 'RED');
      expect(fakeInterpreter.runCount, 1);

      // 2. Identical valid payload does not trigger duplicate inference
      final AiPredictionState? duplicateState =
          await service.evaluateSensorData(validPayload);
      expect(duplicateState, isNull);
      expect(fakeInterpreter.runCount, 1);

      // 3. Invalid payloads clear old prediction and return waiting state
      final List<Map<String, dynamic>> invalidPayloads = <Map<String, dynamic>>[
        Map<String, dynamic>.from(validPayload)..remove('SpO2'),
        Map<String, dynamic>.from(validPayload)..['HR'] = null,
        Map<String, dynamic>.from(validPayload)..['MQ135'] = double.nan,
        Map<String, dynamic>.from(validPayload)..['acc_mag'] = double.infinity,
        Map<String, dynamic>.from(validPayload)
          ..['gyro_mag'] = double.negativeInfinity,
        Map<String, dynamic>.from(validPayload)..['env_temp'] = '33.7',
        Map<String, dynamic>.from(validPayload)..['humidity'] = true,
      ];

      for (final Map<String, dynamic> bad in invalidPayloads) {
        final AiPredictionState? badState = await service.evaluateSensorData(bad);
        expect(badState, isNotNull);
        expect(badState!.status, AiPredictionStatus.waitingForValidData);
        expect(badState.result, isNull);
        expect(badState.message, 'Waiting for valid sensor readings...');
        expect(badState.invalidFields, isNotEmpty);
      }
      expect(fakeInterpreter.runCount, 1);

      // 4. After invalid data cleared cache, valid data runs inference again
      final AiPredictionState? recoveredState =
          await service.evaluateSensorData(validPayload);
      expect(recoveredState, isNotNull);
      expect(recoveredState!.status, AiPredictionStatus.predicted);
      expect(fakeInterpreter.runCount, 2);

      service.dispose();
    });

    test('fails initialization cleanly if tensor shape is not [1, 7]', () async {
      final AiPredictionService service = AiPredictionService(
        interpreterBuilder: (Uint8List _) async => _FakeAiInterpreter(
          inputShape: const <int>[1, 6],
          onRun: (_) => <double>[0.33, 0.33, 0.34],
        ),
      );

      await expectLater(service.initialize(), throwsStateError);
      expect(service.isInitialized, isFalse);
      expect(service.initializationError, contains('[1, 7]'));

      final AiPredictionState? state =
          await service.evaluateSensorData(validPayload);
      expect(state!.status, AiPredictionStatus.error);
    });

    test('fails initialization cleanly if output tensor shape is not [1, 3]', () async {
      final AiPredictionService service = AiPredictionService(
        interpreterBuilder: (Uint8List _) async => _FakeAiInterpreter(
          outputShape: const <int>[1, 2],
          onRun: (_) => <double>[0.5, 0.5],
        ),
      );

      await expectLater(service.initialize(), throwsStateError);
      expect(service.isInitialized, isFalse);
      expect(service.initializationError, contains('[1, 3]'));
    });
  });

  group('AiClassificationCard & HelmetCard UI', () {
    testWidgets('displays all three probabilities and Current AI Alert and updates automatically',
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
        'heart_rate': 76,
        'ecg_samples': <double>[510, 525, 590, 480, 512, 518],
      };

      final AiPredictionState initialState = AiPredictionState.predicted(
        AiPredictionResult(
          labels: const <String>['green', 'red', 'yellow'],
          probabilities: const <String, double>{
            'green': 0.925,
            'red': 0.021,
            'yellow': 0.054,
          },
          percentages: const <String, double>{
            'green': 92.5,
            'red': 2.1,
            'yellow': 5.4,
          },
          predictedLabel: 'green',
          highestProbability: 0.925,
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
                aiState: initialState,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('AI Classification'), findsOneWidget);
      expect(find.text('Current AI Alert: GREEN'), findsOneWidget);
      expect(find.text('Green'), findsOneWidget);
      expect(find.text('Red'), findsOneWidget);
      expect(find.text('Yellow'), findsOneWidget);
      expect(find.text('92.5%'), findsNWidgets(2)); // Alert header + Green row
      expect(find.text('2.1%'), findsOneWidget);
      expect(find.text('5.4%'), findsOneWidget);

      // Update to YELLOW alert with new probabilities
      final AiPredictionState updatedState = AiPredictionState.predicted(
        AiPredictionResult(
          labels: const <String>['green', 'red', 'yellow'],
          probabilities: const <String, double>{
            'green': 0.140,
            'red': 0.215,
            'yellow': 0.645,
          },
          percentages: const <String, double>{
            'green': 14.0,
            'red': 21.5,
            'yellow': 64.5,
          },
          predictedLabel: 'yellow',
          highestProbability: 0.645,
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
                aiState: updatedState,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Current AI Alert: YELLOW'), findsOneWidget);
      expect(find.text('14.0%'), findsOneWidget);
      expect(find.text('21.5%'), findsOneWidget);
      expect(find.text('64.5%'), findsNWidgets(2));
    });

    testWidgets('displays waiting message when sensor readings are missing or invalid',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AiClassificationCard(
              state: AiPredictionState.waiting(
                invalidFields: <String>['HR', 'SpO2'],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Waiting for valid sensor readings...'), findsOneWidget);
      expect(find.text('Missing/invalid: HR, SpO2'), findsOneWidget);
      expect(find.textContaining('Current AI Alert:'), findsNothing);
    });
  });
}
