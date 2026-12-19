import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'telemetry_cards.dart';

/// Evaluates the ESP32 emergency help request state from `/data` JSON.
class EmergencyHelpEvaluator {
  EmergencyHelpEvaluator._();

  /// Returns `true` only when the helmet is online, [data] is non-null, and
  /// either `help_requested == true` or `help_status == "NEED_HELP"`.
  static bool isHelpRequested(
    Map<String, dynamic>? data, {
    required bool isOnline,
  }) {
    if (!isOnline || data == null) return false;

    if (data['help_requested'] == true) {
      return true;
    }

    final dynamic rawStatus = data['help_status'];
    if (rawStatus is String &&
        rawStatus.trim().toUpperCase() == 'NEED_HELP') {
      return true;
    }

    return false;
  }
}

/// Displays the **Emergency Help Request** section on the Device Details UI.
///
/// Reflects the ESP32 physical push-button state (`help_requested` /
/// `help_status`) without implementing button or LED control in Flutter.
class EmergencyHelpSection extends StatelessWidget {
  final Map<String, dynamic>? data;
  final bool isOnline;

  const EmergencyHelpSection({
    super.key,
    required this.data,
    required this.isOnline,
  });

  @override
  Widget build(BuildContext context) {
    final HelmindPalette? themePalette =
        Theme.of(context).extension<HelmindPalette>();
    final HelmindPalette palette = themePalette ?? HelmindPalette.dark;

    final bool needHelp = EmergencyHelpEvaluator.isHelpRequested(
      data,
      isOnline: isOnline,
    );

    final Color accentColor = needHelp ? palette.red : palette.textSecondary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Emergency Help Request',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: palette.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: needHelp
                ? palette.red.withValues(alpha: 0.14)
                : palette.surfaceWell,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: needHelp
                  ? palette.red.withValues(alpha: 0.65)
                  : palette.border,
              width: needHelp ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: needHelp
                      ? palette.red.withValues(alpha: 0.18)
                      : palette.surface,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: needHelp
                        ? palette.red.withValues(alpha: 0.35)
                        : palette.border,
                  ),
                ),
                child: Icon(
                  needHelp
                      ? Icons.emergency_rounded
                      : Icons.check_circle_outline_rounded,
                  color: needHelp ? palette.red : palette.textMuted,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      needHelp ? 'NEED HELP' : 'NO ACTIVE HELP REQUEST',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: needHelp ? 14.5 : 13,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.3,
                        color: needHelp ? palette.red : palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      needHelp
                          ? 'Emergency help button activated on helmet'
                          : 'Helmet help button is in normal state',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: needHelp
                            ? palette.red.withValues(alpha: 0.90)
                            : palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: needHelp
                      ? palette.red.withValues(alpha: 0.18)
                      : palette.surface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: needHelp
                        ? palette.red.withValues(alpha: 0.45)
                        : palette.border,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    PulseDot(
                      color: accentColor,
                      size: 6.5,
                      animate: needHelp,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      needHelp ? 'ALERT' : 'NORMAL',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                        color: accentColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
