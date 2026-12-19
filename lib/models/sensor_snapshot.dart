import 'package:flutter/material.dart';

/// Identifiers for the seven monitored Smart Helmet sensors.
enum HelmindSensorId {
  temperature,
  humidity,
  gas,
  acceleration,
  gyroscope,
  heartRate,
  spo2,
}

/// Static display and JSON-key specification for a helmet sensor.
class HelmindSensorSpec {
  final HelmindSensorId id;
  final String label;
  final String? sourceTag;
  final String unit;
  final int decimals;
  final List<String> jsonKeys;
  final IconData icon;
  final Color accentColor;

  const HelmindSensorSpec({
    required this.id,
    required this.label,
    this.sourceTag,
    required this.unit,
    required this.decimals,
    required this.jsonKeys,
    required this.icon,
    required this.accentColor,
  });

  /// Extracts the latest real finite numeric value from ESP32 [data], or `null`
  /// if missing/null/non-numeric/non-finite. Never fabricates a fallback zero.
  double? readValue(Map<String, dynamic>? data) {
    if (data == null) return null;
    for (final String key in jsonKeys) {
      if (!data.containsKey(key)) continue;
      final dynamic raw = data[key];
      if (raw is num) {
        final double val = raw.toDouble();
        if (val.isFinite) return val;
      }
    }
    return null;
  }

  String formatValue(Map<String, dynamic>? data) {
    final double? val = readValue(data);
    if (val == null) return '--';
    return val.toStringAsFixed(decimals);
  }
}

/// Canonical ordered list of the 7 essential helmet sensors.
const List<HelmindSensorSpec> helmindSensors = <HelmindSensorSpec>[
  HelmindSensorSpec(
    id: HelmindSensorId.temperature,
    label: 'Temperature',
    unit: '°C',
    decimals: 1,
    jsonKeys: <String>['env_temp', 'temperature'],
    icon: Icons.thermostat_rounded,
    accentColor: Color(0xFFF59E0B),
  ),
  HelmindSensorSpec(
    id: HelmindSensorId.humidity,
    label: 'Humidity',
    unit: '%',
    decimals: 0,
    jsonKeys: <String>['humidity'],
    icon: Icons.water_drop_rounded,
    accentColor: Color(0xFF0EA5E9),
  ),
  HelmindSensorSpec(
    id: HelmindSensorId.gas,
    label: 'Gas (MQ135)',
    unit: 'ADC',
    decimals: 0,
    jsonKeys: <String>['MQ135', 'gas_raw'],
    icon: Icons.air_rounded,
    accentColor: Color(0xFF10B981),
  ),
  HelmindSensorSpec(
    id: HelmindSensorId.acceleration,
    label: 'Acceleration',
    unit: 'm/s²',
    decimals: 2,
    jsonKeys: <String>['acc_mag', 'vibration'],
    icon: Icons.speed_rounded,
    accentColor: Color(0xFF8B5CF6),
  ),
  HelmindSensorSpec(
    id: HelmindSensorId.gyroscope,
    label: 'Gyroscope',
    unit: '°/s',
    decimals: 2,
    jsonKeys: <String>['gyro_mag', 'gyro_magnitude'],
    icon: Icons.screen_rotation_rounded,
    accentColor: Color(0xFF6366F1),
  ),
  HelmindSensorSpec(
    id: HelmindSensorId.heartRate,
    label: 'Heart Rate',
    sourceTag: 'MAX30102',
    unit: 'BPM',
    decimals: 0,
    jsonKeys: <String>['HR', 'heart_rate'],
    icon: Icons.favorite_rounded,
    accentColor: Color(0xFFEF4444),
  ),
  HelmindSensorSpec(
    id: HelmindSensorId.spo2,
    label: 'SpO2',
    sourceTag: 'MAX30102',
    unit: '%',
    decimals: 1,
    jsonKeys: <String>['SpO2', 'spo2'],
    icon: Icons.bloodtype_rounded,
    accentColor: Color(0xFF14B8A6),
  ),
];

/// Collects real per-sensor time series samples (never fabricating missing values).
class HelmindSensorHistory {
  static const int maxSamples = 60;
  static const Duration sampleInterval = Duration(seconds: 3);

  final Map<HelmindSensorId, List<double>> _series =
      <HelmindSensorId, List<double>>{
    for (final HelmindSensorSpec spec in helmindSensors) spec.id: <double>[],
  };

  DateTime? _lastSampleAt;

  List<double> seriesFor(HelmindSensorId id) {
    return List<double>.unmodifiable(_series[id] ?? const <double>[]);
  }

  /// Appends actual numeric readings from [data] at most once per [sampleInterval].
  bool recordIfDue(Map<String, dynamic> data, {DateTime? now}) {
    final DateTime timestamp = now ?? DateTime.now();
    if (_lastSampleAt != null &&
        timestamp.difference(_lastSampleAt!) < sampleInterval) {
      return false;
    }

    bool anyAdded = false;
    for (final HelmindSensorSpec spec in helmindSensors) {
      final double? value = spec.readValue(data);
      if (value != null) {
        final List<double> list = _series[spec.id]!;
        list.add(value);
        if (list.length > maxSamples) {
          list.removeAt(0);
        }
        anyAdded = true;
      }
    }

    if (anyAdded) {
      _lastSampleAt = timestamp;
    }
    return anyAdded;
  }

  void clear() {
    for (final List<double> list in _series.values) {
      list.clear();
    }
    _lastSampleAt = null;
  }
}
