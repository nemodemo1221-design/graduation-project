import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/live_view_state.dart';
import '../models/safety_status.dart';
import '../models/sensor_snapshot.dart';
import '../theme/app_theme.dart';
import '../widgets/emergency_help_section.dart';
import '../widgets/environmental_alerts_section.dart';
import '../widgets/helmind_ai_cards.dart';
import '../widgets/telemetry_cards.dart';
import '../widgets/voice_panel.dart';

/// Professional industrial IoT Home dashboard inspired by the reference UI:
/// quiet neutral surfaces, subtle hairline borders, restrained informational
/// accents, and inline downward-expanding helmet details (no Bottom Sheets).
class HomeTab extends StatefulWidget {
  final HelmindLiveViewState state;
  final bool initiallyExpanded;

  const HomeTab({
    super.key,
    required this.state,
    this.initiallyExpanded = true,
  });

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  late bool _helmetExpanded;

  @override
  void initState() {
    super.initState();
    _helmetExpanded = widget.initiallyExpanded;
  }

  @override
  Widget build(BuildContext context) {
    final HelmindPalette palette = HelmindPalette.of(context);
    final HelmindLiveViewState state = widget.state;
    final HelmindSafetySummary safety = HelmindSafetySummary.evaluate(
      isLoading: state.isLoading,
      isOnline: state.isOnline,
      hasAlarm: state.hasAlarm,
      helmetData: state.helmetData,
      ai7State: state.ai7State,
      ai5State: state.ai5State,
    );

    final int connectedCount = state.isOnline ? 1 : 0;
    final int offlineCount = state.isLoading ? 0 : (state.isOnline ? 0 : 1);
    final int activeAlerts =
        state.isOnline && safety.level != HelmetAlertLevel.normal ? 1 : 0;
    final int workersSafe =
        state.isOnline && safety.level == HelmetAlertLevel.normal ? 1 : 0;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _SafetyHeroCard(
            state: state,
            safety: safety,
            palette: palette,
          ),
          const SizedBox(height: 14),
          _FleetOverviewGrid(
            isLoading: state.isLoading,
            connectedCount: connectedCount,
            activeAlerts: activeAlerts,
            workersSafe: workersSafe,
            offlineCount: offlineCount,
            palette: palette,
          ),
          const SizedBox(height: 22),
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
                  state.isOnline ? 'Inline details' : 'UDP 4211',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: palette.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (state.isLoading && !state.isOnline)
            _ScanningHelmetCard(palette: palette)
          else
            _ExpandableHomeHelmetCard(
              state: state,
              safety: safety,
              expanded: _helmetExpanded,
              onToggleExpand: () {
                setState(() => _helmetExpanded = !_helmetExpanded);
              },
              palette: palette,
            ),
        ],
      ),
    );
  }
}

class _SafetyHeroCard extends StatelessWidget {
  final HelmindLiveViewState state;
  final HelmindSafetySummary safety;
  final HelmindPalette palette;

