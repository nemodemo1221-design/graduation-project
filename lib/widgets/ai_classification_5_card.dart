import 'package:flutter/material.dart';

import '../services/ai_prediction_service_5.dart';
import '../theme/app_theme.dart';
import 'telemetry_cards.dart';

/// Displays the independent 5-feature TFLite safety prediction
/// (`env_temp`, `humidity`, `MQ135`, `acc_mag`, `gyro_mag`) without HR/SpO2.
class AiPrediction5Card extends StatelessWidget {
  final AiPrediction5State state;

  const AiPrediction5Card({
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
    final AiPrediction5Result? result = state.result;
    final bool isReady =
        state.status == AiPrediction5Status.ready && result != null;

    final Color accentColor;
    final String pillLabel;
    final bool animateDot;

    switch (state.status) {
      case AiPrediction5Status.initializing:
        accentColor = AppColors.cyan;
        pillLabel = 'LOADING';
        animateDot = true;
      case AiPrediction5Status.waitingForSensorData:
        accentColor = AppColors.slate;
        pillLabel = 'WAITING';
        animateDot = false;
      case AiPrediction5Status.ready:
        final String predicted = result?.predictedLabel ?? '';
        accentColor = colorForLabel(predicted);
        pillLabel = 'READY';
        animateDot = predicted.toLowerCase() == 'red';
      case AiPrediction5Status.error:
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
          accentColor.withValues(alpha: 0.10),
          const Color(0xFF0E131B),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              TintedIconBadge(
                icon: Icons.hub_rounded,
                color: AppColors.cyan,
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
                      'AI Prediction — 5 Sensor Model',
                      style: AppTextStyles.cardTitle,
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Independent 5-feature model (no HR / SpO2)',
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
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.cyan.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: AppColors.cyan.withValues(alpha: 0.28),
                  ),
                ),
                child: Text(
                  '5 SENSORS',
                  style: AppTextStyles.micro.copyWith(
                    color: AppColors.cyan,
                    fontWeight: FontWeight.w700,
                    fontSize: 10,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Model Status: ${state.statusLabel}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.micro.copyWith(
                    color: accentColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (isReady)
            _buildReadyContent(result)
          else if (state.status == AiPrediction5Status.initializing)
            _buildStatusWell(
              icon: Icons.hourglass_top_rounded,
              color: AppColors.cyan,
              title: state.message ?? 'Loading 5-feature AI model...',
              showSpinner: true,
            )
          else if (state.status == AiPrediction5Status.error)
            _buildStatusWell(
              icon: Icons.error_outline_rounded,
              color: AppColors.crimson,
              title: 'Error',
              subtitle: state.message,
            )
          else
            _buildStatusWell(
              icon: Icons.sensors_rounded,
              color: AppColors.slate,
              title: 'Waiting for Sensor Data',
              subtitle: state.invalidFields.isNotEmpty
                  ? 'Missing/invalid: ${state.invalidFields.join(', ')}'
                  : 'Requires env_temp, humidity, MQ135, acc_mag, gyro_mag',
            ),
        ],
      ),
    );
  }

  Widget _buildReadyContent(AiPrediction5Result result) {
    final Color riskColor = colorForLabel(result.predictedLabel);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: AppDecorations.innerWell(
            radius: 12,
            borderColor: riskColor.withValues(alpha: 0.40),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: riskColor,
                  shape: BoxShape.circle,
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: riskColor.withValues(alpha: 0.55),
                      blurRadius: 8,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Predicted Risk Level: ${result.predictedLabelUpper}',
                  style: AppTextStyles.badge.copyWith(
                    color: riskColor,
                    fontSize: 13,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              Text(
                '${result.highestPercentage.toStringAsFixed(1)}%',
                style: AppTextStyles.metricMedium.copyWith(
                  color: riskColor,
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
