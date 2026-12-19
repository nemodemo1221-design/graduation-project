import 'package:flutter/material.dart';

import '../services/ai_prediction_service.dart';
import '../theme/app_theme.dart';
import 'telemetry_cards.dart';

/// Displays the real-time 3-class TinyML safety classification received from
/// the ESP32 and all three probabilities (Green, Red, Yellow).
class AiClassificationCard extends StatelessWidget {
  final AiPredictionState state;

  const AiClassificationCard({
    super.key,
    required this.state,
  });

  static Color colorForLabel(String label) {
    switch (label.toLowerCase()) {
      case 'green':
        return const Color(0xFF22C55E);
      case 'red':
        return const Color(0xFFEF4444);
      case 'yellow':
        return const Color(0xFFFACC15);
      default:
        return AppColors.cyan;
    }
  }

  static String displayNameForLabel(String label) {
    if (label.isEmpty) return label;
    final String lower = label.toLowerCase();
    return '${lower[0].toUpperCase()}${lower.substring(1)}';
  }

  @override
  Widget build(BuildContext context) {
    final AiPredictionResult? result = state.result;
    final bool hasPrediction =
        state.status == AiPredictionStatus.predicted && result != null;

    final Color accentColor;
    final String pillLabel;
    final bool animateDot;

    switch (state.status) {
      case AiPredictionStatus.initializing:
        accentColor = AppColors.cyan;
        pillLabel = 'LOADING';
        animateDot = true;
      case AiPredictionStatus.waitingForValidData:
        accentColor = AppColors.slate;
        pillLabel = 'WAITING';
        animateDot = false;
      case AiPredictionStatus.predicted:
        final String predicted = result?.predictedLabel ?? '';
        accentColor = colorForLabel(predicted);
        pillLabel = predicted.toUpperCase();
        animateDot = predicted.toLowerCase() == 'red';
      case AiPredictionStatus.error:
        accentColor = AppColors.crimson;
        pillLabel = 'ERROR';
        animateDot = false;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: AppDecorations.card(
        radius: 18,
        borderColor: accentColor.withValues(alpha: 0.34),
        gradientColors: <Color>[
          accentColor.withValues(alpha: 0.12),
          const Color(0xFF0E131B),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              TintedIconBadge(
                icon: Icons.psychology_rounded,
                color: accentColor,
                size: 36,
                iconSize: 20,
                radius: 11,
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'AI Classification',
                      style: AppTextStyles.cardTitle,
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Neural network safety probabilities',
                      style: AppTextStyles.micro,
                    ),
                  ],
                ),
              ),
              StatusPill(
                label: pillLabel,
                color: accentColor,
                animateDot: animateDot,
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (hasPrediction)
            _buildPredictionContent(result)
          else if (state.status == AiPredictionStatus.initializing)
            _buildStatusWell(
              icon: Icons.hourglass_top_rounded,
              color: AppColors.cyan,
              title: state.message ?? 'Loading AI safety model...',
              showSpinner: true,
            )
          else if (state.status == AiPredictionStatus.error)
            _buildStatusWell(
              icon: Icons.error_outline_rounded,
              color: AppColors.crimson,
              title: state.message ?? 'AI prediction error',
            )
          else
            _buildStatusWell(
              icon: Icons.sensors_rounded,
              color: AppColors.slate,
              title: state.message ?? 'Waiting for valid sensor readings...',
              subtitle: state.invalidFields.isNotEmpty
                  ? 'Missing/invalid: ${state.invalidFields.join(', ')}'
                  : null,
            ),
        ],
      ),
    );
  }

  Widget _buildPredictionContent(AiPredictionResult result) {
    final Color alertColor = colorForLabel(result.predictedLabel);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: AppDecorations.innerWell(
            radius: 12,
            borderColor: alertColor.withValues(alpha: 0.40),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: alertColor,
                  shape: BoxShape.circle,
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: alertColor.withValues(alpha: 0.55),
                      blurRadius: 8,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Current AI Alert: ${result.predictedLabelUpper}',
                  style: AppTextStyles.badge.copyWith(
                    color: alertColor,
                    fontSize: 13,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              Text(
                '${result.highestPercentage.toStringAsFixed(1)}%',
                style: AppTextStyles.metricMedium.copyWith(
                  color: alertColor,
                  fontSize: 15,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        ...List<Widget>.generate(result.labels.length, (int index) {
          final String label = result.labels[index];
          final double pct = result.percentageFor(label);
          final double progress = (pct / 100.0).clamp(0.0, 1.0);
          final Color barColor = colorForLabel(label);
          final bool isTop =
              label.toLowerCase() == result.predictedLabel.toLowerCase();

          return Padding(
            padding: EdgeInsets.only(
              bottom: index == result.labels.length - 1 ? 0 : 11,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: barColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      displayNameForLabel(label),
                      style: AppTextStyles.caption.copyWith(
                        color: isTop
                            ? AppColors.textPrimary
                            : AppColors.textSecondary,
                        fontWeight: isTop ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${pct.toStringAsFixed(1)}%',
                      style: AppTextStyles.caption.copyWith(
                        color: barColor,
                        fontWeight: FontWeight.w700,
                        fontFeatures: AppTextStyles.tabular,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 7,
                    backgroundColor: Colors.white.withValues(alpha: 0.08),
                    valueColor: AlwaysStoppedAnimation<Color>(barColor),
                  ),
                ),
              ],
            ),
          );
        }),
        if (result.inferenceTimeUs != null) ...<Widget>[
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              const Icon(
                Icons.timer_outlined,
                size: 13,
                color: AppColors.textMuted,
              ),
              const SizedBox(width: 5),
              Text(
                'Inference time: ${result.inferenceTimeUs} µs',
                style: AppTextStyles.micro.copyWith(
                  color: AppColors.textSecondary,
                  fontFeatures: AppTextStyles.tabular,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildStatusWell({
    required IconData icon,
    required Color color,
    required String title,
    String? subtitle,
    bool showSpinner = false,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: AppDecorations.innerWell(
        radius: 12,
        borderColor: color.withValues(alpha: 0.25),
      ),
      child: Row(
        children: <Widget>[
          if (showSpinner)
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: color,
              ),
            )
          else
            Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (subtitle != null) ...<Widget>[
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: AppTextStyles.micro.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
