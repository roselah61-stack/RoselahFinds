import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../models/catalogue.dart';
import '../../providers/catalogue_providers.dart';
import '../../providers/session_provider.dart';
import '../../providers/shop_providers.dart';
import '../../widgets/app_image.dart';
import '../../widgets/brand_header.dart';
import '../../widgets/buttons.dart';
import '../../widgets/chips.dart';
import '../../widgets/product_card.dart';
import '../../widgets/quantity_stepper.dart';
import '../../widgets/section_header.dart';
import '../../widgets/state_views.dart';
import '../../widgets/wishlist_button.dart';

/// Stitch "Product Details".
class ProductDetailsScreen extends ConsumerWidget {
  const ProductDetailsScreen({super.key, required this.slug});
  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final product = ref.watch(productDetailProvider(slug));
    final p = product.value;
    return Scaffold(
      appBar: DetailAppBar(
        title: 'Product Details',
        trailing: p == null ? null : WishlistButton(product: summaryOf(p), size: 40, bordered: true),
      ),
      body: product.when(
        loading: () => const LoadingView(label: 'Loading product'),
        error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(productDetailProvider(slug))),
        data: (p) => _ProductBody(product: p),
      ),
    );
  }
}

ProductSummary summaryOf(ProductDetail p) => ProductSummary(
      id: p.id,
      name: p.name,
      slug: p.slug,
      price: p.price,
      originalPrice: p.originalPrice,
      discountPercent: p.discountPercent,
      imageUrl: p.images.isEmpty ? null : p.images.first,
      category: p.category,
      inStock: p.inStock,
      inWishlist: p.inWishlist,
      hasVariants: p.hasVariants,
    );

class _ProductBody extends ConsumerStatefulWidget {
  const _ProductBody({required this.product});
  final ProductDetail product;

  @override
  ConsumerState<_ProductBody> createState() => _ProductBodyState();
}

class _ProductBodyState extends ConsumerState<_ProductBody> {
  late Map<String, String> _chosen;
  int _qty = 1;
  int _image = 0;
  bool _adding = false;

  ProductDetail get p => widget.product;

  @override
  void initState() {
    super.initState();
    final start = p.variants.where((v) => v.inStock).firstOrNull ?? p.variants.where((v) => v.isDefault).firstOrNull ?? p.variants.firstOrNull;
    _chosen = Map.of(start?.options ?? const {});
  }

  ProductVariant? get _variant => p.variantFor(_chosen);

  /// A value is offered when at least one in-stock variant has it. Choosing it moves the
  /// other options to a matching combination if needed (see [_choose]).
  bool _available(String option, String value) => p.variants.any((v) => v.inStock && v.options[option] == value);

  void _choose(String option, String value) {
    setState(() {
      _chosen[option] = value;
      // If the combination doesn't exist, move the other options to the first in-stock match.
      if (p.variantFor(_chosen)?.inStock != true) {
        final match = p.variants.where((v) => v.options[option] == value && v.inStock).firstOrNull ?? p.variants.where((v) => v.options[option] == value).firstOrNull;
        if (match != null) _chosen = Map.of(match.options);
      }
      final max = _variant?.availableQuantity ?? 1;
      if (_qty > max) _qty = max < 1 ? 1 : max;
    });
  }

