import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graduation_project/helmet_service.dart';
import 'package:graduation_project/main.dart';
import 'package:graduation_project/services/ai_prediction_service.dart';
import 'package:graduation_project/services/esp32_ai_mapper.dart';
import 'package:graduation_project/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const Map<String, dynamic> baseOnlinePayload = <String, dynamic>{
    'device_id': 'HELMET_001',
    'status': 'online',
    'alarm': false,
    'mpu_ready': true,
    'env_temp': 33.7,
    'humidity': 50.1,
    'MQ135': 445,
    'acc_mag': 10.68,
    'gyro_mag': 94.49,
    'HR': 96,
    'SpO2': 94.1,
    'ai_ready': true,
    'ai_valid': true,
    'ai_class': 0,
    'ai_green': 0.925,
    'ai_red': 0.021,
    'ai_yellow': 0.054,
    'ai_inference_us': 412,
  };

  group('Esp32AiMapper', () {
    test('maps valid ESP32 JSON for ai_class 0 (GREEN), 1 (RED), and 2 (YELLOW)',
        () {
      final AiPredictionState greenState =
          Esp32AiMapper.mapToPredictionState(baseOnlinePayload);
      expect(greenState.status, AiPredictionStatus.predicted);
      expect(greenState.result, isNotNull);
      expect(greenState.result!.predictedLabel, 'green');
      expect(greenState.result!.predictedLabelUpper, 'GREEN');
      expect(greenState.result!.percentageFor('green'), closeTo(92.5, 1e-6));
      expect(greenState.result!.percentageFor('red'), closeTo(2.1, 1e-6));
      expect(greenState.result!.percentageFor('yellow'), closeTo(5.4, 1e-6));
      expect(greenState.result!.highestPercentage, closeTo(92.5, 1e-6));
      expect(greenState.result!.inferenceTimeUs, 412);

      final Map<String, dynamic> redPayload =
          Map<String, dynamic>.from(baseOnlinePayload)
            ..['ai_class'] = 1
            ..['ai_green'] = 0.05
            ..['ai_red'] = 0.85
            ..['ai_yellow'] = 0.10
            ..['ai_inference_us'] = 389;
      final AiPredictionState redState =
          Esp32AiMapper.mapToPredictionState(redPayload);
      expect(redState.status, AiPredictionStatus.predicted);
      expect(redState.result!.predictedLabelUpper, 'RED');
      expect(redState.result!.percentageFor('red'), closeTo(85.0, 1e-6));
      expect(redState.result!.inferenceTimeUs, 389);

      final Map<String, dynamic> yellowPayload =
          Map<String, dynamic>.from(baseOnlinePayload)
            ..['ai_class'] = 2
            ..['ai_green'] = 0.14
            ..['ai_red'] = 0.215
            ..['ai_yellow'] = 0.645
            ..['ai_inference_us'] = 405;
      final AiPredictionState yellowState =
          Esp32AiMapper.mapToPredictionState(yellowPayload);
      expect(yellowState.status, AiPredictionStatus.predicted);
      expect(yellowState.result!.predictedLabelUpper, 'YELLOW');
      expect(yellowState.result!.percentageFor('yellow'), closeTo(64.5, 1e-6));
      expect(yellowState.result!.inferenceTimeUs, 405);
    });

    test('returns initializing state when ai_ready is false', () {
      final Map<String, dynamic> notReadyPayload =
          Map<String, dynamic>.from(baseOnlinePayload)..['ai_ready'] = false;
      final AiPredictionState state =
          Esp32AiMapper.mapToPredictionState(notReadyPayload);
      expect(state.status, AiPredictionStatus.initializing);
      expect(state.result, isNull);
    });

    test('returns waiting state without stale result when ai_valid is false',
        () {
      final Map<String, dynamic> invalidPayload =
          Map<String, dynamic>.from(baseOnlinePayload)..['ai_valid'] = false;
      final AiPredictionState state =
          Esp32AiMapper.mapToPredictionState(invalidPayload);
      expect(state.status, AiPredictionStatus.waitingForValidData);
      expect(state.result, isNull);
    });

    test('returns waiting state when connection is offline or payload is null',
        () {
      expect(
        Esp32AiMapper.mapToPredictionState(null).status,
        AiPredictionStatus.waitingForValidData,
      );

      final Map<String, dynamic> offlinePayload =
          Map<String, dynamic>.from(baseOnlinePayload)
            ..['status'] = 'offline';
      final AiPredictionState offlineState =
          Esp32AiMapper.mapToPredictionState(offlinePayload);
      expect(offlineState.status, AiPredictionStatus.waitingForValidData);
      expect(offlineState.result, isNull);
    });

    test('rejects missing, null, out-of-range, NaN, and non-numeric AI fields',
        () {
      final List<Map<String, dynamic>> badPayloads = <Map<String, dynamic>>[
        Map<String, dynamic>.from(baseOnlinePayload)..remove('ai_ready'),
        Map<String, dynamic>.from(baseOnlinePayload)..['ai_valid'] = 'true',
        Map<String, dynamic>.from(baseOnlinePayload)..['ai_class'] = 3,
        Map<String, dynamic>.from(baseOnlinePayload)..['ai_class'] = -1,
        Map<String, dynamic>.from(baseOnlinePayload)..['ai_class'] = 1.5,
        Map<String, dynamic>.from(baseOnlinePayload)..['ai_green'] = null,
        Map<String, dynamic>.from(baseOnlinePayload)..['ai_red'] = double.nan,
        Map<String, dynamic>.from(baseOnlinePayload)
          ..['ai_yellow'] = double.infinity,
        Map<String, dynamic>.from(baseOnlinePayload)..['ai_green'] = -0.5,
        Map<String, dynamic>.from(baseOnlinePayload)..['ai_red'] = 101.5,
      ];

      for (final Map<String, dynamic> bad in badPayloads) {
        final AiPredictionState state =
            Esp32AiMapper.mapToPredictionState(bad);
        expect(
          state.status,
          AiPredictionStatus.waitingForValidData,
          reason: 'Failed for payload: $bad',
        );
        expect(state.result, isNull);
        expect(state.invalidFields, isNotEmpty);
      }
    });
  });

  group('AiClassificationCard, HelmindAi7Card & HelmetCard UI', () {
    testWidgets(
        'displays all three probabilities, inference time, and Current AI Alert and updates automatically',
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

      final AiPredictionState initialState =
          Esp32AiMapper.mapToPredictionState(<String, dynamic>{
        'status': 'online',
        'ai_ready': true,
        'ai_valid': true,
        'ai_class': 0,
        'ai_green': 0.925,
        'ai_red': 0.021,
        'ai_yellow': 0.054,
        'ai_inference_us': 412,
      });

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
      expect(find.text('92.5%'), findsNWidgets(2));
      expect(find.text('2.1%'), findsOneWidget);
      expect(find.text('5.4%'), findsOneWidget);
      expect(find.text('Inference time: 412 µs'), findsOneWidget);

      final AiPredictionState updatedState =
          Esp32AiMapper.mapToPredictionState(<String, dynamic>{
        'status': 'online',
        'ai_ready': true,
        'ai_valid': true,
        'ai_class': 2,
        'ai_green': 0.140,
        'ai_red': 0.215,
        'ai_yellow': 0.645,
        'ai_inference_us': 398,
      });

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
      expect(find.text('Inference time: 398 µs'), findsOneWidget);
    });

    testWidgets(
        'HelmindAi7Card displays ESP32 prediction and inference time cleanly',
        (WidgetTester tester) async {
      final AiPredictionState state =
          Esp32AiMapper.mapToPredictionState(baseOnlinePayload);

      await tester.pumpWidget(
        MaterialApp(
          theme: buildHelmindTheme(HelmindThemeMode.light),
          home: Scaffold(
            body: HelmindAi7Card(state: state),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('7-Feature AI Model'), findsOneWidget);
      expect(find.text('Class: GREEN'), findsOneWidget);
      expect(find.text('Inference time: 412 µs'), findsOneWidget);
    });

    testWidgets(
        'displays waiting message when ESP32 prediction is invalid or fields missing',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AiClassificationCard(
              state: AiPredictionState.waiting(
                invalidFields: <String>['ai_class', 'ai_green'],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Waiting for valid sensor readings...'), findsOneWidget);
      expect(find.text('Missing/invalid: ai_class, ai_green'), findsOneWidget);
      expect(find.textContaining('Current AI Alert:'), findsNothing);
    });
  });
}
