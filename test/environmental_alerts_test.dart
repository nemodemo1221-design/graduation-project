import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graduation_project/helmet_service.dart';
import 'package:graduation_project/main.dart';
import 'package:graduation_project/models/live_view_state.dart';
import 'package:graduation_project/models/sensor_snapshot.dart';
import 'package:graduation_project/screens/home_tab.dart';
import 'package:graduation_project/services/ai_prediction_service.dart';
import 'package:graduation_project/services/ai_prediction_service_5.dart';
import 'package:graduation_project/theme/app_theme.dart';

void main() {
  group('EnvironmentalAlertEvaluator', () {
    test('evaluates humidity thresholds (<70 NORMAL, 70..<80 YELLOW, >=80 RED)',
        () {
      expect(
        EnvironmentalAlertEvaluator.evaluateHumidity(45.0).level,
        EnvironmentalAlertLevel.normal,
      );
      expect(
        EnvironmentalAlertEvaluator.evaluateHumidity(69.9).label,
        'NORMAL',
      );
      expect(
        EnvironmentalAlertEvaluator.evaluateHumidity(70.0).level,
        EnvironmentalAlertLevel.yellow,
      );
      expect(
        EnvironmentalAlertEvaluator.evaluateHumidity(75.0).label,
        'YELLOW ALERT',
      );
      expect(
        EnvironmentalAlertEvaluator.evaluateHumidity(79.9).level,
        EnvironmentalAlertLevel.yellow,
      );
      expect(
        EnvironmentalAlertEvaluator.evaluateHumidity(80.0).level,
        EnvironmentalAlertLevel.red,
      );
      expect(
        EnvironmentalAlertEvaluator.evaluateHumidity(84.0).label,
        'RED ALERT',
      );
    });

    test(
        'evaluates temperature thresholds (<35 NORMAL, 35..<40 YELLOW, >=40 RED)',
        () {
      expect(
        EnvironmentalAlertEvaluator.evaluateTemperature(28.5).level,
        EnvironmentalAlertLevel.normal,
      );
      expect(
        EnvironmentalAlertEvaluator.evaluateTemperature(34.9).label,
        'NORMAL',
      );
      expect(
        EnvironmentalAlertEvaluator.evaluateTemperature(35.0).level,
        EnvironmentalAlertLevel.yellow,
      );
      expect(
        EnvironmentalAlertEvaluator.evaluateTemperature(37.0).label,
        'YELLOW ALERT',
      );
      expect(
        EnvironmentalAlertEvaluator.evaluateTemperature(39.9).level,
        EnvironmentalAlertLevel.yellow,
      );
      expect(
        EnvironmentalAlertEvaluator.evaluateTemperature(40.0).level,
        EnvironmentalAlertLevel.red,
      );
      expect(
        EnvironmentalAlertEvaluator.evaluateTemperature(41.0).label,
        'RED ALERT',
      );
    });

    test('handles missing, null, NaN, and non-numeric values safely as N/A',
        () {
      expect(
        EnvironmentalAlertEvaluator.evaluateHumidity(null).label,
        'N/A',
      );
      expect(
        EnvironmentalAlertEvaluator.evaluateHumidity(double.nan).level,
        EnvironmentalAlertLevel.unavailable,
      );
      expect(
        EnvironmentalAlertEvaluator.evaluateTemperature(null).label,
        'N/A',
      );
      expect(
        EnvironmentalAlertEvaluator.evaluateTemperature(double.infinity).level,
        EnvironmentalAlertLevel.unavailable,
      );
      expect(
        EnvironmentalAlertEvaluator.readFiniteNumber(
          <String, dynamic>{'humidity': '75', 'env_temp': double.nan},
          EnvironmentalAlertEvaluator.humidityKeys,
        ),
        isNull,
      );
      expect(
        EnvironmentalAlertEvaluator.readFiniteNumber(
          <String, dynamic>{'env_temp': double.nan},
          EnvironmentalAlertEvaluator.temperatureKeys,
        ),
        isNull,
      );
      expect(
        EnvironmentalAlertEvaluator.readFiniteNumber(
          <String, dynamic>{'temperature': 36.2},
          EnvironmentalAlertEvaluator.temperatureKeys,
        ),
        36.2,
      );
    });
  });

  group('EnvironmentalAlertsSection widget', () {
    testWidgets('displays YELLOW ALERT and RED ALERT cards independently',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildHelmindTheme(HelmindThemeMode.light),
          home: const Scaffold(
            body: EnvironmentalAlertsSection(
              data: <String, dynamic>{
                'humidity': 75,
                'env_temp': 41.0,
              },
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Environmental Alerts'), findsOneWidget);
      expect(find.text('Humidity Alert'), findsOneWidget);
      expect(find.text('Environmental Temperature'), findsOneWidget);
      expect(find.text('Humidity: 75% — YELLOW ALERT'), findsOneWidget);
      expect(find.text('Temperature: 41.0°C — RED ALERT'), findsOneWidget);
      expect(find.text('YELLOW ALERT'), findsOneWidget);
      expect(find.text('RED ALERT'), findsOneWidget);
    });

    testWidgets('displays N/A when sensor readings are missing or invalid',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildHelmindTheme(HelmindThemeMode.dark),
          home: const Scaffold(
            body: EnvironmentalAlertsSection(
              data: <String, dynamic>{
                'humidity': null,
                'env_temp': 'bad',
              },
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Humidity: N/A'), findsOneWidget);
      expect(find.text('Temperature: N/A'), findsOneWidget);
      expect(find.text('N/A'), findsNWidgets(4));
      expect(find.text('NORMAL'), findsNothing);
      expect(find.text('YELLOW ALERT'), findsNothing);
      expect(find.text('RED ALERT'), findsNothing);
    });

    testWidgets(
        'renders inside HomeTab Device Details without affecting AI state',
        (WidgetTester tester) async {
      final HelmindLiveViewState state = HelmindLiveViewState(
        isLoading: false,
        isOnline: true,
        hasAlarm: false,
        helmetId: 'HELMET_001',
        ipAddress: '192.168.4.2',
        errorMessage: null,
        helmetData: const <String, dynamic>{
          'device_id': 'HELMET_001',
          'status': 'online',
          'alarm': false,
          'mpu_ready': true,
          'env_temp': 37.0,
          'humidity': 84.0,
          'MQ135': 400,
          'acc_mag': 9.8,
          'gyro_mag': 10.0,
          'HR': 75,
          'SpO2': 98.0,
        },
        helmetService: HelmetService(ipAddress: '192.168.4.2'),
        ai7State: AiPredictionState.predicted(
          AiPredictionResult(
            labels: const <String>['green', 'red', 'yellow'],
            probabilities: const <String, double>{
              'green': 0.90,
              'red': 0.05,
              'yellow': 0.05,
            },
            percentages: const <String, double>{
              'green': 90.0,
              'red': 5.0,
              'yellow': 5.0,
            },
            predictedLabel: 'green',
            highestProbability: 0.90,
            timestamp: DateTime.utc(2026, 12, 19),
          ),
        ),
        ai5State: const AiPrediction5State.waiting(),
        history: HelmindSensorHistory(),
        revision: 1,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: buildHelmindTheme(HelmindThemeMode.ai),
          home: Scaffold(body: HomeTab(state: state)),
        ),
      );
      await tester.pump();

      // AI remains GREEN / All Systems Nominal, completely independent.
      expect(find.text('All Systems Nominal'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('Environmental Alerts'), 250);
      expect(find.text('Environmental Alerts'), findsOneWidget);
      expect(find.text('Humidity: 84% — RED ALERT'), findsOneWidget);
      expect(find.text('Temperature: 37.0°C — YELLOW ALERT'), findsOneWidget);
    });
  });
}
