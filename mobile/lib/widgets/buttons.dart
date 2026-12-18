import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_spacing.dart';
import '../core/theme/app_typography.dart';

/// Round 40px icon button with a hairline border (header actions, back button).
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({super.key, required this.icon, required this.onPressed, required this.tooltip, this.color, this.badge = 0});

  final IconData icon;
  final VoidCallback? onPressed;
  final String tooltip;
  final Color? color;
  final int badge;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: badge > 0 ? '$tooltip, $badge items' : tooltip,
      child: Tooltip(
        message: tooltip,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Material(
              color: AppColors.surfaceLowest,
              shape: const CircleBorder(side: BorderSide(color: AppColors.outlineVariant)),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onPressed,
                child: SizedBox(width: 40, height: 40, child: Icon(icon, size: 20, color: color ?? AppColors.onSurface)),
              ),
            ),
            if (badge > 0)
              Positioned(
                top: -4,
                right: -4,
                child: ExcludeSemantics(
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 16),
                    height: 16,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(Radii.full)),
                    alignment: Alignment.center,
                    child: Text(badge > 99 ? '99+' : '$badge', style: AppText.price(AppText.labelSm.copyWith(fontSize: 10, height: 1))),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Full-width coral pill used for the main action on a screen.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({super.key, required this.label, required this.onPressed, this.icon, this.leadingIcon, this.loading = false, this.expand = true});

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final IconData? leadingIcon;
  final bool loading;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final child = loading
        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: AppColors.onPrimary))
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leadingIcon != null) ...[Icon(leadingIcon, size: 20), const SizedBox(width: Gap.sm)],
              Flexible(child: Text(label, overflow: TextOverflow.ellipsis, style: AppText.price(AppText.labelLg))),
              if (icon != null) ...[const SizedBox(width: Gap.sm), Icon(icon, size: 18)],
            ],
          );
    final button = FilledButton(onPressed: loading ? null : onPressed, child: child);
    return expand ? SizedBox(width: double.infinity, height: 52, child: button) : button;
  }
}

/// White pill with border: secondary actions ("Browse Store", "Filter").
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({super.key, required this.label, required this.onPressed, this.icon, this.expand = true});

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final button = OutlinedButton(
      onPressed: onPressed,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: Gap.xs)],
        Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
      ]),
    );
    return expand ? SizedBox(width: double.infinity, height: 52, child: button) : button;
  }
}

/// Bottom bar that holds the screen's main action above the safe area.
class StickyActionBar extends StatelessWidget {
  const StickyActionBar({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surfaceLowest,
        border: Border(top: BorderSide(color: AppColors.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: Gap.page, vertical: Gap.md), child: child),
      ),
    );
  }
}