  Future<void> _addToCart() async {
    final v = _variant;
    if (v == null) return;
    if (!ref.read(isSignedInProvider)) {
      context.push('/login?from=${Uri.encodeComponent('/product/${p.slug}')}');
      return;
    }
    setState(() => _adding = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(cartProvider.notifier).add(variantId: v.id, quantity: _qty);
      messenger.showSnackBar(SnackBar(
        content: Text('Added ${p.name} to your cart'),
        action: SnackBarAction(label: 'View cart', onPressed: () => context.push('/cart')),
        persist: false, // a snackbar with an action would otherwise stay until dismissed
      ));
    } catch (e) {
      if (mounted) showError(context, e);
      ref.invalidate(productDetailProvider(p.slug)); // stock may have changed
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = _variant;
    final price = v?.price ?? p.price;
    final original = v != null ? v.originalPrice : p.originalPrice;
    final inStock = v?.inStock ?? false;
    final stockLabel = v == null
        ? 'Choose options'
        : !inStock
            ? 'Sold out'
            : v.lowStock
                ? 'In Stock • ${v.availableQuantity} left'
                : 'In Stock';
    final trail = [p.category?.name, if (p.collections.isNotEmpty) p.collections.first.name].whereType<String>().join(' • ');

    return Column(children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.all(Gap.page), children: [
          // Gallery
          Container(
            height: 288,
            decoration: BoxDecoration(color: AppColors.cream, borderRadius: BorderRadius.circular(Radii.xl)),
            clipBehavior: Clip.antiAlias,
            child: Stack(children: [
              PageView.builder(
                itemCount: p.images.isEmpty ? 1 : p.images.length,
                onPageChanged: (i) => setState(() => _image = i),
                itemBuilder: (_, i) => AppImage(
                  p.images.isEmpty ? null : p.images[i],
                  fit: BoxFit.contain,
                  semanticLabel: '${p.name}, photo ${i + 1} of ${p.images.length}',
                ),
              ),
              Positioned(
                left: 12,
                bottom: 12,
                child: inStock ? Tag.lavender(stockLabel) : Tag(stockLabel, background: AppColors.surfaceHigh),
              ),
              if (p.discountPercent != null && p.discountPercent! > 0) Positioned(top: 12, left: 12, child: Tag.sale('-${p.discountPercent}%')),
              if (p.images.length > 1)
                Positioned(
                  right: 12,
                  bottom: 16,
                  child: ExcludeSemantics(
                    child: Row(children: [
                      for (var i = 0; i < p.images.length; i++)
                        AnimatedContainer(
                          duration: Motion.stateChange,
                          margin: const EdgeInsets.only(left: 4),
                          width: i == _image ? 16 : 6,
                          height: 6,
                          decoration: BoxDecoration(color: i == _image ? AppColors.primary : AppColors.outlineVariant, borderRadius: BorderRadius.circular(Radii.full)),
                        ),
                    ]),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: Gap.lg),
          Row(children: [
            if (trail.isNotEmpty) Expanded(child: Text(trail, style: AppText.labelMd.copyWith(color: AppColors.onSurfaceVariant))) else const Spacer(),
            if (v != null) Text('SKU: ${v.sku}', style: AppText.mono),
          ]),
          const SizedBox(height: Gap.sm),
          Semantics(header: true, child: Text(p.name, style: AppText.headlineLg)),
          const SizedBox(height: Gap.sm),
          Wrap(crossAxisAlignment: WrapCrossAlignment.end, spacing: Gap.sm, children: [
            Text(price.formatted, style: AppText.price(AppText.headlineMd.copyWith(color: AppColors.onPrimaryContainer))),
            if (original != null) Text(original.formatted, style: AppText.price(AppText.bodyMd.copyWith(color: AppColors.onSurfaceVariant, decoration: TextDecoration.lineThrough))),
          ]),
          if (p.ratingCount > 0) ...[
            const SizedBox(height: Gap.xs),
            Row(children: [
              const Icon(Icons.star_rounded, size: 18, color: AppColors.yellow),
              const SizedBox(width: 4),
              Text('${p.ratingAverage?.toStringAsFixed(1)} (${p.ratingCount} reviews)', style: AppText.bodySm),
            ]),
          ],
          for (final o in p.options) ...[
            const SizedBox(height: Gap.xl),
            Row(children: [
              Expanded(child: Text(o.name, style: AppText.titleSm)),
              Text(_chosen[o.name] ?? 'Choose', style: AppText.bodySm),
            ]),
            const SizedBox(height: Gap.sm),
            Wrap(spacing: Gap.sm, runSpacing: Gap.sm, children: [
              for (final value in o.values)
                PillChip(
                  label: value,
                  selected: _chosen[o.name] == value,
                  enabled: _available(o.name, value) || _chosen[o.name] == value,
                  onTap: () => _choose(o.name, value),
                ),
            ]),
          ],
          const SizedBox(height: Gap.xl),
          Container(
            padding: const EdgeInsets.symmetric(vertical: Gap.md),
            decoration: const BoxDecoration(border: Border.symmetric(horizontal: BorderSide(color: AppColors.outlineVariant))),
            child: Row(children: [
              Expanded(child: Text('Quantity', style: AppText.titleSm)),
              QuantityStepper(
                value: _qty,
                max: (v?.availableQuantity ?? 1).clamp(1, 20),
                onChanged: inStock ? (q) => setState(() => _qty = q) : (_) {},
              ),
            ]),
          ),
          if ((p.description ?? p.shortDescription) != null) ...[
            const SizedBox(height: Gap.xl),
            Text('About this find', style: AppText.headlineSm),
            const SizedBox(height: Gap.sm),
            Text(p.description ?? p.shortDescription!, style: AppText.bodyMd.copyWith(color: AppColors.onSurfaceVariant)),
          ],
          const SizedBox(height: Gap.xl),
          Container(
            padding: const EdgeInsets.all(Gap.lg),
            decoration: BoxDecoration(color: AppColors.surfaceContainer, borderRadius: BorderRadius.circular(Radii.lg)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.local_shipping_outlined, color: AppColors.primary),
              const SizedBox(width: Gap.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Delivery across Uganda', style: AppText.titleSm),
                  const SizedBox(height: 2),
                  Text('Delivery fee depends on your area and is shown at checkout. Pay with mobile money, card or cash on delivery where available.', style: AppText.bodySm),
                ]),
              ),
            ]),
          ),
          if (p.related.isNotEmpty) ...[
            const SizedBox(height: Gap.section),
            const SectionHeader(title: 'You may also love'),
            const SizedBox(height: Gap.md),
            SizedBox(
              height: 232,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: p.related.length,
                separatorBuilder: (_, _) => const SizedBox(width: Gap.md),
                itemBuilder: (_, i) => ProductMiniCard(product: p.related[i]),
              ),
            ),
          ],
          const SizedBox(height: Gap.lg),
        ]),
      ),
      StickyActionBar(
        child: PrimaryButton(
          label: v == null
              ? 'Choose your options'
              : inStock
                  ? 'Add to Cart — ${formatUgx(price.amount * _qty)}'
                  : 'Sold out',
          leadingIcon: inStock ? Icons.shopping_bag_outlined : null,
          loading: _adding,
          onPressed: inStock ? _addToCart : null,
        ),
      ),
    ]);
  }
}
