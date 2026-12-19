import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:graduation_project/helmet_service.dart';
import 'package:graduation_project/main.dart';
import 'package:graduation_project/models/live_view_state.dart';
import 'package:graduation_project/models/sensor_snapshot.dart';
import 'package:graduation_project/screens/analysis_tab.dart';
import 'package:graduation_project/screens/home_tab.dart';
import 'package:graduation_project/services/ai_prediction_service.dart';
import 'package:graduation_project/services/ai_prediction_service_5.dart';
import 'package:graduation_project/theme/app_theme.dart';
import 'package:graduation_project/theme/theme_controller.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('HELMIND renders rich 3-tab shell and persists theme choice',
      (WidgetTester tester) async {
    final HelmindThemeController controller = HelmindThemeController();
    await controller.load();

    await tester.pumpWidget(SmartHelmetApp(themeController: controller));
    await tester.pump();

    expect(find.text('HELMIND'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Theme'), findsOneWidget);
    expect(find.text('Analysis'), findsOneWidget);

    // Rich Home dashboard sections
    expect(find.text('Safety Overview'), findsOneWidget);
    expect(find.text('Connected Helmets'), findsOneWidget);
    expect(find.text('Active Alerts'), findsOneWidget);
    expect(find.text('Workers Safe'), findsOneWidget);
    expect(find.text('Offline Helmets'), findsOneWidget);
    expect(find.text('Available Helmets'), findsOneWidget);

    // Switch to Theme tab and select AI Theme
    await tester.tap(find.text('Theme'));
    await tester.pumpAndSettle();
    expect(find.text('Light Theme'), findsOneWidget);
    expect(find.text('Dark Theme'), findsOneWidget);
    expect(find.text('AI Theme'), findsOneWidget);

    await tester.tap(find.text('AI Theme'));
    await tester.pumpAndSettle();
    expect(controller.mode, HelmindThemeMode.ai);

    // Verify persistence across a fresh controller
    final HelmindThemeController reloaded = HelmindThemeController();
    await reloaded.load();
    expect(reloaded.mode, HelmindThemeMode.ai);

    // Switch to Analysis tab
    await tester.tap(find.text('Analysis'));
    await tester.pumpAndSettle();
    expect(find.text('Available Helmets'), findsOneWidget);

    // Dispose widget tree and advance past HelmetService.discoverHelmets timeout.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets(
      'HomeTab displays expandable helmet card inline downwards (no BottomSheet) with 7 sensors and dual AI',
      (WidgetTester tester) async {
    final HelmindSensorHistory history = HelmindSensorHistory();
    final Map<String, dynamic> liveData = <String, dynamic>{
      'device_id': 'HELMET_001',
      'status': 'online',
      'alarm': false,
      'mpu_ready': true,
      'env_temp': 31.4,
      'humidity': 52.0,
      'MQ135': 410,
      'acc_mag': 9.81,
      'gyro_mag': 12.34,
      'HR': 78,
      'SpO2': 98.2,
    };

    final HelmindLiveViewState state = HelmindLiveViewState(
      isLoading: false,
      isOnline: true,
      hasAlarm: false,
      helmetId: 'HELMET_001',
      ipAddress: '192.168.4.2',
      errorMessage: null,
      helmetData: liveData,
      helmetService: HelmetService(ipAddress: '192.168.4.2'),
      ai7State: AiPredictionState.predicted(
        AiPredictionResult(
          labels: const <String>['green', 'red', 'yellow'],
          probabilities: const <String, double>{
            'green': 0.20,
            'red': 0.15,
            'yellow': 0.65,
          },
          percentages: const <String, double>{
            'green': 20.0,
            'red': 15.0,
            'yellow': 65.0,
          },
          predictedLabel: 'yellow',
          highestProbability: 0.65,
          timestamp: DateTime.utc(2026, 12, 12),
        ),
      ),
      ai5State: const AiPrediction5State.waiting(),
      history: history,
      revision: 1,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildHelmindTheme(HelmindThemeMode.light),
        home: Scaffold(body: HomeTab(state: state)),
      ),
    );
    await tester.pump();

    // Rich Safety Overview & Alert Status (Warning because 5-feature AI is YELLOW)
    expect(find.text('Safety Overview'), findsOneWidget);
    expect(find.text('Warning Condition'), findsOneWidget);
    expect(find.text('WARNING'), findsNWidgets(2)); // Hero + Helmet badge

    // Verify 7 single sensor cards and both AI models inside expanded section
    await tester.scrollUntilVisible(find.text('SpO2 (MAX30102)'), 250);
    expect(find.text('Temperature'), findsOneWidget);
    expect(find.text('31.4'), findsOneWidget);
    expect(find.text('Humidity'), findsOneWidget);
    expect(find.text('52'), findsOneWidget);
    expect(find.text('Gas (MQ135)'), findsOneWidget);
    expect(find.text('410'), findsOneWidget);
    expect(find.text('Acceleration'), findsOneWidget);
    expect(find.text('9.81'), findsOneWidget);
    expect(find.text('Gyroscope'), findsOneWidget);
    expect(find.text('12.34'), findsOneWidget);
    expect(find.text('Heart Rate (MAX30102)'), findsOneWidget);
    expect(find.text('78'), findsOneWidget);
    expect(find.text('SpO2 (MAX30102)'), findsOneWidget);
    expect(find.text('98.2'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('7-Feature AI Model'), 250);
    expect(find.text('7-Feature AI Model'), findsOneWidget);
    expect(find.text('5-Feature AI Model'), findsNothing);
    expect(find.byType(BottomSheet), findsNothing);

    // Scroll back up to helmet dropdown and verify collapse/re-expand downwards
    await tester.ensureVisible(find.byKey(const Key('home_helmet_dropdown')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const Key('home_helmet_dropdown')));
    await tester.pump(const Duration(milliseconds: 300));

    // Collapsed: Sensor Dashboard hidden
    expect(find.text('Sensor Dashboard').hitTestable(), findsNothing);

    // Tap dropdown again: expands downwards
    await tester.tap(find.byKey(const Key('home_helmet_dropdown')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Sensor Dashboard'), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets(
      'AnalysisTab expands helmet details inline downwards (no BottomSheet) with 7 charts and dual AI',
      (WidgetTester tester) async {
    final HelmindSensorHistory history = HelmindSensorHistory();
    final Map<String, dynamic> sample1 = <String, dynamic>{
      'device_id': 'HELMET_001',
      'status': 'online',
      'alarm': false,
      'env_temp': 30.0,
      'humidity': 48.0,
      'MQ135': 320,
      'acc_mag': 9.8,
      'gyro_mag': 10.5,
      'HR': 74,
      'SpO2': 98.0,
    };
    final Map<String, dynamic> sample2 = <String, dynamic>{
      'device_id': 'HELMET_001',
      'status': 'online',
      'alarm': false,
      'env_temp': 31.2,
      'humidity': 50.0,
      'MQ135': 340,
      'acc_mag': 10.1,
      'gyro_mag': 14.0,
      'HR': 78,
      'SpO2': 97.8,
    };
    history.recordIfDue(sample1, now: DateTime.utc(2026, 12, 12, 10, 0, 0));
    history.recordIfDue(sample2, now: DateTime.utc(2026, 12, 12, 10, 0, 4));

    final ValueNotifier<HelmindLiveViewState> liveNotifier =
        ValueNotifier<HelmindLiveViewState>(
      HelmindLiveViewState(
        isLoading: false,
        isOnline: true,
        hasAlarm: false,
        helmetId: 'HELMET_001',
        ipAddress: '192.168.4.2',
        errorMessage: null,
        helmetData: sample2,
        helmetService: HelmetService(ipAddress: '192.168.4.2'),
        ai7State: AiPredictionState.predicted(
          AiPredictionResult(
            labels: const <String>['green', 'red', 'yellow'],
            probabilities: const <String, double>{
              'green': 0.88,
              'red': 0.04,
              'yellow': 0.08,
            },
            percentages: const <String, double>{
              'green': 88.0,
              'red': 4.0,
              'yellow': 8.0,
            },
            predictedLabel: 'green',
            highestProbability: 0.88,
            timestamp: DateTime.utc(2026, 12, 12),
          ),
        ),
        ai5State: AiPrediction5State.ready(
          AiPrediction5Result(
            labels: const <String>['green', 'red', 'yellow'],
            probabilities: const <String, double>{
              'green': 0.82,
              'red': 0.05,
              'yellow': 0.13,
            },
            percentages: const <String, double>{
              'green': 82.0,
              'red': 5.0,
              'yellow': 13.0,
            },
            predictedLabel: 'green',
            highestProbability: 0.82,
            timestamp: DateTime.utc(2026, 12, 12),
          ),
        ),
        history: history,
        revision: 2,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildHelmindTheme(HelmindThemeMode.dark),
        home: Scaffold(body: AnalysisTab(liveState: liveNotifier)),
      ),
    );
    await tester.pump();

    expect(find.text('HELMET_001'), findsOneWidget);
    // Tap inline dropdown arrow to expand downwards (NO BottomSheet!)
    await tester.tap(find.byKey(const Key('analysis_helmet_dropdown')));
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Detailed AI Analysis'), findsOneWidget);
    expect(find.text('7-Feature AI Model'), findsOneWidget);
    expect(find.text('5-Feature AI Model'), findsNothing);

    await tester.scrollUntilVisible(find.text('Detailed Sensor Analysis'), 250);
    expect(find.text('Detailed Sensor Analysis'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('SpO2 (MAX30102)'), 300);
    expect(find.text('SpO2 (MAX30102)'), findsOneWidget);

    liveNotifier.dispose();
  });
}
