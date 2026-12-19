import 'package:flutter/material.dart';

import '../helmet_service.dart';
import '../services/ai_prediction_service.dart';
import '../services/ai_prediction_service_5.dart';
import '../theme/app_theme.dart';
import 'ai_classification_card.dart';
import 'charts.dart';
import 'emergency_help_section.dart';
import 'environmental_alerts_section.dart';
import 'telemetry_cards.dart';
import 'voice_panel.dart';

/// Preserved public [HelmetCard] widget with dark telemetry expansion layout.
class HelmetCard extends StatelessWidget {
  final String helmetId;
  final Map<String, dynamic> data;
  final bool isOnline;
  final HelmetService service;
  final List<Map<String, double>> sensorHistory;
  final AiPredictionState aiState;
  final AiPrediction5State ai5State;

  const HelmetCard({
    super.key,
    required this.helmetId,
    required this.data,
    required this.isOnline,
    required this.service,
    required this.sensorHistory,
    this.aiState = const AiPredictionState.waiting(),
    this.ai5State = const AiPrediction5State.waiting(),
  });

  String formatValue(String key, {int decimals = 2}) {
    final dynamic value = data[key];

    if (value is num) {
      return value.toStringAsFixed(decimals);
    }

    return '--';
  }

  @override
  Widget build(BuildContext context) {
    final bool alarm = data['alarm'] == true;
    final bool mpuReady = data['mpu_ready'] == true;
    final Color statusColor = isOnline
        ? (alarm ? AppColors.crimson : AppColors.mint)
        : AppColors.slate;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: AppDecorations.card(
        radius: 22,
        borderColor: alarm
            ? AppColors.crimson.withValues(alpha: 0.40)
            : AppColors.borderSubtle,
      ),
      child: Theme(
        data: Theme.of(context).copyWith(
          dividerColor: Colors.transparent,
          splashColor: Colors.white.withValues(alpha: 0.04),
          highlightColor: Colors.transparent,
        ),
        child: ExpansionTile(
          initiallyExpanded: true,
          tilePadding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 10,
          ),
          childrenPadding: const EdgeInsets.fromLTRB(
            18,
            0,
            18,
            18,
          ),
          iconColor: AppColors.textSecondary,
          collapsedIconColor: AppColors.textSecondary,
          leading: TintedIconBadge(
            icon: Icons.health_and_safety_rounded,
            color: statusColor,
            size: 44,
            iconSize: 23,
            radius: 14,
          ),
          title: Text(
            helmetId.isNotEmpty ? helmetId : 'Smart Helmet',
            style: AppTextStyles.sectionTitle.copyWith(fontSize: 16),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Smart Helmet Device • ${service.ipAddress}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.micro.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                StatusPill(
                  label: isOnline ? 'ONLINE' : 'OFFLINE',
                  color: isOnline ? AppColors.mint : AppColors.crimson,
                  animateDot: isOnline,
                ),
              ],
            ),
          ),
          children: <Widget>[
            VoiceMessagePanel(service: service, isOnline: isOnline),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Divider(),
            ),
            const SizedBox(height: 6),
            EmergencyHelpSection(data: data, isOnline: isOnline),
            const SizedBox(height: 12),
            AiClassificationCard(state: aiState),
            const SizedBox(height: 16),
            EnvironmentalAlertsSection(data: data),
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                const Text(
                  'Sensor Readings',
                  style: AppTextStyles.sectionTitle,
                ),
                const Spacer(),
                Text(
                  'Live telemetry',
                  style: AppTextStyles.micro.copyWith(color: AppColors.mint),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  child: SensorTile(
                    title: 'Temperature',
                    value: '${formatValue('temperature')} °C',
                    icon: Icons.thermostat_rounded,
                    color: AppColors.amber,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SensorTile(
                    title: 'Humidity',
                    value: '${formatValue('humidity')} %',
                    icon: Icons.water_drop_rounded,
                    color: AppColors.cyan,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: SensorTile(
                    title: 'Gas Raw',
                    value: formatValue('gas_raw', decimals: 0),
                    icon: Icons.air_rounded,
                    color: AppColors.mint,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SensorTile(
                    title: 'Vibration',
                    value: formatValue('vibration'),
                    icon: Icons.vibration_rounded,
                    color: AppColors.violet,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: SensorTile(
                    title: 'Gyro Magnitude',
                    value: formatValue('gyro_magnitude'),
                    icon: Icons.screen_rotation_rounded,
                    color: AppColors.slate,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SensorTile(
                    title: 'MPU6050',
                    value: mpuReady ? 'READY' : 'ERROR',
                    icon: Icons.memory_rounded,
                    color: mpuReady ? AppColors.mint : AppColors.crimson,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            HeartMonitorPanel(data: data),
            const SizedBox(height: 14),
            SensorHistoryChart(history: sensorHistory),
            const SizedBox(height: 16),
            AlarmBannerCard(alarm: alarm),
          ],
        ),
      ),
    );
  }
}

/// Reusable alarm status banner preserving the exact ALARM ACTIVE / NO ACTIVE ALARM state.
class AlarmBannerCard extends StatelessWidget {
  final bool alarm;

  const AlarmBannerCard({super.key, required this.alarm});

  @override
  Widget build(BuildContext context) {
    final Color color = alarm ? AppColors.crimson : AppColors.mint;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: AppDecorations.card(
        radius: 16,
        borderColor: color.withValues(alpha: 0.38),
        gradientColors: <Color>[
          color.withValues(alpha: 0.16),
          const Color(0xFF0E131B),
        ],
      ),
      child: Row(
        children: <Widget>[
          TintedIconBadge(
            icon: alarm
                ? Icons.warning_amber_rounded
                : Icons.check_circle_outline_rounded,
            color: color,
            size: 38,
            iconSize: 21,
            radius: 11,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  alarm ? 'ALARM ACTIVE' : 'NO ACTIVE ALARM',
                  style: AppTextStyles.badge.copyWith(
                    color: color,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  alarm
                      ? 'Threshold alert triggered on helmet unit'
                      : 'All monitored safety parameters nominal',
                  style: AppTextStyles.micro,
                ),
              ],
            ),
          ),
          PulseDot(color: color, size: 8, animate: alarm),
        ],
      ),
    );
  }
}
