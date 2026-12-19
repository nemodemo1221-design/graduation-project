import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/theme_controller.dart';

/// Dedicated Theme selection screen offering Light, Dark, and futuristic AI themes.
class ThemeTab extends StatelessWidget {
  final HelmindThemeController controller;

  const ThemeTab({
    super.key,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final HelmindPalette palette = HelmindPalette.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'App Appearance',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Select a visual theme for HELMIND. Your choice is saved automatically.',
            style: TextStyle(
              fontSize: 13,
              color: palette.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          _ThemeOptionCard(
            mode: HelmindThemeMode.light,
            previewPalette: HelmindPalette.light,
            icon: Icons.light_mode_rounded,
            selected: controller.mode == HelmindThemeMode.light,
            activePalette: palette,
            onTap: () => controller.setTheme(HelmindThemeMode.light),
          ),
          const SizedBox(height: 12),
          _ThemeOptionCard(
            mode: HelmindThemeMode.dark,
            previewPalette: HelmindPalette.dark,
            icon: Icons.dark_mode_rounded,
            selected: controller.mode == HelmindThemeMode.dark,
            activePalette: palette,
            onTap: () => controller.setTheme(HelmindThemeMode.dark),
          ),
          const SizedBox(height: 12),
          _ThemeOptionCard(
            mode: HelmindThemeMode.ai,
            previewPalette: HelmindPalette.ai,
            icon: Icons.auto_awesome_rounded,
            selected: controller.mode == HelmindThemeMode.ai,
            activePalette: palette,
            onTap: () => controller.setTheme(HelmindThemeMode.ai),
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: palette.cardDecoration(radius: 16),
            child: Row(
              children: <Widget>[
                Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: palette.primaryAccent,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Visual themes change appearance only. Both the 7-feature and 5-feature AI prediction models remain active in every theme.',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.35,
                      color: palette.textSecondary,
                    ),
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

class _ThemeOptionCard extends StatelessWidget {
  final HelmindThemeMode mode;
  final HelmindPalette previewPalette;
  final IconData icon;
  final bool selected;
  final HelmindPalette activePalette;
  final VoidCallback onTap;

  const _ThemeOptionCard({
    required this.mode,
    required this.previewPalette,
    required this.icon,
    required this.selected,
    required this.activePalette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color accent = previewPalette.primaryAccent;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: activePalette.cardDecoration(
          radius: 20,
          borderColor: selected
              ? accent.withValues(alpha: 0.65)
              : null,
          emphasizeGlow: selected && activePalette.isAi,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    icon,
                    color: accent,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        mode.title,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: activePalette.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        mode.subtitle,
                        style: TextStyle(
                          fontSize: 12,
                          color: activePalette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: selected
                        ? accent.withValues(alpha: 0.16)
                        : activePalette.surfaceWell,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: selected
                          ? accent
                          : activePalette.borderStrong,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      if (selected) ...<Widget>[
                        Icon(Icons.check_circle_rounded, size: 14, color: accent),
                        const SizedBox(width: 5),
                      ],
                      Text(
                        selected ? 'ACTIVE' : 'SELECT',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                          color: selected ? accent : activePalette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _MiniThemePreview(preview: previewPalette),
          ],
        ),
      ),
    );
  }
}

class _MiniThemePreview extends StatelessWidget {
  final HelmindPalette preview;

  const _MiniThemePreview({required this.preview});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: preview.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: preview.border),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: preview.cardDecoration(
                radius: 10,
                pastelTint: preview.primaryAccent,
                emphasizeGlow: preview.isAi,
              ),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: preview.green,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      height: 6,
                      decoration: BoxDecoration(
                        color: preview.primaryAccent.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: preview.cardDecoration(
                radius: 10,
                pastelTint: preview.secondaryAccent,
                emphasizeGlow: preview.isAi,
              ),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: preview.yellow,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      height: 6,
                      decoration: BoxDecoration(
                        color: preview.secondaryAccent.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(99),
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
