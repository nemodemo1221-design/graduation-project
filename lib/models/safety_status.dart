import 'package:flutter/material.dart';

import '../services/ai_prediction_service.dart';
import '../services/ai_prediction_service_5.dart';
import '../theme/app_theme.dart';

enum HelmetAlertLevel {
  scanning,
  offline,
  normal,
  warning,
  danger,
}

/// Real-data-only safety and alert summary derived from hardware flags and
/// both independent AI models.
class HelmindSafetySummary {
  final HelmetAlertLevel level;
  final String title;
  final String subtitle;
  final String badgeLabel;
  final List<String> activeReasons;

  const HelmindSafetySummary({
    required this.level,
    required this.title,
    required this.subtitle,
    required this.badgeLabel,
    required this.activeReasons,
  });

  Color color(HelmindPalette palette) {
    switch (level) {
      case HelmetAlertLevel.scanning:
        return palette.primaryAccent;
      case HelmetAlertLevel.offline:
        return palette.textMuted;
      case HelmetAlertLevel.normal:
        return palette.green;
      case HelmetAlertLevel.warning:
        return palette.yellow;
      case HelmetAlertLevel.danger:
        return palette.red;
    }
  }

  static HelmindSafetySummary evaluate({
    required bool isLoading,
    required bool isOnline,
    required bool hasAlarm,
    required Map<String, dynamic>? helmetData,
    required AiPredictionState ai7State,
    required AiPrediction5State ai5State,
  }) {
    if (isLoading && !isOnline) {
      return const HelmindSafetySummary(
        level: HelmetAlertLevel.scanning,
        title: 'Scanning Network',
        subtitle: 'Listening for Smart Helmet UDP 4211 announcements',
        badgeLabel: 'SCANNING',
        activeReasons: <String>[],
      );
    }

    if (!isOnline || helmetData == null) {
      return const HelmindSafetySummary(
        level: HelmetAlertLevel.offline,
        title: 'No Helmet Connected',
        subtitle: 'Waiting for ESP32 helmet telemetry on local Wi-Fi',
        badgeLabel: 'OFFLINE',
        activeReasons: <String>[],
      );
    }

    final String? label7 = ai7State.result?.predictedLabel.toLowerCase();
    final String? label5 = ai5State.result?.predictedLabel.toLowerCase();
    final bool mpuError =
        helmetData.containsKey('mpu_ready') && helmetData['mpu_ready'] == false;

    final List<String> dangerReasons = <String>[];
    final List<String> warningReasons = <String>[];

    if (hasAlarm) dangerReasons.add('Hardware Alarm Active');
    if (label7 == 'red') dangerReasons.add('7-Feature AI: RED');
    if (label5 == 'red') dangerReasons.add('5-Feature AI: RED');

    if (label7 == 'yellow') warningReasons.add('7-Feature AI: YELLOW');
    if (label5 == 'yellow') warningReasons.add('5-Feature AI: YELLOW');
    if (mpuError) warningReasons.add('MPU6050 Sensor Error');

    if (dangerReasons.isNotEmpty) {
      return HelmindSafetySummary(
        level: HelmetAlertLevel.danger,
        title: 'Danger Alert Active',
        subtitle: dangerReasons.join(' • '),
        badgeLabel: 'DANGER',
        activeReasons: <String>[...dangerReasons, ...warningReasons],
      );
    }

    if (warningReasons.isNotEmpty) {
      return HelmindSafetySummary(
        level: HelmetAlertLevel.warning,
        title: 'Warning Condition',
        subtitle: warningReasons.join(' • '),
        badgeLabel: 'WARNING',
        activeReasons: warningReasons,
      );
    }

    return const HelmindSafetySummary(
      level: HelmetAlertLevel.normal,
      title: 'All Systems Nominal',
      subtitle: 'Hardware telemetry and AI safety checks are normal',
      badgeLabel: 'NORMAL',
      activeReasons: <String>['No Active Alarm'],
    );
  }
}