  const _SafetyHeroCard({
    required this.state,
    required this.safety,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final Color accent = safety.color(palette);
    final Color ai7Color = state.ai7State.result != null
        ? palette.riskColor(state.ai7State.result!.predictedLabel)
        : palette.textMuted;
    final Color hwColor = state.isOnline
        ? (state.hasAlarm ? palette.red : palette.green)
        : palette.textMuted;

    final String gaugePrimary = switch (safety.level) {
      HelmetAlertLevel.scanning => 'SCAN',
      HelmetAlertLevel.offline => '--',
      HelmetAlertLevel.normal => 'SAFE',
      HelmetAlertLevel.warning => 'WARN',
      HelmetAlertLevel.danger => 'RISK',
    };

    final String gaugeSub = state.isOnline
        ? (state.helmetId.isNotEmpty ? state.helmetId : 'LINKED')
        : 'STANDBY';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: palette.cardDecoration(
        radius: 22,
        emphasizeGlow: palette.isAi && safety.level == HelmetAlertLevel.danger,
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(
                      'Safety Overview',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: palette.textSecondary,
                      ),
                    ),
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
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          PulseDot(
                            color: accent,
                            size: 6,
                            animate: state.isOnline || state.isLoading,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            safety.badgeLabel,
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                              color: accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  safety.title,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  safety.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.35,
                    color: palette.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                _HeroLegendRow(
                  color: hwColor,
                  label: state.isOnline
                      ? (state.hasAlarm ? 'Hardware alarm active' : 'Hardware nominal')
                      : 'Hardware offline',
                  palette: palette,
                ),
                const SizedBox(height: 4),
                _HeroLegendRow(
                  color: ai7Color,
                  label: state.ai7State.result != null
                      ? '7-Feature AI: ${state.ai7State.result!.predictedLabelUpper}'
                      : '7-Feature AI: Waiting',
                  palette: palette,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 104,
            height: 104,
            child: CustomPaint(
              painter: _SegmentedSafetyRingPainter(
                segmentColors: <Color>[hwColor, ai7Color],
                trackColor: palette.isLight
                    ? const Color(0xFFEAEEF5)
                    : Colors.white.withValues(alpha: 0.08),
              ),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        gaugePrimary,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          color: palette.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        gaugeSub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroLegendRow extends StatelessWidget {
  final Color color;
  final String label;
  final HelmindPalette palette;

  const _HeroLegendRow({
    required this.color,
    required this.label,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            label,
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
    );
  }
}

/// Multi-segment ring inspired directly by the reference card's 3-segment ring.
class _SegmentedSafetyRingPainter extends CustomPainter {
  final List<Color> segmentColors;
  final Color trackColor;

  _SegmentedSafetyRingPainter({
    required this.segmentColors,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = math.min(size.width, size.height) / 2 - 7;
    final Rect rect = Rect.fromCircle(center: center, radius: radius);

    final Paint track = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8.5;
    canvas.drawCircle(center, radius, track);

    final int count = segmentColors.length;
    if (count == 0) return;

    const double gap = 0.16;
    final double segSweep = ((math.pi * 2) - (gap * count)) / count;
    double start = -math.pi / 2 + (gap / 2);

    for (final Color segColor in segmentColors) {
      final Paint paint = Paint()
        ..color = segColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8.5
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(rect, start, segSweep, false, paint);
      start += segSweep + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _SegmentedSafetyRingPainter oldDelegate) {
    return oldDelegate.trackColor != trackColor ||
        oldDelegate.segmentColors.length != segmentColors.length ||
        Iterable<int>.generate(segmentColors.length).any(
          (int i) => oldDelegate.segmentColors[i] != segmentColors[i],
        );
  }
}

class _FleetOverviewGrid extends StatelessWidget {
  final bool isLoading;
  final int connectedCount;
  final int activeAlerts;
  final int workersSafe;
  final int offlineCount;
  final HelmindPalette palette;

  const _FleetOverviewGrid({
    required this.isLoading,
    required this.connectedCount,
    required this.activeAlerts,
    required this.workersSafe,
    required this.offlineCount,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: _FleetStatCard(
                title: 'Connected Helmets',
                value: isLoading
                    ? '--'
                    : connectedCount.toString().padLeft(2, '0'),
                icon: Icons.sensors_rounded,
                color: palette.primaryAccent,
                litBars: connectedCount > 0 ? 5 : 1,
                palette: palette,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _FleetStatCard(
                title: 'Active Alerts',
                value:
                    isLoading ? '--' : activeAlerts.toString().padLeft(2, '0'),
                icon: Icons.warning_amber_rounded,
                color: palette.red,
                litBars: activeAlerts > 0 ? 5 : 1,
                palette: palette,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: _FleetStatCard(
                title: 'Workers Safe',
                value:
                    isLoading ? '--' : workersSafe.toString().padLeft(2, '0'),
                icon: Icons.verified_user_outlined,
                color: palette.green,
                litBars: workersSafe > 0 ? 5 : 1,
                palette: palette,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _FleetStatCard(
                title: 'Offline Helmets',
                value:
                    isLoading ? '--' : offlineCount.toString().padLeft(2, '0'),
                icon: Icons.wifi_off_rounded,
                color: palette.textMuted,
                litBars: offlineCount > 0 ? 3 : 1,
                palette: palette,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _FleetStatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final int litBars;
  final HelmindPalette palette;

  const _FleetStatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    required this.litBars,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: palette.cardDecoration(radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, color: color, size: 16),
              ),
              const Spacer(),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List<Widget>.generate(5, (int i) {
                  final bool lit = i < litBars;
                  return Container(
                    width: 3,
                    height: 5.0 + (i * 2.0),
                    margin: const EdgeInsets.only(left: 2),
                    decoration: BoxDecoration(
                      color: lit
                          ? color
                          : (palette.isLight
                              ? const Color(0xFFE3E7F0)
                              : Colors.white.withValues(alpha: 0.10)),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  );
                }),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
              color: palette.textPrimary,
              fontFeatures: AppTextStyles.tabular,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: palette.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _ScanningHelmetCard extends StatelessWidget {
  final HelmindPalette palette;

  const _ScanningHelmetCard({required this.palette});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: palette.cardDecoration(radius: 20),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: palette.primaryAccent,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Searching local Wi-Fi for Smart Helmet...',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Listening for ESP32 UDP 4211 broadcast',
                  style: TextStyle(
                    fontSize: 12,
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Inline expandable helmet card that opens DOWNWARDS underneath itself.
class _ExpandableHomeHelmetCard extends StatelessWidget {
  final HelmindLiveViewState state;
  final HelmindSafetySummary safety;
  final bool expanded;
  final VoidCallback onToggleExpand;
  final HelmindPalette palette;

  const _ExpandableHomeHelmetCard({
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
    final String connText = state.isOnline ? 'Connected' : 'Disconnected';

    return Container(
      width: double.infinity,
      decoration: palette.cardDecoration(
        radius: 20,
        borderColor: state.isOnline && safety.level == HelmetAlertLevel.danger
            ? palette.red.withValues(alpha: 0.45)
            : null,
      ),
      child: Column(
        children: <Widget>[
          InkWell(
            key: const Key('home_helmet_dropdown'),
            onTap: onToggleExpand,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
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
                                  fontSize: 15.5,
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
                              size: 6,
                              animate: state.isOnline,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                state.ipAddress != null &&
                                        state.ipAddress!.isNotEmpty
                                    ? '$connText • ${state.ipAddress}'
                                    : '$connText • Waiting for IP',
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
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: palette.surfaceWell,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: palette.border),
                      ),
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: palette.textSecondary,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            firstChild: const SizedBox(width: double.infinity, height: 0),
            secondChild: _buildExpandedBody(context),
            crossFadeState:
                expanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 240),
            sizeCurve: Curves.easeOutCubic,
          ),
        ],
      ),
    );
  }

  Widget _buildExpandedBody(BuildContext context) {
    if (!state.isOnline || state.helmetData == null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: palette.surfaceWell,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: palette.border),
          ),
          child: Column(
            children: <Widget>[
              Icon(
                Icons.sensors_off_rounded,
                size: 26,
                color: palette.textMuted,
              ),
              const SizedBox(height: 8),
              Text(
                'Helmet Disconnected',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Live sensor cards and AI predictions will appear automatically once the ESP32 reconnects.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final bool mpuReady = state.helmetData!['mpu_ready'] == true;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Divider(color: palette.border),
          const SizedBox(height: 14),
          _HardwareAlertStrip(
            hasAlarm: state.hasAlarm,
            mpuReady: mpuReady,
            palette: palette,
          ),
          const SizedBox(height: 18),
          EmergencyHelpSection(
            data: state.helmetData,
            isOnline: state.isOnline,
          ),
          const SizedBox(height: 18),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Sensor Dashboard',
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
                  'Live Telemetry',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: palette.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _HomeSensorDashboardGrid(
            data: state.helmetData!,
            palette: palette,
          ),
          const SizedBox(height: 18),
          EnvironmentalAlertsSection(data: state.helmetData),
          const SizedBox(height: 18),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'AI Monitoring',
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
                  'ESP32 TinyML',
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
          HelmindAi7Card(state: state.ai7State),
          if (state.helmetService != null) ...<Widget>[
            const SizedBox(height: 10),
            VoiceMessagePanel(
              service: state.helmetService!,
              isOnline: state.isOnline,
            ),
          ],
        ],
      ),
    );
  }
}

class _HardwareAlertStrip extends StatelessWidget {
  final bool hasAlarm;
  final bool mpuReady;
  final HelmindPalette palette;

  const _HardwareAlertStrip({
    required this.hasAlarm,
    required this.mpuReady,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final Color alarmColor = hasAlarm ? palette.red : palette.green;
    final Color mpuColor = mpuReady ? palette.green : palette.yellow;

    return Row(
      children: <Widget>[
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: palette.surfaceWell,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: hasAlarm
                    ? alarmColor.withValues(alpha: 0.40)
                    : palette.border,
              ),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: alarmColor.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    hasAlarm
                        ? Icons.warning_amber_rounded
                        : Icons.check_circle_outline_rounded,
                    size: 16,
                    color: alarmColor,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        hasAlarm ? 'ALARM ACTIVE' : 'NO ACTIVE ALARM',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: hasAlarm ? alarmColor : palette.textPrimary,
                        ),
                      ),
                      Text(
                        hasAlarm ? 'Hardware threshold' : 'Parameters nominal',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: palette.surfaceWell,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: palette.border),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: mpuColor.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(Icons.memory_rounded, size: 16, color: mpuColor),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        mpuReady ? 'MPU6050 READY' : 'MPU6050 ERROR',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: mpuReady ? palette.textPrimary : mpuColor,
                        ),
                      ),
                      Text(
                        mpuReady ? 'IMU calibrated' : 'Check IMU wiring',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _HomeSensorDashboardGrid extends StatelessWidget {
  final Map<String, dynamic> data;
  final HelmindPalette palette;

  const _HomeSensorDashboardGrid({
    required this.data,
    required this.palette,
  });

  double _indicatorProgress(HelmindSensorSpec spec, double? val) {
    if (val == null) return 0.0;
    switch (spec.id) {
      case HelmindSensorId.temperature:
        return (val / 60.0).clamp(0.05, 1.0);
      case HelmindSensorId.humidity:
        return (val / 100.0).clamp(0.05, 1.0);
      case HelmindSensorId.gas:
        return (val / 1023.0).clamp(0.05, 1.0);
      case HelmindSensorId.acceleration:
        return (val / 25.0).clamp(0.05, 1.0);
      case HelmindSensorId.gyroscope:
        return (val / 250.0).clamp(0.05, 1.0);
      case HelmindSensorId.heartRate:
        return ((val - 40.0) / 140.0).clamp(0.05, 1.0);
      case HelmindSensorId.spo2:
        return ((val - 70.0) / 30.0).clamp(0.05, 1.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        const double spacing = 10;
        final double halfWidth = (constraints.maxWidth - spacing) / 2;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: helmindSensors.asMap().entries.map((entry) {
            final int idx = entry.key;
            final HelmindSensorSpec spec = entry.value;
            final bool isLastOdd =
                idx == helmindSensors.length - 1 && helmindSensors.length.isOdd;
            final double? numeric = spec.readValue(data);

            return SizedBox(
              width: isLastOdd ? constraints.maxWidth : halfWidth,
              child: _RichSensorTile(
                spec: spec,
                valueText: spec.formatValue(data),
                progress: _indicatorProgress(spec, numeric),
                palette: palette,
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

class _RichSensorTile extends StatelessWidget {
  final HelmindSensorSpec spec;
  final String valueText;
  final double progress;
  final HelmindPalette palette;

  const _RichSensorTile({
    required this.spec,
    required this.valueText,
    required this.progress,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final String label = spec.sourceTag != null
        ? '${spec.label} (${spec.sourceTag})'
        : spec.label;

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: palette.surfaceWell,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: spec.accentColor.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(spec.icon, color: spec.accentColor, size: 15),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: palette.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Flexible(
                child: Text(
                  valueText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                    color: palette.textPrimary,
                    fontFeatures: AppTextStyles.tabular,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                spec.unit,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 3.5,
              backgroundColor: palette.isLight
                  ? const Color(0xFFE6EAF2)
                  : Colors.white.withValues(alpha: 0.07),
              valueColor: AlwaysStoppedAnimation<Color>(spec.accentColor),
            ),
          ),
        ],
      ),
    );
  }
}
