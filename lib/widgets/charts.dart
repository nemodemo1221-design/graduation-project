import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'telemetry_cards.dart';

/// Preserved public widget [HeartMonitorPanel] with dark medical ECG oscilloscope styling.
class HeartMonitorPanel extends StatefulWidget {
  final Map<String, dynamic> data;

  const HeartMonitorPanel({super.key, required this.data});

  @override
  State<HeartMonitorPanel> createState() => _HeartMonitorPanelState();
}

class _HeartMonitorPanelState extends State<HeartMonitorPanel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _beatController;

  @override
  void initState() {
    super.initState();
    _beatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _beatController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dynamic bpm = widget.data['heart_rate'];
    final dynamic samplesRaw = widget.data['ecg_samples'];
    final List<double> samples = samplesRaw is List
        ? samplesRaw.whereType<num>().map((e) => e.toDouble()).toList()
        : <double>[];
    final String bpmText =
        bpm is num && bpm > 0 ? bpm.toStringAsFixed(0) : '--';
    final bool hasBpm = bpm is num && bpm > 0;
    final bool hasSignal = samples.length >= 2;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: AppDecorations.card(
        radius: 20,
        borderColor: hasSignal
            ? AppColors.crimson.withValues(alpha: 0.28)
            : AppColors.borderSubtle,
        gradientColors: const <Color>[
          Color(0xFF19131B),
          Color(0xFF0E131B),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              AnimatedBuilder(
                animation: _beatController,
                builder: (context, child) {
                  final double scale =
                      hasBpm ? 0.94 + (_beatController.value * 0.14) : 1.0;
                  return Transform.scale(
                    scale: scale,
                    child: TintedIconBadge(
                      icon: Icons.favorite_rounded,
                      color: AppColors.crimson,
                      size: 36,
                      iconSize: 19,
                      radius: 11,
                    ),
                  );
                },
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Heart Monitor', style: AppTextStyles.cardTitle),
                    SizedBox(height: 2),
                    Text(
                      '250 Hz ESP32 ECG Stream',
                      style: AppTextStyles.micro,
                    ),
                  ],
                ),
              ),
              StatusPill(
                label: samples.isEmpty ? 'WAITING' : 'ECG LIVE',
                color: samples.isEmpty ? AppColors.slate : AppColors.mint,
                animateDot: samples.isNotEmpty,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(bpmText, style: AppTextStyles.metricHero),
              const Padding(
                padding: EdgeInsets.only(bottom: 5, left: 8),
                child: Text(
                  'BPM',
                  style: TextStyle(
                    color: AppColors.crimson,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(
                    samples.isEmpty
                        ? 'Waiting for ECG'
                        : 'ECG signal received',
                    style: AppTextStyles.caption.copyWith(
                      color: samples.isEmpty
                          ? AppColors.textMuted
                          : AppColors.mint,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (samples.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      '${samples.length} samples',
                      style: AppTextStyles.micro.copyWith(
                        fontFeatures: AppTextStyles.tabular,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            height: 144,
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            decoration: AppDecorations.innerWell(
              radius: 16,
              borderColor: hasSignal
                  ? AppColors.crimson.withValues(alpha: 0.22)
                  : AppColors.borderSubtle,
            ),
            child: !hasSignal
                ? const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.monitor_heart_outlined,
                          color: AppColors.textMuted,
                          size: 26,
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Waiting for ECG samples from ESP32...',
                          style: AppTextStyles.caption,
                        ),
                      ],
                    ),
                  )
                : ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: CustomPaint(
                      painter: SignalChartPainter(samples),
                    ),
                  ),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              const Icon(
                Icons.info_outline_rounded,
                size: 13,
                color: AppColors.textMuted,
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'ECG raw signal • Not a medical diagnosis',
                  style: AppTextStyles.micro,
                ),
              ),
              if (hasSignal)
                Text(
                  'Range ${samples.reduce(math.min).toStringAsFixed(0)}–${samples.reduce(math.max).toStringAsFixed(0)}',
                  style: AppTextStyles.micro.copyWith(
                    fontFeatures: AppTextStyles.tabular,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

enum _TrendFilter { all, temperature, humidity, gas, vibration }

class _MetricSpec {
  final String key;
  final String label;
  final String unit;
  final Color color;
  final IconData icon;
  final int decimals;

  const _MetricSpec({
    required this.key,
    required this.label,
    required this.unit,
    required this.color,
    required this.icon,
    this.decimals = 1,
  });
}

/// Preserved public widget [SensorHistoryChart] upgraded with segmented filter & fl_chart.
class SensorHistoryChart extends StatefulWidget {
  final List<Map<String, double>> history;

  const SensorHistoryChart({super.key, required this.history});

  @override
  State<SensorHistoryChart> createState() => _SensorHistoryChartState();
}

class _SensorHistoryChartState extends State<SensorHistoryChart> {
  _TrendFilter _selected = _TrendFilter.all;

  static const List<_MetricSpec> _specs = <_MetricSpec>[
    _MetricSpec(
      key: 'temperature',
      label: 'Temperature',
      unit: '°C',
      color: AppColors.amber,
      icon: Icons.thermostat_rounded,
      decimals: 1,
    ),
    _MetricSpec(
      key: 'humidity',
      label: 'Humidity',
      unit: '%',
      color: AppColors.cyan,
      icon: Icons.water_drop_rounded,
      decimals: 1,
    ),
    _MetricSpec(
      key: 'gas_raw',
      label: 'Gas Raw',
      unit: 'ADC',
      color: AppColors.mint,
      icon: Icons.air_rounded,
      decimals: 0,
    ),
    _MetricSpec(
      key: 'vibration',
      label: 'Vibration',
      unit: 'g',
      color: AppColors.violet,
      icon: Icons.vibration_rounded,
      decimals: 2,
    ),
  ];

  _MetricSpec? get _focusedSpec {
    switch (_selected) {
      case _TrendFilter.all:
        return null;
      case _TrendFilter.temperature:
        return _specs[0];
      case _TrendFilter.humidity:
        return _specs[1];
      case _TrendFilter.gas:
        return _specs[2];
      case _TrendFilter.vibration:
        return _specs[3];
    }
  }

  @override
  Widget build(BuildContext context) {
    final _MetricSpec? focused = _focusedSpec;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: AppDecorations.card(radius: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Sensor Trends', style: AppTextStyles.cardTitle),
                    SizedBox(height: 2),
                    Text(
                      'Live readings collected while this screen is open',
                      style: AppTextStyles.micro,
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: Text(
                  '${widget.history.length}/60 pts',
                  style: AppTextStyles.micro.copyWith(
                    color: AppColors.textSecondary,
                    fontFeatures: AppTextStyles.tabular,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _buildSegmentedBar(),
          const SizedBox(height: 16),
          if (widget.history.length < 2)
            _buildCollectingState()
          else if (focused == null)
            _buildSparklineGrid()
          else
            _buildDetailedChart(focused),
        ],
      ),
    );
  }

  Widget _buildSegmentedBar() {
    const List<(_TrendFilter, String)> tabs = <(_TrendFilter, String)>[
      (_TrendFilter.all, 'All'),
      (_TrendFilter.temperature, 'Temp'),
      (_TrendFilter.humidity, 'Humid'),
      (_TrendFilter.gas, 'Gas'),
      (_TrendFilter.vibration, 'Vib'),
    ];

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surfaceWell,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Row(
        children: tabs.map((tab) {
          final bool active = _selected == tab.$1;
          return Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _selected = tab.$1),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: active ? AppColors.mint : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  tab.$2,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: active
                        ? const Color(0xFF04140E)
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildCollectingState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
      decoration: AppDecorations.innerWell(radius: 16),
      child: Column(
        children: <Widget>[
          const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.2),
          ),
          const SizedBox(height: 12),
          const Text(
            'Collecting live sensor history...',
            style: AppTextStyles.cardTitle,
          ),
          const SizedBox(height: 4),
          Text(
            'Charts appear automatically after 2 samples (${widget.history.length}/2 collected)',
            textAlign: TextAlign.center,
            style: AppTextStyles.micro,
          ),
        ],
      ),
    );
  }

  Widget _buildSparklineGrid() {
    return Column(
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(child: _buildSparkCard(_specs[0])),
            const SizedBox(width: 10),
            Expanded(child: _buildSparkCard(_specs[1])),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(child: _buildSparkCard(_specs[2])),
            const SizedBox(width: 10),
            Expanded(child: _buildSparkCard(_specs[3])),
          ],
        ),
      ],
    );
  }

  Widget _buildSparkCard(_MetricSpec spec) {
    final List<double> values =
        widget.history.map((e) => e[spec.key] ?? 0.0).toList();
    final double latest = values.last;
    final double minV = values.reduce(math.min);
    final double maxV = values.reduce(math.max);
    final double pad = (maxV - minV).abs() < 0.1 ? 1.0 : (maxV - minV) * 0.2;

    final List<FlSpot> spots = List<FlSpot>.generate(
      values.length,
      (i) => FlSpot(i.toDouble(), values[i]),
    );

    return GestureDetector(
      onTap: () {
        setState(() {
          if (spec.key == 'temperature') _selected = _TrendFilter.temperature;
          if (spec.key == 'humidity') _selected = _TrendFilter.humidity;
          if (spec.key == 'gas_raw') _selected = _TrendFilter.gas;
          if (spec.key == 'vibration') _selected = _TrendFilter.vibration;
        });
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: AppDecorations.innerWell(
          radius: 16,
          borderColor: spec.color.withValues(alpha: 0.22),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(spec.icon, size: 15, color: spec.color),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    spec.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.micro.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: <Widget>[
                Text(
                  latest.toStringAsFixed(spec.decimals),
                  style: AppTextStyles.metricMedium.copyWith(fontSize: 20),
                ),
                const SizedBox(width: 4),
                Text(
                  spec.unit,
                  style: AppTextStyles.micro.copyWith(color: spec.color),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 52,
              child: LineChart(
                LineChartData(
                  minY: minV - pad,
                  maxY: maxV + pad,
                  gridData: const FlGridData(show: false),
                  titlesData: const FlTitlesData(show: false),
                  borderData: FlBorderData(show: false),
                  lineTouchData: const LineTouchData(enabled: false),
                  lineBarsData: <LineChartBarData>[
                    LineChartBarData(
                      spots: spots,
                      isCurved: true,
                      preventCurveOverShooting: true,
                      color: spec.color,
                      barWidth: 2.2,
                      isStrokeCapRound: true,
                      dotData: FlDotData(
                        show: true,
                        checkToShowDot: (spot, barData) =>
                            spot.x == spots.last.x,
                        getDotPainter: (spot, percent, bar, index) =>
                            FlDotCirclePainter(
                          radius: 3.5,
                          color: spec.color,
                          strokeWidth: 1.5,
                          strokeColor: AppColors.surfaceWell,
                        ),
                      ),
                      belowBarData: BarAreaData(
                        show: true,
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: <Color>[
                            spec.color.withValues(alpha: 0.28),
                            spec.color.withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailedChart(_MetricSpec spec) {
    final List<double> values =
        widget.history.map((e) => e[spec.key] ?? 0.0).toList();
    final double latest = values.last;
    final double minV = values.reduce(math.min);
    final double maxV = values.reduce(math.max);
    final double avgV = values.reduce((a, b) => a + b) / values.length;
    final double span = (maxV - minV).abs();
    final double pad = span < 0.2 ? 1.0 : span * 0.22;

    final List<FlSpot> spots = List<FlSpot>.generate(
      values.length,
      (i) => FlSpot(i.toDouble(), values[i]),
    );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppDecorations.innerWell(
        radius: 16,
        borderColor: spec.color.withValues(alpha: 0.25),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              TintedIconBadge(
                icon: spec.icon,
                color: spec.color,
                size: 34,
                iconSize: 18,
                radius: 10,
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(spec.label, style: AppTextStyles.cardTitle),
                  Text(
                    'Latest ${latest.toStringAsFixed(spec.decimals)} ${spec.unit}',
                    style: AppTextStyles.micro.copyWith(
                      color: spec.color,
                      fontFeatures: AppTextStyles.tabular,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              _StatRangeChip(
                label: 'MIN',
                value: minV.toStringAsFixed(spec.decimals),
              ),
              const SizedBox(width: 6),
              _StatRangeChip(
                label: 'AVG',
                value: avgV.toStringAsFixed(spec.decimals),
              ),
              const SizedBox(width: 6),
              _StatRangeChip(
                label: 'MAX',
                value: maxV.toStringAsFixed(spec.decimals),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 175,
            child: LineChart(
              LineChartData(
                minX: 0,
                maxX: (values.length - 1).toDouble(),
                minY: minV - pad,
                maxY: maxV + pad,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (value) => FlLine(
                    color: Colors.white.withValues(alpha: 0.06),
                    strokeWidth: 1,
                    dashArray: const <int>[4, 4],
                  ),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 42,
                      getTitlesWidget: (value, meta) {
                        if (value == meta.min || value == meta.max) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: Text(
                            value.toStringAsFixed(spec.decimals),
                            textAlign: TextAlign.right,
                            style: AppTextStyles.micro.copyWith(
                              fontFeatures: AppTextStyles.tabular,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 22,
                      interval: math.max(1, (values.length - 1) / 3),
                      getTitlesWidget: (value, meta) {
                        final int idx = value.round();
                        final int secondsAgo =
                            ((values.length - 1) - idx) * 3;
                        final String label =
                            secondsAgo <= 0 ? 'Now' : '-${secondsAgo}s';
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            label,
                            style: AppTextStyles.micro.copyWith(
                              fontFeatures: AppTextStyles.tabular,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                lineTouchData: LineTouchData(
                  handleBuiltInTouches: true,
                  touchTooltipData: LineTouchTooltipData(
                    tooltipBorderRadius: BorderRadius.circular(10),
                    tooltipBorder: BorderSide(
                      color: spec.color.withValues(alpha: 0.5),
                    ),
                    getTooltipColor: (spot) => AppColors.surfaceElevated,
                    getTooltipItems: (touchedSpots) {
                      return touchedSpots.map((spot) {
                        return LineTooltipItem(
                          '${spot.y.toStringAsFixed(spec.decimals)} ${spec.unit}',
                          TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                            fontFeatures: AppTextStyles.tabular,
                          ),
                        );
                      }).toList();
                    },
                  ),
                ),
                lineBarsData: <LineChartBarData>[
                  LineChartBarData(
                    spots: spots,
                    isCurved: true,
                    preventCurveOverShooting: true,
                    color: spec.color,
                    barWidth: 2.8,
                    isStrokeCapRound: true,
                    dotData: FlDotData(
                      show: true,
                      checkToShowDot: (spot, barData) =>
                          spot.x == spots.last.x,
                      getDotPainter: (spot, percent, bar, index) =>
                          FlDotCirclePainter(
                        radius: 4.5,
                        color: spec.color,
                        strokeWidth: 2,
                        strokeColor: AppColors.surfaceWell,
                      ),
                    ),
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[
                          spec.color.withValues(alpha: 0.30),
                          spec.color.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatRangeChip extends StatelessWidget {
  final String label;
  final String value;

  const _StatRangeChip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Column(
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(
              fontSize: 8.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textMuted,
              letterSpacing: 0.4,
            ),
          ),
          Text(
            value,
            style: AppTextStyles.micro.copyWith(
              color: AppColors.textPrimary,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              fontFeatures: AppTextStyles.tabular,
            ),
          ),
        ],
      ),
    );
  }
}

/// Preserved public [SignalChartPainter] for real-time ESP32 ECG sample rendering.
class SignalChartPainter extends CustomPainter {
  final List<double> values;

  SignalChartPainter(this.values);

  @override
  void paint(Canvas canvas, Size size) {
    // Minor ECG grid lines
    final Paint minorGrid = Paint()
      ..color = Colors.white.withValues(alpha: 0.035)
      ..strokeWidth = 0.6;
    for (int i = 1; i < 8; i++) {
      final double y = size.height * i / 8;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), minorGrid);
    }
    for (int i = 1; i < 12; i++) {
      final double x = size.width * i / 12;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), minorGrid);
    }

    // Major ECG grid lines
    final Paint majorGrid = Paint()
      ..color = Colors.white.withValues(alpha: 0.07)
      ..strokeWidth = 0.9;
    for (int i = 1; i < 4; i++) {
      final double y = size.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), majorGrid);
    }

    if (values.length < 2) return;
    final double minV = values.reduce(math.min);
    final double maxV = values.reduce(math.max);
    final double range = (maxV - minV).abs() < 1 ? 1.0 : maxV - minV;

    final Path linePath = Path();
    final Path fillPath = Path();

    for (int i = 0; i < values.length; i++) {
      final double x = i * size.width / (values.length - 1);
      final double y =
          size.height - ((values[i] - minV) / range) * (size.height - 12) - 6;
      if (i == 0) {
        linePath.moveTo(x, y);
        fillPath.moveTo(x, size.height);
        fillPath.lineTo(x, y);
      } else {
        linePath.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }
    fillPath.lineTo(size.width, size.height);
    fillPath.close();

    // Soft gradient fill under the ECG trace
    final Paint fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          AppColors.crimson.withValues(alpha: 0.24),
          AppColors.crimson.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(fillPath, fillPaint);

    // Subtle phosphor glow behind the trace
    final Paint glowPaint = Paint()
      ..color = AppColors.crimson.withValues(alpha: 0.35)
      ..strokeWidth = 4.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawPath(linePath, glowPaint);

    // Crisp foreground ECG trace
    final Paint tracePaint = Paint()
      ..color = AppColors.crimson
      ..strokeWidth = 1.85
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(linePath, tracePaint);
  }

  @override
  bool shouldRepaint(covariant SignalChartPainter oldDelegate) =>
      oldDelegate.values != values;
}

/// Preserved public [TrendChartPainter] with dark styling.
class TrendChartPainter extends CustomPainter {
  final List<double> values;

  TrendChartPainter(this.values);

  @override
  void paint(Canvas canvas, Size size) {
    final Paint grid = Paint()
      ..color = Colors.white.withValues(alpha: 0.07)
      ..strokeWidth = 0.8;
    canvas.drawLine(
      Offset(0, size.height / 2),
      Offset(size.width, size.height / 2),
      grid,
    );
    if (values.length < 2) return;
    final double minV = values.reduce(math.min);
    final double maxV = values.reduce(math.max);
    final double range = (maxV - minV).abs() < 0.001 ? 1.0 : maxV - minV;
    final Path path = Path();
    for (int i = 0; i < values.length; i++) {
      final double x = i * size.width / (values.length - 1);
      final double y =
          size.height - ((values[i] - minV) / range) * (size.height - 6) - 3;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    final Paint paint = Paint()
      ..color = AppColors.cyan
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant TrendChartPainter oldDelegate) =>
      oldDelegate.values != values;
}
