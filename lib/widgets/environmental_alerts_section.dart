import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Alert level derived strictly from environmental sensor thresholds.
enum EnvironmentalAlertLevel {
  normal,
  yellow,
  red,
  unavailable,
}

/// Evaluation result for a single environmental sensor alert card.
class EnvironmentalAlertStatus {
  final EnvironmentalAlertLevel level;
  final String label;

  const EnvironmentalAlertStatus({
    required this.level,
    required this.label,
  });

  Color color(HelmindPalette palette) {
    switch (level) {
      case EnvironmentalAlertLevel.normal:
        return palette.green;
      case EnvironmentalAlertLevel.yellow:
        return palette.yellow;
      case EnvironmentalAlertLevel.red:
        return palette.red;
      case EnvironmentalAlertLevel.unavailable:
        return palette.textMuted;
    }
  }
}

/// Independent threshold evaluator for humidity and DHT22 temperature.
class EnvironmentalAlertEvaluator {
  EnvironmentalAlertEvaluator._();

  static const List<String> humidityKeys = <String>['humidity'];
  static const List<String> temperatureKeys = <String>[
    'env_temp',
    'temperature',
  ];

  /// Reads a finite numeric value from [data] using [keys], returning `null`
  /// when missing, null, non-numeric, or non-finite.
  static double? readFiniteNumber(
    Map<String, dynamic>? data,
    List<String> keys,
  ) {
    if (data == null) return null;
    for (final String key in keys) {
      if (!data.containsKey(key)) continue;
      final dynamic raw = data[key];
      if (raw is num) {
        final double val = raw.toDouble();
        if (val.isFinite) return val;
      }
    }
    return null;
  }

  /// Evaluates humidity (%):
  /// - `< 70`: NORMAL
  /// - `70 <= h < 80`: YELLOW ALERT
  /// - `>= 80`: RED ALERT
  static EnvironmentalAlertStatus evaluateHumidity(double? humidity) {
    if (humidity == null || !humidity.isFinite) {
      return const EnvironmentalAlertStatus(
        level: EnvironmentalAlertLevel.unavailable,
        label: 'N/A',
      );
    }
    if (humidity >= 80.0) {
      return const EnvironmentalAlertStatus(
        level: EnvironmentalAlertLevel.red,
        label: 'RED ALERT',
      );
    }
    if (humidity >= 70.0) {
      return const EnvironmentalAlertStatus(
        level: EnvironmentalAlertLevel.yellow,
        label: 'YELLOW ALERT',
      );
    }
    return const EnvironmentalAlertStatus(
      level: EnvironmentalAlertLevel.normal,
      label: 'NORMAL',
    );
  }

  /// Evaluates DHT22 environmental temperature (°C):
  /// - `< 35`: NORMAL
  /// - `35 <= t < 40`: YELLOW ALERT
  /// - `>= 40`: RED ALERT
  static EnvironmentalAlertStatus evaluateTemperature(double? temperature) {
    if (temperature == null || !temperature.isFinite) {
      return const EnvironmentalAlertStatus(
        level: EnvironmentalAlertLevel.unavailable,
        label: 'N/A',
      );
    }
    if (temperature >= 40.0) {
      return const EnvironmentalAlertStatus(
        level: EnvironmentalAlertLevel.red,
        label: 'RED ALERT',
      );
    }
    if (temperature >= 35.0) {
      return const EnvironmentalAlertStatus(
        level: EnvironmentalAlertLevel.yellow,
        label: 'YELLOW ALERT',
      );
    }
    return const EnvironmentalAlertStatus(
      level: EnvironmentalAlertLevel.normal,
      label: 'NORMAL',
    );
  }
}

/// Independent "Environmental Alerts" section for the Device Details UI.
///
/// Computes Humidity Alert and Temperature Alert directly from ESP32 sensor
/// readings without using AI predictions or modifying existing AI/safety state.
class EnvironmentalAlertsSection extends StatelessWidget {
  final Map<String, dynamic>? data;

  const EnvironmentalAlertsSection({
    super.key,
    required this.data,
  });

  String _formatReading(double? value, int decimals, String unit) {
    if (value == null || !value.isFinite) return 'N/A';
    return '${value.toStringAsFixed(decimals)}$unit';
  }

  @override
  Widget build(BuildContext context) {
    final HelmindPalette? themePalette =
        Theme.of(context).extension<HelmindPalette>();
    final HelmindPalette palette = themePalette ?? HelmindPalette.dark;

    final double? humidity = EnvironmentalAlertEvaluator.readFiniteNumber(
      data,
      EnvironmentalAlertEvaluator.humidityKeys,
    );
    final double? temperature = EnvironmentalAlertEvaluator.readFiniteNumber(
      data,
      EnvironmentalAlertEvaluator.temperatureKeys,
    );

    final EnvironmentalAlertStatus humidityStatus =
        EnvironmentalAlertEvaluator.evaluateHumidity(humidity);
    final EnvironmentalAlertStatus temperatureStatus =
        EnvironmentalAlertEvaluator.evaluateTemperature(temperature);

    final String humidityReading = _formatReading(humidity, 0, '%');
    final String temperatureReading = _formatReading(temperature, 1, '°C');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                'Environmental Alerts',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                'Threshold Monitor',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: palette.textSecondary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _EnvironmentalAlertCard(
          sensorTitle: 'Humidity Alert',
          summaryText: humidityStatus.level ==
                  EnvironmentalAlertLevel.unavailable
              ? 'Humidity: N/A'
              : 'Humidity: $humidityReading — ${humidityStatus.label}',
          readingText: humidityReading,
          status: humidityStatus,
          icon: Icons.water_drop_rounded,
          palette: palette,
        ),
        const SizedBox(height: 10),
        _EnvironmentalAlertCard(
          sensorTitle: 'Environmental Temperature',
          summaryText: temperatureStatus.level ==
                  EnvironmentalAlertLevel.unavailable
              ? 'Temperature: N/A'
              : 'Temperature: $temperatureReading — ${temperatureStatus.label}',
          readingText: temperatureReading,
          status: temperatureStatus,
          icon: Icons.thermostat_rounded,
          palette: palette,
        ),
      ],
    );
  }
}

class _EnvironmentalAlertCard extends StatelessWidget {
  final String sensorTitle;
  final String summaryText;
  final String readingText;
  final EnvironmentalAlertStatus status;
  final IconData icon;
  final HelmindPalette palette;

  const _EnvironmentalAlertCard({
    required this.sensorTitle,
    required this.summaryText,
    required this.readingText,
    required this.status,
    required this.icon,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final Color statusColor = status.color(palette);
    final bool hasAlertBorder =
        status.level == EnvironmentalAlertLevel.yellow ||
            status.level == EnvironmentalAlertLevel.red;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surfaceWell,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasAlertBorder
              ? statusColor.withValues(alpha: 0.45)
              : palette.border,
        ),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: statusColor, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  sensorTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  summaryText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: status.level == EnvironmentalAlertLevel.unavailable
                        ? palette.textMuted
                        : palette.textSecondary,
                    fontFeatures: AppTextStyles.tabular,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                readingText,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: palette.textPrimary,
                  fontFeatures: AppTextStyles.tabular,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: statusColor.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      status.label,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                        color: statusColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
