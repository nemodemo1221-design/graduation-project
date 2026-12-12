import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:graduation_project/helmet_service.dart';
import 'package:graduation_project/main.dart';

void main() {
  testWidgets('SmartHelmetApp renders dashboard shell and navigation',
      (WidgetTester tester) async {
    await tester.pumpWidget(const SmartHelmetApp());
    await tester.pump();

    expect(find.text('Smart Helmet'), findsOneWidget);
    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.text('Connected Helmets'), findsOneWidget);
    expect(find.text('Active Alerts'), findsOneWidget);
    expect(find.text('Workers Safe'), findsOneWidget);
    expect(find.text('Offline Helmets'), findsOneWidget);
    expect(find.text('Overview'), findsOneWidget);
    expect(find.text('Sensors'), findsOneWidget);
    expect(find.text('Vitals'), findsNWidgets(2));
    expect(find.text('Trends'), findsNWidgets(2));
    expect(find.text('Voice'), findsNWidgets(2));

    // Switch to Trends tab via bottom nav (last match) and verify gauges render.
    await tester.tap(find.text('Trends').last);
    await tester.pump();
    expect(find.text('Live Sensor Gauges'), findsOneWidget);

    // Switch to Voice tab and verify standby intercom view renders.
    await tester.tap(find.text('Voice').last);
    await tester.pump();
    expect(find.text('Telemetry Link & Hardware'), findsOneWidget);

    // Dispose widget tree and advance past HelmetService.discoverHelmets timeout.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('HelmetCard and HeartMonitorPanel display sensor telemetry',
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

    final List<Map<String, double>> history = <Map<String, double>>[
      {'temperature': 29.0, 'humidity': 47.0, 'gas_raw': 300, 'vibration': 0.1},
      {'temperature': 29.5, 'humidity': 48.0, 'gas_raw': 312, 'vibration': 0.14},
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: HelmetCard(
              helmetId: 'HELMET_001',
              data: sampleData,
              isOnline: true,
              service: service,
              sensorHistory: history,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('HELMET_001'), findsOneWidget);
    expect(find.text('29.50 °C'), findsOneWidget);
    expect(find.text('48.00 %'), findsOneWidget);
    expect(find.text('76'), findsOneWidget);
    expect(find.text('BPM'), findsOneWidget);
    expect(find.text('NO ACTIVE ALARM'), findsOneWidget);

    // Scroll to SensorHistoryChart and test segmented chart selector.
    await tester.ensureVisible(find.text('Temp'));
    await tester.pump();
    await tester.tap(find.text('Temp'));
    await tester.pump();
    expect(find.text('MIN'), findsOneWidget);
    expect(find.text('AVG'), findsOneWidget);
    expect(find.text('MAX'), findsOneWidget);
  });
}
