import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_spacing.dart';
import '../core/theme/app_typography.dart';

/// Small rounded label on images and cards ("New", "-15%", "Featured Edit").
class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.background = AppColors.yellow, this.foreground = AppColors.onYellow});

  const Tag.sale(this.text, {super.key})
      : background = AppColors.primary,
        foreground = AppColors.onPrimary;

  const Tag.lavender(this.text, {super.key})
      : background = AppColors.secondaryContainer,
        foreground = AppColors.onSecondaryContainer;

  final String text;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: Gap.xs),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(Radii.full)),
      child: Text(text, style: AppText.labelSm.copyWith(color: foreground)),
    );
  }
}

/// Category / option pill. Selected = coral fill; otherwise white with a hairline border.
class PillChip extends StatelessWidget {
  const PillChip({super.key, required this.label, this.selected = false, this.onTap, this.icon, this.iconColor, this.enabled = true});

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;
  final Color? iconColor;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.onPrimary : (enabled ? AppColors.onSurface : AppColors.onSurfaceVariant.withValues(alpha: 0.5));
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      child: AnimatedContainer(
        duration: Motion.stateChange,
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.surfaceLowest,
          borderRadius: BorderRadius.circular(Radii.full),
          border: Border.all(color: selected ? AppColors.primary : AppColors.outlineVariant),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(Radii.full),
            onTap: enabled ? onTap : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.sm),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (icon != null) ...[Icon(icon, size: 18, color: selected ? fg : (iconColor ?? fg)), const SizedBox(width: Gap.xs)],
                Text(label, style: AppText.labelMd.copyWith(color: fg, decoration: enabled ? null : TextDecoration.lineThrough)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Removable/toggle filter chip ("In Stock", "Under UGX 120k").
class FilterTag extends StatelessWidget {
  const FilterTag({super.key, required this.label, required this.onTap, this.tone = FilterTone.neutral});

  final String label;
  final VoidCallback onTap;
  final FilterTone tone;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, border) = switch (tone) {
      FilterTone.coral => (AppColors.primaryContainer, AppColors.onPrimaryContainer, AppColors.primaryContainer),
      FilterTone.lavender => (AppColors.secondaryContainer, AppColors.onSecondaryContainer, AppColors.secondaryContainer),
      FilterTone.neutral => (AppColors.surfaceLowest, AppColors.onSurface, AppColors.outlineVariant),
    };
    return Material(
      color: bg,
      shape: StadiumBorder(side: BorderSide(color: border)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: Gap.xs + 2),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(label, style: AppText.labelSm.copyWith(color: fg)),
            if (tone != FilterTone.neutral) ...[const SizedBox(width: 4), Icon(Icons.close_rounded, size: 14, color: fg)],
          ]),
        ),
      ),
    );
  }
}

enum FilterTone { coral, lavender, neutral }
