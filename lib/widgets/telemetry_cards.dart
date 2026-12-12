import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Animated pulsing indicator dot for live telemetry and connection status.
class PulseDot extends StatefulWidget {
  final Color color;
  final double size;
  final bool animate;

  const PulseDot({
    super.key,
    required this.color,
    this.size = 8,
    this.animate = true,
  });

  @override
  State<PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    if (widget.animate) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant PulseDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.animate && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.animate) {
      return Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          color: widget.color,
          shape: BoxShape.circle,
        ),
      );
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final double glow = 0.25 + (_controller.value * 0.45);
        return Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            color: widget.color,
            shape: BoxShape.circle,
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: widget.color.withValues(alpha: glow),
                blurRadius: 6 + (_controller.value * 5),
                spreadRadius: 1,
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Compact pill status badge with subtle border and optional live dot.
class StatusPill extends StatelessWidget {
  final String label;
  final Color color;
  final bool showDot;
  final bool animateDot;

  const StatusPill({
    super.key,
    required this.label,
    required this.color,
    this.showDot = true,
    this.animateDot = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (showDot) ...<Widget>[
            PulseDot(color: color, size: 7, animate: animateDot),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: AppTextStyles.badge.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}

/// Rounded square icon badge tinted with the metric accent color.
class TintedIconBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  final double iconSize;
  final double radius;

  const TintedIconBadge({
    super.key,
    required this.icon,
    required this.color,
    this.size = 38,
    this.iconSize = 20,
    this.radius = 12,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Icon(icon, color: color, size: iconSize),
    );
  }
}

/// Hero telemetry card inspired by the reference wellness score card.
/// Displays 100% real connection, safety alarm, and heart-rate data.
class HeroHelmetCard extends StatelessWidget {
  final bool isLoading;
  final bool isOnline;
  final bool hasAlarm;
  final String helmetId;
  final String? ipAddress;
  final Map<String, dynamic>? data;
  final VoidCallback? onInspectTap;

  const HeroHelmetCard({
    super.key,
    required this.isLoading,
    required this.isOnline,
    required this.hasAlarm,
    required this.helmetId,
    this.ipAddress,
    this.data,
    this.onInspectTap,
  });

  @override
  Widget build(BuildContext context) {
    final dynamic bpmRaw = data?['heart_rate'];
    final double? bpm = bpmRaw is num && bpmRaw > 0 ? bpmRaw.toDouble() : null;
    final bool mpuReady = data?['mpu_ready'] == true;

    final Color accent = isLoading
        ? AppColors.cyan
        : (!isOnline
            ? AppColors.slate
            : (hasAlarm ? AppColors.crimson : AppColors.mint));

    final String titleText = isLoading
        ? 'Scanning Wi-Fi...'
        : (isOnline
            ? (helmetId.isNotEmpty ? helmetId : 'Smart Helmet')
            : 'No Helmet Linked');

    final String statusLabel = isLoading
        ? 'DISCOVERING'
        : (!isOnline
            ? 'OFFLINE'
            : (hasAlarm ? 'ALARM ACTIVE' : 'SYSTEM SAFE'));

    // Real radial arc progress: when online with BPM, maps 40..160 BPM;
    // when online without BPM, shows link active arc; when offline, minimal arc.
    final double arcProgress = isLoading
        ? 0.35
        : (!isOnline
            ? 0.12
            : (bpm != null
                ? ((bpm - 40) / 120).clamp(0.18, 1.0)
                : 0.72));

    final String gaugePrimary = bpm != null
        ? bpm.toStringAsFixed(0)
        : (isOnline ? 'ON' : '--');
    final String gaugeUnit = bpm != null
        ? 'BPM'
        : (isLoading ? 'SCAN' : (isOnline ? 'LINK' : 'WAIT'));

    return GestureDetector(
      onTap: onInspectTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              accent.withValues(alpha: 0.22),
              const Color(0xFF121A24),
              const Color(0xFF0C1118),
            ],
            stops: const <double>[0.0, 0.48, 1.0],
          ),
          border: Border.all(
            color: accent.withValues(alpha: 0.30),
            width: 1,
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: accent.withValues(alpha: 0.10),
              blurRadius: 28,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Active Telemetry Unit',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    titleText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.screenTitle.copyWith(fontSize: 22),
                  ),
                  const SizedBox(height: 10),
                  StatusPill(
                    label: statusLabel,
                    color: accent,
                    animateDot: isOnline || isLoading,
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: <Widget>[
                      if (ipAddress != null && ipAddress!.isNotEmpty)
                        _MiniMetaChip(
                          icon: Icons.lan_outlined,
                          label: ipAddress!,
                        ),
                      if (isOnline)
                        _MiniMetaChip(
                          icon: Icons.memory_rounded,
                          label: mpuReady ? 'MPU Ready' : 'MPU Error',
                          color: mpuReady ? AppColors.mint : AppColors.crimson,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            SizedBox(
              width: 108,
              height: 108,
              child: CustomPaint(
                painter: _HeroArcPainter(
                  progress: arcProgress,
                  accentColor: accent,
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        gaugePrimary,
                        style: AppTextStyles.metricLarge.copyWith(
                          fontSize: gaugePrimary.length > 2 ? 26 : 30,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        gaugeUnit,
                        style: AppTextStyles.badge.copyWith(
                          color: accent,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniMetaChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;

  const _MiniMetaChip({
    required this.icon,
    required this.label,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final Color fg = color ?? AppColors.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 12, color: fg),
          const SizedBox(width: 5),
          Text(
            label,
            style: AppTextStyles.micro.copyWith(
              color: fg,
              fontFeatures: AppTextStyles.tabular,
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroArcPainter extends CustomPainter {
  final double progress;
  final Color accentColor;

  _HeroArcPainter({
    required this.progress,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = math.min(size.width, size.height) / 2 - 8;
    const double startAngle = math.pi * 0.78;
    const double sweepTotal = math.pi * 1.44;

    final Paint trackPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;

    final Rect arcRect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawArc(arcRect, startAngle, sweepTotal, false, trackPaint);

    final double activeSweep = sweepTotal * progress.clamp(0.0, 1.0);
    if (activeSweep <= 0) return;

    final Paint glowPaint = Paint()
      ..color = accentColor.withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    canvas.drawArc(arcRect, startAngle, activeSweep, false, glowPaint);

    final Paint activePaint = Paint()
      ..shader = SweepGradient(
        startAngle: startAngle,
        endAngle: startAngle + sweepTotal,
        colors: <Color>[
          accentColor.withValues(alpha: 0.65),
          accentColor,
        ],
      ).createShader(arcRect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(arcRect, startAngle, activeSweep, false, activePaint);
  }

  @override
  bool shouldRepaint(covariant _HeroArcPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.accentColor != accentColor;
  }
}

/// 4-across quick category shortcuts inspired by Screen 1 of the reference.
class QuickNavItem {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const QuickNavItem({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });
}

class QuickNavGrid extends StatelessWidget {
  final List<QuickNavItem> items;

  const QuickNavGrid({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List<Widget>.generate(items.length, (index) {
        final QuickNavItem item = items[index];
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: index == items.length - 1 ? 0 : 10),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: item.onTap,
                borderRadius: BorderRadius.circular(18),
                child: Ink(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: AppDecorations.card(radius: 18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      TintedIconBadge(
                        icon: item.icon,
                        color: item.color,
                        size: 40,
                        iconSize: 20,
                        radius: 13,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        item.label,
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}

/// Circular ring gauge inspired by Screen 2's 4 nutrition macro rings.
class CircularMetricGauge extends StatelessWidget {
  final String label;
  final String valueText;
  final String unit;
  final double progress;
  final Color color;

  const CircularMetricGauge({
    super.key,
    required this.label,
    required this.valueText,
    required this.unit,
    required this.progress,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SizedBox(
          width: 64,
          height: 64,
          child: CustomPaint(
            painter: _RingPainter(progress: progress, color: color),
            child: Center(
              child: Text(
                valueText,
                style: AppTextStyles.metricMedium.copyWith(
                  fontSize: valueText.length > 4 ? 13 : 15,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.caption.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          unit,
          style: AppTextStyles.micro,
        ),
      ],
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final Color color;

  _RingPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = math.min(size.width, size.height) / 2 - 4;
    final Rect rect = Rect.fromCircle(center: center, radius: radius);

    final Paint track = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.5;
    canvas.drawCircle(center, radius, track);

    final double sweep = math.pi * 2 * progress.clamp(0.0, 1.0);
    if (sweep <= 0) return;

    final Paint glow = Paint()
      ..color = color.withValues(alpha: 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawArc(rect, -math.pi / 2, sweep, false, glow);

    final Paint active = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.5
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, -math.pi / 2, sweep, false, active);
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}

/// Preserved public class [StatCard] styled after Screen 1's highlight cards.
class StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const StatCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final int? numeric = int.tryParse(value.trim());
    final int activeBars = numeric == null
        ? 0
        : (numeric > 0 ? 5 : 1);

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: AppDecorations.card(
        borderColor: color.withValues(alpha: 0.22),
        gradientColors: <Color>[
          color.withValues(alpha: 0.11),
          AppColors.surface,
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              TintedIconBadge(
                icon: icon,
                color: color,
                size: 34,
                iconSize: 18,
                radius: 10,
              ),
              const Spacer(),
              // Minimal signal bar aesthetic inspired by Screen 1 & 3 cards.
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List<Widget>.generate(5, (index) {
                  final bool lit = index < activeBars;
                  return Container(
                    width: 3.5,
                    height: 6.0 + (index * 2.5),
                    margin: const EdgeInsets.only(left: 2.5),
                    decoration: BoxDecoration(
                      color: lit
                          ? color.withValues(alpha: 0.85)
                          : Colors.white.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  );
                }),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            value,
            style: AppTextStyles.metricLarge.copyWith(fontSize: 28),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.caption,
          ),
        ],
      ),
    );
  }
}

/// Preserved public class [SensorTile] styled after Screen 3's dark metric tiles.
class SensorTile extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final String? subtitle;

  const SensorTile({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppDecorations.card(
        radius: 16,
        borderColor: color.withValues(alpha: 0.20),
        gradientColors: <Color>[
          color.withValues(alpha: 0.08),
          AppColors.surfaceWell,
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              TintedIconBadge(
                icon: icon,
                color: color,
                size: 32,
                iconSize: 17,
                radius: 10,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.metricMedium.copyWith(fontSize: 19),
          ),
          if (subtitle != null) ...<Widget>[
            const SizedBox(height: 3),
            Text(
              subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.micro,
            ),
          ],
        ],
      ),
    );
  }
}

/// Glowing teal status banner inspired by the "AI Health Coach" card in Screen 1.
class SystemStatusBanner extends StatelessWidget {
  final bool isLoading;
  final bool isOnline;
  final String? ipAddress;
  final VoidCallback? onTap;

  const SystemStatusBanner({
    super.key,
    required this.isLoading,
    required this.isOnline,
    this.ipAddress,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color accent = isLoading
        ? AppColors.cyan
        : (isOnline ? AppColors.mint : AppColors.slate);

    final String statusText = isLoading
        ? 'LOADING'
        : (isOnline ? 'ONLINE' : 'OFFLINE');

    final String subtitleText = isOnline
        ? (ipAddress != null && ipAddress!.isNotEmpty
            ? 'Helmet connected successfully ($ipAddress)'
            : 'Helmet connected successfully')
        : 'Waiting for helmet connection';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Ink(
          padding: const EdgeInsets.all(16),
          decoration: AppDecorations.card(
            radius: 20,
            borderColor: accent.withValues(alpha: 0.34),
            gradientColors: <Color>[
              accent.withValues(alpha: 0.16),
              const Color(0xFF0D141C),
            ],
          ),
          child: Row(
            children: <Widget>[
              TintedIconBadge(
                icon: isOnline ? Icons.wifi_rounded : Icons.wifi_off_rounded,
                color: accent,
                size: 46,
                iconSize: 23,
                radius: 14,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'System Status',
                      style: AppTextStyles.cardTitle,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitleText,
                      style: AppTextStyles.caption,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              StatusPill(
                label: statusText,
                color: accent,
                animateDot: isOnline || isLoading,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Atmospheric empty state when no helmet is currently connected.
class OfflineRadarCard extends StatefulWidget {
  final String title;
  final String subtitle;

  const OfflineRadarCard({
    super.key,
    this.title = 'No Helmets Connected',
    this.subtitle = 'Waiting for helmet connection...',
  });

  @override
  State<OfflineRadarCard> createState() => _OfflineRadarCardState();
}

class _OfflineRadarCardState extends State<OfflineRadarCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      decoration: AppDecorations.card(radius: 20),
      child: Column(
        children: <Widget>[
          SizedBox(
            width: 84,
            height: 84,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                return Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    Container(
                      width: 48 + (_controller.value * 34),
                      height: 48 + (_controller.value * 34),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.cyan
                              .withValues(alpha: (1 - _controller.value) * 0.45),
                          width: 1.5,
                        ),
                      ),
                    ),
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: AppColors.cyan.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.cyan.withValues(alpha: 0.30),
                        ),
                      ),
                      child: const Icon(
                        Icons.sensors_off_rounded,
                        size: 26,
                        color: AppColors.cyan,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          Text(
            widget.title,
            style: AppTextStyles.sectionTitle.copyWith(fontSize: 17),
          ),
          const SizedBox(height: 6),
          Text(
            widget.subtitle,
            textAlign: TextAlign.center,
            style: AppTextStyles.subtitle,
          ),
          const SizedBox(height: 14),
          const StatusPill(
            label: 'UDP 4211 LISTENING',
            color: AppColors.cyan,
            animateDot: true,
          ),
        ],
      ),
    );
  }
}

/// Subtle dark shimmer loading card shown during initial discovery.
class LoadingSkeletonCard extends StatefulWidget {
  const LoadingSkeletonCard({super.key});

  @override
  State<LoadingSkeletonCard> createState() => _LoadingSkeletonCardState();
}

class _LoadingSkeletonCardState extends State<LoadingSkeletonCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final double alpha = 0.05 + (_controller.value * 0.07);
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: AppDecorations.card(radius: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: alpha),
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Container(
                          height: 14,
                          width: 140,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: alpha),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          height: 10,
                          width: 90,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: alpha),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(
                height: 76,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: alpha),
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              const SizedBox(height: 14),
              const Row(
                children: <Widget>[
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 10),
                  Text(
                    'Searching local Wi-Fi for Smart Helmet...',
                    style: AppTextStyles.caption,
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
