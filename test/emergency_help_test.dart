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
  group('EmergencyHelpEvaluator', () {
    test('detects NEED HELP when help_requested is true or help_status is NEED_HELP',
        () {
      expect(
        EmergencyHelpEvaluator.isHelpRequested(
          <String, dynamic>{'help_requested': true, 'help_status': 'NEED_HELP'},
          isOnline: true,
        ),
        isTrue,
      );
      expect(
        EmergencyHelpEvaluator.isHelpRequested(
          <String, dynamic>{'help_requested': true},
          isOnline: true,
        ),
        isTrue,
      );
      expect(
        EmergencyHelpEvaluator.isHelpRequested(
          <String, dynamic>{'help_status': 'NEED_HELP'},
          isOnline: true,
        ),
        isTrue,
      );
    });

    test('returns false for NORMAL, missing, or null fields', () {
      expect(
        EmergencyHelpEvaluator.isHelpRequested(
          <String, dynamic>{'help_requested': false, 'help_status': 'NORMAL'},
          isOnline: true,
        ),
        isFalse,
      );
      expect(
        EmergencyHelpEvaluator.isHelpRequested(
          <String, dynamic>{},
          isOnline: true,
        ),
        isFalse,
      );
      expect(
        EmergencyHelpEvaluator.isHelpRequested(
          <String, dynamic>{'help_requested': null, 'help_status': null},
          isOnline: true,
        ),
        isFalse,
      );
    });

    test('returns false when helmet is offline even if stale data had help_requested',
        () {
      expect(
        EmergencyHelpEvaluator.isHelpRequested(
          <String, dynamic>{'help_requested': true, 'help_status': 'NEED_HELP'},
          isOnline: false,
        ),
        isFalse,
      );
      expect(
        EmergencyHelpEvaluator.isHelpRequested(null, isOnline: false),
        isFalse,
      );
    });
  });

  group('EmergencyHelpSection & HomeTab live updates', () {
    HelmindLiveViewState buildState(Map<String, dynamic> data) {
      return HelmindLiveViewState(
        isLoading: false,
        isOnline: true,
        hasAlarm: false,
        helmetId: 'HELMET_001',
        ipAddress: '192.168.4.2',
        errorMessage: null,
        helmetData: data,
        helmetService: HelmetService(ipAddress: '192.168.4.2'),
        ai7State: const AiPredictionState.waiting(),
        ai5State: const AiPrediction5State.waiting(),
        history: HelmindSensorHistory(),
        revision: 1,
      );
    }

    testWidgets(
        'updates automatically between NO ACTIVE HELP REQUEST and NEED HELP in HomeTab',
        (WidgetTester tester) async {
      final Map<String, dynamic> normalPayload = <String, dynamic>{
        'device_id': 'HELMET_001',
        'status': 'online',
        'alarm': false,
        'mpu_ready': true,
        'env_temp': 30.0,
        'humidity': 50.0,
        'MQ135': 350,
        'acc_mag': 9.8,
        'gyro_mag': 10.0,
        'HR': 75,
        'SpO2': 98.0,
        'help_requested': false,
        'help_status': 'NORMAL',
      };

      await tester.pumpWidget(
        MaterialApp(
          theme: buildHelmindTheme(HelmindThemeMode.light),
          home: Scaffold(body: HomeTab(state: buildState(normalPayload))),
        ),
      );
      await tester.pump();

      expect(find.text('Emergency Help Request'), findsOneWidget);
      expect(find.text('NO ACTIVE HELP REQUEST'), findsOneWidget);
      expect(find.text('NEED HELP'), findsNothing);

      final Map<String, dynamic> helpPayload =
          Map<String, dynamic>.from(normalPayload)
            ..['help_requested'] = true
            ..['help_status'] = 'NEED_HELP';

      await tester.pumpWidget(
        MaterialApp(
          theme: buildHelmindTheme(HelmindThemeMode.light),
          home: Scaffold(body: HomeTab(state: buildState(helpPayload))),
        ),
      );
      await tester.pump();

      expect(find.text('NEED HELP'), findsOneWidget);
      expect(find.text('NO ACTIVE HELP REQUEST'), findsNothing);

      // Cancel help request -> returns to normal state immediately
      await tester.pumpWidget(
        MaterialApp(
          theme: buildHelmindTheme(HelmindThemeMode.light),
          home: Scaffold(body: HomeTab(state: buildState(normalPayload))),
        ),
      );
      await tester.pump();

      expect(find.text('NO ACTIVE HELP REQUEST'), findsOneWidget);
      expect(find.text('NEED HELP'), findsNothing);
    });
  });
}
