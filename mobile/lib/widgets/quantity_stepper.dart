import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_spacing.dart';
import '../core/theme/app_typography.dart';

/// − 1 + control. [compact] is the cart-row size; the default is the product page size.
class QuantityStepper extends StatelessWidget {
  const QuantityStepper({super.key, required this.value, required this.onChanged, this.min = 1, this.max = 20, this.compact = false, this.busy = false});

  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;
  final bool compact;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final size = compact ? 24.0 : 32.0;
    final icon = compact ? 16.0 : 18.0;
    Widget btn(IconData i, String label, bool enabled, VoidCallback f) => Semantics(
          button: true,
          label: label,
          child: InkResponse(
            onTap: enabled && !busy ? f : null,
            radius: size / 2 + 4,
            child: SizedBox(
              width: size,
              height: size,
              child: Icon(i, size: icon, color: enabled ? AppColors.onSurface : AppColors.outline.withValues(alpha: 0.4)),
            ),
          ),
        );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: Gap.xs),
      decoration: BoxDecoration(
        color: compact ? AppColors.surfaceLow : AppColors.surfaceLowest,
        borderRadius: BorderRadius.circular(Radii.full),
        border: compact ? Border.all(color: AppColors.outlineVariant) : Border.all(color: AppColors.outlineVariant),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        btn(Icons.remove_rounded, 'Decrease quantity', value > min, () => onChanged(value - 1)),
        SizedBox(width: compact ? Gap.sm : Gap.md),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 20),
          child: Text('$value', textAlign: TextAlign.center, style: AppText.price(compact ? AppText.labelMd : AppText.titleMd), semanticsLabel: 'Quantity $value'),
        ),
        SizedBox(width: compact ? Gap.sm : Gap.md),
        btn(Icons.add_rounded, 'Increase quantity', value < max, () => onChanged(value + 1)),
      ]),
    );
  }
}
