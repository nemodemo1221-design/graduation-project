import 'package:flutter/material.dart';

import '../services/ai_prediction_service.dart';
import '../services/ai_prediction_service_5.dart';
import '../theme/app_theme.dart';
import 'telemetry_cards.dart';

/// Theme-aware independent card for the 7-feature AI model with quiet
/// neutral surfaces and restrained informational accents.
class HelmindAi7Card extends StatelessWidget {
  final AiPredictionState state;
  final bool showProbabilityBars;

  const HelmindAi7Card({
    super.key,
    required this.state,
    this.showProbabilityBars = true,
  });

  @override
  Widget build(BuildContext context) {
    final HelmindPalette palette = HelmindPalette.of(context);
    final AiPredictionResult? result = state.result;
    final bool ready =
        state.status == AiPredictionStatus.predicted && result != null;

    final Color accent = ready
        ? palette.riskColor(result.predictedLabel)
        : (state.status == AiPredictionStatus.error
            ? palette.red
            : palette.primaryAccent);

    final String statusText = switch (state.status) {
      AiPredictionStatus.initializing => 'Loading',
      AiPredictionStatus.waitingForValidData => 'Waiting',
      AiPredictionStatus.predicted => 'Ready',
      AiPredictionStatus.error => 'Error',
    };

    return _IndependentAiCardShell(
      title: '7-Feature AI Model',
      subtitle: 'HR • SpO2 • Env • Gas • Motion',
      tagLabel: '7F',
      statusLabel: statusText,
      predictedLabelUpper: ready ? result.predictedLabelUpper : null,
      confidencePercentage: ready ? result.highestPercentage : null,
      inferenceTimeUs: ready ? result.inferenceTimeUs : null,
      labels: result?.labels ?? const <String>['green', 'red', 'yellow'],
      percentageFor: result?.percentageFor,
      fallbackMessage: ready
          ? null
          : (state.message ?? 'Waiting for valid sensor readings...'),
      invalidFields: state.invalidFields,
      accent: accent,
      icon: Icons.psychology_outlined,
      showProbabilityBars: showProbabilityBars,
      animateAlertDot: ready && result.predictedLabel.toLowerCase() == 'red',
      palette: palette,
    );
  }
}

/// Theme-aware independent card for the 5-feature AI model with quiet
/// neutral surfaces and restrained informational accents.
class HelmindAi5Card extends StatelessWidget {
  final AiPrediction5State state;
  final bool showProbabilityBars;

  const HelmindAi5Card({
    super.key,
    required this.state,
    this.showProbabilityBars = true,
  });

  @override
  Widget build(BuildContext context) {
    final HelmindPalette palette = HelmindPalette.of(context);
    final AiPrediction5Result? result = state.result;
    final bool ready =
        state.status == AiPrediction5Status.ready && result != null;

    final Color accent = ready
        ? palette.riskColor(result.predictedLabel)
        : (state.status == AiPrediction5Status.error
            ? palette.red
            : palette.secondaryAccent);

    return _IndependentAiCardShell(
      title: '5-Feature AI Model',
      subtitle: 'Env • Gas • Motion (No HR / SpO2)',
      tagLabel: '5F',
      statusLabel: state.statusLabel,
      predictedLabelUpper: ready ? result.predictedLabelUpper : null,
      confidencePercentage: ready ? result.highestPercentage : null,
      labels: result?.labels ?? const <String>['green', 'red', 'yellow'],
      percentageFor: result?.percentageFor,
      fallbackMessage:
          ready ? null : (state.message ?? 'Waiting for Sensor Data'),
      invalidFields: state.invalidFields,
      accent: accent,
      icon: Icons.hub_outlined,
      showProbabilityBars: showProbabilityBars,
      animateAlertDot: ready && result.predictedLabel.toLowerCase() == 'red',
      palette: palette,
    );
  }
}

class _IndependentAiCardShell extends StatelessWidget {
  final String title;
  final String subtitle;
  final String tagLabel;
  final String statusLabel;
  final String? predictedLabelUpper;
  final double? confidencePercentage;
  final int? inferenceTimeUs;
  final List<String> labels;
  final double Function(String)? percentageFor;
  final String? fallbackMessage;
  final List<String> invalidFields;
  final Color accent;
  final IconData icon;
  final bool showProbabilityBars;
  final bool animateAlertDot;
  final HelmindPalette palette;

  const _IndependentAiCardShell({
    required this.title,
    required this.subtitle,
    required this.tagLabel,
    required this.statusLabel,
    required this.predictedLabelUpper,
    required this.confidencePercentage,
    this.inferenceTimeUs,
    required this.labels,
    required this.percentageFor,
    required this.fallbackMessage,
    required this.invalidFields,
    required this.accent,
    required this.icon,
    required this.showProbabilityBars,
    required this.animateAlertDot,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final bool hasResult = predictedLabelUpper != null &&
        confidencePercentage != null &&
        percentageFor != null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: palette.cardDecoration(
        radius: 18,
        borderColor: palette.border,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: accent, size: 18),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: palette.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: palette.surfaceWell,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: palette.border),
                          ),
                          child: Text(
                            tagLabel,
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: palette.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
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
                      size: 6.5,
                      animate: animateAlertDot,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      statusLabel.toUpperCase(),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (hasResult) ...<Widget>[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: palette.surfaceWell,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: palette.border),
              ),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Class: $predictedLabelUpper',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.3,
                        color: accent,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${confidencePercentage!.toStringAsFixed(1)}%',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                      fontFeatures: AppTextStyles.tabular,
                    ),
                  ),
                ],
              ),
            ),
            if (showProbabilityBars) ...<Widget>[
              const SizedBox(height: 12),
              ...labels.map((String label) {
                final double pct = percentageFor!(label);
                final Color barColor = palette.riskColor(label);
                final String name =
                    '${label[0].toUpperCase()}${label.substring(1).toLowerCase()}';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Text(
                            name,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: palette.textSecondary,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '${pct.toStringAsFixed(1)}%',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: palette.textPrimary,
                              fontFeatures: AppTextStyles.tabular,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: (pct / 100.0).clamp(0.0, 1.0),
                          minHeight: 6,
                          backgroundColor: palette.isLight
                              ? const Color(0xFFEAEEF5)
                              : Colors.white.withValues(alpha: 0.07),
                          valueColor: AlwaysStoppedAnimation<Color>(barColor),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
            if (inferenceTimeUs != null) ...<Widget>[
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Icon(
                    Icons.timer_outlined,
                    size: 13,
                    color: palette.textMuted,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    'Inference time: $inferenceTimeUs µs',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: palette.textSecondary,
                      fontFeatures: AppTextStyles.tabular,
                    ),
                  ),
                ],
              ),
            ],
          ] else ...<Widget>[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: palette.surfaceWell,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: palette.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    fallbackMessage ?? 'Waiting for sensor data...',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: palette.textPrimary,
                    ),
                  ),
                  if (invalidFields.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 3),
                    Text(
                      'Missing/invalid: ${invalidFields.join(', ')}',
                      style: TextStyle(
                        fontSize: 11,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
