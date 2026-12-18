import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_spacing.dart';
import '../core/theme/app_typography.dart';
import '../core/utils/formatters.dart';
import '../models/catalogue.dart';
import 'app_image.dart';
import 'chips.dart';
import 'wishlist_button.dart';

/// Grid product card from the Stitch home / listing screens.
class ProductCard extends ConsumerWidget {
  const ProductCard({super.key, required this.product, this.imageHeight = 160, this.showCategory = true, this.showBadge = true, this.footer});

  final ProductSummary product;
  final double imageHeight;
  final bool showCategory;
  final bool showBadge;
  final Widget? footer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = product;
    final badge = !showBadge
        ? null
        : (p.discountPercent != null && p.discountPercent! > 0)
            ? Tag.sale('-${p.discountPercent}%')
            : (p.inStock == false ? const Tag('Sold out', background: AppColors.surfaceHigh) : null);

    return Semantics(
      button: true,
      label: '${p.name}, ${p.price.formatted}${p.inStock == false ? ', sold out' : ''}',
      child: Material(
        color: AppColors.surfaceLowest,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.lg), side: const BorderSide(color: AppColors.outlineVariant)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push('/product/${p.slug}'),
          child: Padding(
            padding: const EdgeInsets.all(Gap.sm),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                height: imageHeight,
                width: double.infinity,
                child: Stack(fit: StackFit.expand, children: [
                  ExcludeSemantics(child: AppImage(p.imageUrl, radius: Radii.md)),
                  if (badge != null) Positioned(top: 8, left: 8, child: ExcludeSemantics(child: badge)),
                  Positioned(top: 8, right: 8, child: WishlistButton(product: p, size: 28)),
                ]),
              ),
              const SizedBox(height: Gap.sm),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Gap.xs),
                  child: ExcludeSemantics(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p.name, style: AppText.titleSm, maxLines: 2, overflow: TextOverflow.ellipsis),
                      if (showCategory && p.category != null) Text(p.category!.name, style: AppText.bodySm, maxLines: 1),
                      const Spacer(),
                      PriceRow(price: p.price.formatted, original: p.originalPrice?.amount),
                    ]),
                  ),
                ),
              ),
              if (footer != null) ...[const SizedBox(height: Gap.sm), footer!],
            ]),
          ),
        ),
      ),
    );
  }
}

/// "UGX 85,000  105k" with the struck-through original price.
class PriceRow extends StatelessWidget {
  const PriceRow({super.key, required this.price, this.original, this.style});
  final String price;
  final int? original;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Wrap(crossAxisAlignment: WrapCrossAlignment.end, spacing: Gap.xs, children: [
      Text(price, style: AppText.price(style ?? AppText.titleSm)),
      if (original != null)
        Text(compactUgx(original!), style: AppText.price(AppText.bodySm.copyWith(decoration: TextDecoration.lineThrough))),
    ]);
  }
}

/// Narrow card for horizontal "Trending Finds" carousels.
class ProductMiniCard extends StatelessWidget {
  const ProductMiniCard({super.key, required this.product});
  final ProductSummary product;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 160,
      child: Semantics(
        button: true,
        label: '${product.name}, ${product.price.formatted}',
        child: Material(
          color: AppColors.surfaceLowest,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.lg), side: const BorderSide(color: AppColors.outlineVariant)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => context.push('/product/${product.slug}'),
            child: Padding(
              padding: const EdgeInsets.all(Gap.sm),
              child: ExcludeSemantics(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  AppImage(product.imageUrl, height: 128, width: double.infinity, radius: Radii.md),
                  const SizedBox(height: Gap.sm),
                  Text(product.name, style: AppText.titleSm, maxLines: 2, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: Gap.xs),
                  Text(product.price.formatted, style: AppText.price(AppText.titleSm)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Two-column responsive grid used by listing, wishlist and home sections.
class ProductGrid extends StatelessWidget {
  const ProductGrid({super.key, required this.products, this.footerBuilder, this.imageHeight = 160, this.showCategory = true, this.sliver = false});

  final List<ProductSummary> products;
  final Widget Function(ProductSummary)? footerBuilder;
  final double imageHeight;
  final bool showCategory;
  final bool sliver;

  static SliverGridDelegate delegate(BuildContext context, {double imageHeight = 160, bool withFooter = false, bool showCategory = true}) {
    final width = MediaQuery.sizeOf(context).width;
    final columns = width >= 900 ? 4 : (width >= 600 ? 3 : 2);
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final extent = imageHeight + 16 + 8 + (showCategory ? 96 : 78) * textScale.clamp(1, 1.6) + (withFooter ? 48 : 0);
    return SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: columns, mainAxisSpacing: Gap.md, crossAxisSpacing: Gap.md, mainAxisExtent: extent);
  }

  @override
  Widget build(BuildContext context) {
    final d = delegate(context, imageHeight: imageHeight, withFooter: footerBuilder != null, showCategory: showCategory);
    Widget item(BuildContext _, int i) => ProductCard(
          product: products[i],
          imageHeight: imageHeight,
          showCategory: showCategory,
          footer: footerBuilder?.call(products[i]),
        );
    if (sliver) return SliverGrid(delegate: SliverChildBuilderDelegate(item, childCount: products.length), gridDelegate: d);
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      gridDelegate: d,
      itemCount: products.length,
      itemBuilder: item,
    );
  }
}
