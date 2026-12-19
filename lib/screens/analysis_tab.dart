import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../models/live_view_state.dart';
import '../models/safety_status.dart';
import '../models/sensor_snapshot.dart';
import '../theme/app_theme.dart';
import '../widgets/charts.dart';
import '../widgets/helmind_ai_cards.dart';
import '../widgets/telemetry_cards.dart';

/// Analysis screen with inline downward-expanding helmet cards (NO Bottom Sheets).
/// Tapping a helmet card or its dropdown arrow expands detailed AI probability
/// breakdowns and 7 real-time sensor line charts directly underneath.
class AnalysisTab extends StatefulWidget {
  final ValueListenable<HelmindLiveViewState> liveState;
  final bool initiallyExpanded;

  const AnalysisTab({
    super.key,
    required this.liveState,
    this.initiallyExpanded = false,
  });

  @override
  State<AnalysisTab> createState() => _AnalysisTabState();
}

class _AnalysisTabState extends State<AnalysisTab> {
  late bool _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = widget.initiallyExpanded;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<HelmindLiveViewState>(
      valueListenable: widget.liveState,
      builder: (BuildContext context, HelmindLiveViewState state, _) {
        final HelmindPalette palette = HelmindPalette.of(context);
        final HelmindSafetySummary safety = HelmindSafetySummary.evaluate(
          isLoading: state.isLoading,
          isOnline: state.isOnline,
          hasAlarm: state.hasAlarm,
          helmetData: state.helmetData,
          ai7State: state.ai7State,
          ai5State: state.ai5State,
        );

        final int totalRealPoints = helmindSensors
            .map((s) => state.history.seriesFor(s.id).length)
            .fold(0, math.max);

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _AnalysisOverviewBanner(
                state: state,
                safety: safety,
                sampleCount: totalRealPoints,
                palette: palette,
              ),
              const SizedBox(height: 18),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Available Helmets',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Tap to ${_expanded ? 'collapse' : 'expand'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _ExpandableAnalysisHelmetCard(
                state: state,
                safety: safety,
                expanded: _expanded,
                onToggleExpand: () {
                  setState(() => _expanded = !_expanded);
                },
                palette: palette,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AnalysisOverviewBanner extends StatelessWidget {
  final HelmindLiveViewState state;
  final HelmindSafetySummary safety;
  final int sampleCount;
  final HelmindPalette palette;

  const _AnalysisOverviewBanner({
    required this.state,
    required this.safety,
    required this.sampleCount,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final Color accent = safety.color(palette);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: palette.cardDecoration(
        radius: 20,
        emphasizeGlow: palette.isAi,
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: palette.primaryAccent.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.insights_rounded,
              color: palette.primaryAccent,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Telemetry & AI Analysis',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '7 live sensor charts • TinyML safety probabilities',
                  style: TextStyle(
                    fontSize: 12,
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: palette.surfaceWell,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: palette.border),
            ),
            child: Text(
              '$sampleCount / 60 pts',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: accent,
                fontFeatures: AppTextStyles.tabular,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExpandableAnalysisHelmetCard extends StatelessWidget {
  final HelmindLiveViewState state;
  final HelmindSafetySummary safety;
  final bool expanded;
  final VoidCallback onToggleExpand;
  final HelmindPalette palette;

  const _ExpandableAnalysisHelmetCard({
    required this.state,
    required this.safety,
    required this.expanded,
    required this.onToggleExpand,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final Color statusColor = safety.color(palette);
    final String helmetName =
        state.helmetId.isNotEmpty ? state.helmetId : 'Smart Helmet';
    final String connText = state.isOnline
        ? 'Connected'
        : (state.isLoading ? 'Scanning' : 'Disconnected');

    final dynamic ecgRaw = state.helmetData?['ecg_samples'];
    final List<double> ecgSamples = ecgRaw is List
        ? ecgRaw.whereType<num>().map((e) => e.toDouble()).toList()
        : <double>[];

    return Container(
      width: double.infinity,
      decoration: palette.cardDecoration(
        radius: 20,
      ),
      child: Column(
        children: <Widget>[
          InkWell(
            key: const Key('analysis_helmet_dropdown'),
            onTap: onToggleExpand,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.health_and_safety_outlined,
                          color: statusColor,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Flexible(
                                  child: Text(
                                    helmetName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: palette.textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: palette.surfaceWell,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(color: palette.border),
                                  ),
                                  child: Text(
                                    safety.badgeLabel,
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      color: statusColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: <Widget>[
                                PulseDot(
                                  color: state.isOnline
                                      ? palette.green
                                      : palette.textMuted,
                                  size: 6.5,
                                  animate: state.isOnline,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    state.ipAddress != null &&
                                            state.ipAddress!.isNotEmpty
                                        ? '$connText • ${state.ipAddress}'
                                        : '$connText • Waiting for UDP 4211',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: palette.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      AnimatedRotation(
                        turns: expanded ? 0.5 : 0.0,
                        duration: const Duration(milliseconds: 220),
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: palette.surfaceWell,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: palette.border),
                          ),
                          child: Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: palette.textPrimary,
                            size: 22,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      _AnalysisMetaChip(
                        icon: Icons.show_chart_rounded,
                        label: '7 Sensor Charts',
                        palette: palette,
                      ),
                      const SizedBox(width: 8),
                      _AnalysisMetaChip(
                        icon: Icons.psychology_rounded,
                        label: 'AI Breakdown',
                        palette: palette,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            firstChild: const SizedBox(width: double.infinity, height: 0),
            secondChild: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Divider(color: palette.border),
                  const SizedBox(height: 14),
                  Text(
                    'Detailed AI Analysis',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  HelmindAi7Card(
                    state: state.ai7State,
                    showProbabilityBars: true,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Detailed Sensor Analysis',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...helmindSensors.map((HelmindSensorSpec spec) {
                    final List<double> series = state.history.seriesFor(spec.id);
                    final double? current = state.isOnline
                        ? spec.readValue(state.helmetData)
                        : null;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _SensorAnalysisChartCard(
                        spec: spec,
                        currentValue: current,
                        series: series,
                        palette: palette,
                      ),
                    );
                  }),
                  if (ecgSamples.length >= 2)
                    _EcgTraceCard(samples: ecgSamples, palette: palette),
                ],
              ),
            ),
            crossFadeState:
                expanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 250),
            sizeCurve: Curves.easeOutCubic,
          ),
        ],
      ),
    );
  }
}

class _AnalysisMetaChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final HelmindPalette palette;

  const _AnalysisMetaChip({
    required this.icon,
    required this.label,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: palette.surfaceWell,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: palette.border),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(icon, size: 14, color: palette.primaryAccent),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: palette.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SensorAnalysisChartCard extends StatelessWidget {
  final HelmindSensorSpec spec;
  final double? currentValue;
  final List<double> series;
  final HelmindPalette palette;

  const _SensorAnalysisChartCard({
    required this.spec,
    required this.currentValue,
    required this.series,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final String label = spec.sourceTag != null
        ? '${spec.label} (${spec.sourceTag})'
        : spec.label;
    final String currentText = currentValue != null
        ? '${currentValue!.toStringAsFixed(spec.decimals)} ${spec.unit}'
        : '-- ${spec.unit}';

    final bool hasChart = series.length >= 2;
    final double minV = hasChart ? series.reduce(math.min) : 0;
    final double maxV = hasChart ? series.reduce(math.max) : 0;
    final double avgV =
        hasChart ? series.reduce((a, b) => a + b) / series.length : 0;
    final double span = (maxV - minV).abs();
    final double pad = span < 0.2 ? 1.0 : span * 0.22;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: palette.surfaceWell,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: spec.accentColor.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(spec.icon, color: spec.accentColor, size: 17),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    Text(
                      '${series.length} real samples',
                      style: TextStyle(
                        fontSize: 11,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                currentText,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: palette.textPrimary,
                  fontFeatures: AppTextStyles.tabular,
                ),
              ),
            ],
          ),
          if (hasChart) ...<Widget>[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                _MiniStatChip(
                  label: 'MIN',
                  value: minV.toStringAsFixed(spec.decimals),
                  palette: palette,
                ),
                _MiniStatChip(
                  label: 'AVG',
                  value: avgV.toStringAsFixed(spec.decimals),
                  palette: palette,
                ),
                _MiniStatChip(
                  label: 'MAX',
                  value: maxV.toStringAsFixed(spec.decimals),
                  palette: palette,
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 124,
              child: LineChart(
                LineChartData(
                  minX: 0,
                  maxX: (series.length - 1).toDouble(),
                  minY: minV - pad,
                  maxY: maxV + pad,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (double _) => FlLine(
                      color: palette.border,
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
                    bottomTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 42,
                        getTitlesWidget: (double value, TitleMeta meta) {
                          if (value == meta.min || value == meta.max) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Text(
                              value.toStringAsFixed(spec.decimals),
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                fontSize: 10,
                                color: palette.textMuted,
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
                      getTooltipColor: (_) => palette.surfaceElevated,
                      getTooltipItems: (List<LineBarSpot> spots) {
                        return spots.map((LineBarSpot spot) {
                          return LineTooltipItem(
                            '${spot.y.toStringAsFixed(spec.decimals)} ${spec.unit}',
                            TextStyle(
                              color: palette.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          );
                        }).toList();
                      },
                    ),
                  ),
                  lineBarsData: <LineChartBarData>[
                    LineChartBarData(
                      spots: List<FlSpot>.generate(
                        series.length,
                        (int i) => FlSpot(i.toDouble(), series[i]),
                      ),
                      isCurved: true,
                      preventCurveOverShooting: true,
                      color: spec.accentColor,
                      barWidth: 2.5,
                      isStrokeCapRound: true,
                      dotData: FlDotData(
                        show: true,
                        checkToShowDot: (FlSpot spot, _) =>
                            spot.x == (series.length - 1).toDouble(),
                        getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                          radius: 4,
                          color: spec.accentColor,
                          strokeWidth: 1.5,
                          strokeColor: palette.surface,
                        ),
                      ),
                      belowBarData: BarAreaData(
                        show: true,
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: <Color>[
                            spec.accentColor.withValues(alpha: 0.25),
                            spec.accentColor.withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ] else ...<Widget>[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: palette.border),
              ),
              child: Text(
                'Waiting for actual sensor readings to plot history (${series.length}/2 samples)...',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: palette.textSecondary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MiniStatChip extends StatelessWidget {
  final String label;
  final String value;
  final HelmindPalette palette;

  const _MiniStatChip({
    required this.label,
    required this.value,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: palette.border),
      ),
      child: Text(
        '$label $value',
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: palette.textSecondary,
          fontFeatures: AppTextStyles.tabular,
        ),
      ),
    );
  }
}

class _EcgTraceCard extends StatelessWidget {
  final List<double> samples;
  final HelmindPalette palette;

  const _EcgTraceCard({
    required this.samples,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: palette.surfaceWell,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.red.withValues(alpha: 0.30)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.monitor_heart_rounded, color: palette.red, size: 20),
              const SizedBox(width: 8),
              Text(
                'Live ECG Waveform',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
              const Spacer(),
              Text(
                '${samples.length} samples',
                style: TextStyle(
                  fontSize: 11,
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            height: 120,
            width: double.infinity,
            decoration: BoxDecoration(
              color: const Color(0xFF0A0F17),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: palette.border),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: CustomPaint(
                painter: SignalChartPainter(samples),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
