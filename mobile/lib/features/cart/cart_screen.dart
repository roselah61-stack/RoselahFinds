import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../models/shopping.dart';
import '../../providers/catalogue_providers.dart';
import '../../providers/shop_providers.dart';
import '../../widgets/app_image.dart';
import '../../widgets/brand_header.dart';
import '../../widgets/buttons.dart';
import '../../widgets/form_helpers.dart';
import '../../widgets/quantity_stepper.dart';
import '../../widgets/state_views.dart';

/// Stitch "Your Cart": line items with steppers, then the order summary.
class CartScreen extends ConsumerWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider);
    final settings = ref.watch(storeSettingsProvider).value;

    return Scaffold(
      appBar: const DetailAppBar(title: 'Your Cart'),
      body: cart.when(
        skipLoadingOnReload: true,
        loading: () => const LoadingView(label: 'Loading your cart'),
        error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(cartProvider)),
        data: (c) {
          if (c.isEmpty) {
            return EmptyState(
              icon: Icons.shopping_bag_outlined,
              title: 'Your cart is empty',
              message: 'Find something you love and it will wait for you here.',
              actionLabel: 'Start Shopping',
              onAction: () => context.go('/home'),
            );
          }
          final belowMinimum = settings != null && settings.minimumOrder > 0 && c.subtotal.amount < settings.minimumOrder;
          return Column(children: [
            Expanded(
              child: RefreshIndicator(
                color: AppColors.primary,
                onRefresh: () => ref.read(cartProvider.notifier).refresh(),
                child: ListView(padding: const EdgeInsets.all(Gap.page), children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Expanded(child: Semantics(header: true, child: Text('Your Cart', style: AppText.headlineLg))),
                    Text(c.itemCount == 1 ? '1 item' : '${c.itemCount} items', style: AppText.bodyMd.copyWith(color: AppColors.onSurfaceVariant)),
                  ]),
                  const SizedBox(height: Gap.lg),
                  for (final line in c.items) ...[_CartRow(line: line), const SizedBox(height: Gap.md)],
                  const SizedBox(height: Gap.md),
                  SurfaceCard(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Order Summary', style: AppText.headlineSm),
                      const SizedBox(height: Gap.md),
                      SummaryRow('Subtotal', c.subtotal.formatted),
                      if (c.discountTotal.amount > 0) SummaryRow('Savings', '- ${c.discountTotal.formatted}', valueColor: AppColors.success),
                      const SummaryRow('Delivery', 'Calculated at checkout'),
                      const Divider(height: Gap.xl),
                      SummaryRow('Total', c.total.formatted, emphasis: true),
                    ]),
                  ),
                  if (belowMinimum) ...[
                    const SizedBox(height: Gap.md),
                    FormErrorBanner('The minimum order is ${formatUgx(settings.minimumOrder)}. Add a little more to check out.'),
                  ],
                ]),
              ),
            ),
            StickyActionBar(
              child: PrimaryButton(
                label: 'Proceed to Checkout',
                icon: Icons.arrow_forward_rounded,
                onPressed: c.canCheckout && !belowMinimum ? () => context.push('/checkout') : null,
              ),
            ),
          ]);
        },
      ),
    );
  }
}

class _CartRow extends ConsumerStatefulWidget {
  const _CartRow({required this.line});
  final CartLine line;

  @override
  ConsumerState<_CartRow> createState() => _CartRowState();
}

class _CartRowState extends ConsumerState<_CartRow> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() f) async {
    setState(() => _busy = true);
    try {
      await f();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.line;
    final notifier = ref.read(cartProvider.notifier);
    return SurfaceCard(
      padding: const EdgeInsets.all(Gap.md),
      borderColor: l.issue != null ? AppColors.error : AppColors.outlineVariant,
      child: Column(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          GestureDetector(
            onTap: () => context.push('/product/${l.productSlug}'),
            child: ExcludeSemantics(child: AppImage(l.imageUrl, width: 80, height: 80, radius: Radii.md)),
          ),
          const SizedBox(width: Gap.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Text(l.name, style: AppText.titleMd, maxLines: 2, overflow: TextOverflow.ellipsis)),
                IconButton(
                  tooltip: 'Remove ${l.name}',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.delete_outline_rounded, size: 20, color: AppColors.onSurfaceVariant),
                  onPressed: _busy ? null : () => _run(() => notifier.remove(l)),
                ),
              ]),
              if (l.variant != null) Text(l.variant!, style: AppText.bodySm),
              const SizedBox(height: Gap.sm),
              Row(children: [
                Expanded(child: Text(l.lineTotal.formatted, style: AppText.price(AppText.titleMd.copyWith(color: AppColors.onPrimaryContainer)))),
                QuantityStepper(
                  compact: true,
                  value: l.quantity,
                  max: l.availableQuantity.clamp(1, 20),
                  busy: _busy,
                  onChanged: (q) => _run(() => notifier.setQuantity(l, q)),
                ),
              ]),
            ]),
          ),
        ]),
        if (l.issue != null) ...[
          const SizedBox(height: Gap.sm),
          Row(children: [
            const Icon(Icons.info_outline_rounded, size: 16, color: AppColors.error),
            const SizedBox(width: Gap.xs),
            Expanded(child: Text(l.issue!, style: AppText.bodySm.copyWith(color: AppColors.error))),
          ]),
        ],
      ]),
    );
  }
}
