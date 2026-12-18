import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../models/catalogue.dart';
import '../../providers/session_provider.dart';
import '../../providers/shop_providers.dart';
import '../../widgets/brand_header.dart';
import '../../widgets/product_card.dart';
import '../../widgets/state_views.dart';

/// Stitch "Saved Wishlist": grid of saved finds, each with an "Add to Cart" button.
class WishlistScreen extends ConsumerWidget {
  const WishlistScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(isSignedInProvider);
    final wishlist = ref.watch(wishlistProvider);

    Widget body;
    if (!signedIn) {
      body = EmptyState(
        icon: Icons.favorite_border_rounded,
        title: 'Save the finds you love',
        message: 'Sign in to keep a wishlist across your devices.',
        actionLabel: 'Sign In',
        onAction: () => context.push('/login?from=%2Fwishlist'),
      );
    } else {
      body = wishlist.when(
        loading: () => const LoadingView(label: 'Loading wishlist'),
        error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(wishlistProvider)),
        data: (items) => RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () => ref.refresh(wishlistProvider.future).catchError((_) => <ProductSummary>[]),
          child: items.isEmpty
              ? ListView(children: [
                  EmptyState(
                    icon: Icons.favorite_border_rounded,
                    title: 'Your wishlist is empty',
                    message: 'Tap the heart on any find to save it here.',
                    actionLabel: 'Start Exploring',
                    onAction: () => context.go('/home'),
                  ),
                ])
              : CustomScrollView(slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(Gap.page, Gap.lg, Gap.page, Gap.lg),
                    sliver: SliverList.list(children: [
                      Semantics(header: true, child: Text('Saved Wishlist', style: AppText.headlineLg)),
                      Text(items.length == 1 ? '1 item' : '${items.length} items', style: AppText.bodyMd.copyWith(color: AppColors.onSurfaceVariant)),
                    ]),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.xl),
                    sliver: ProductGrid(products: items, sliver: true, footerBuilder: (p) => _AddToCartButton(product: p)),
                  ),
                ]),
        ),
      );
    }
    return Scaffold(appBar: const BrandHeader(), body: body);
  }
}

class _AddToCartButton extends ConsumerStatefulWidget {
  const _AddToCartButton({required this.product});
  final ProductSummary product;

  @override
  ConsumerState<_AddToCartButton> createState() => _AddToCartButtonState();
}

class _AddToCartButtonState extends ConsumerState<_AddToCartButton> {
  bool _busy = false;

  Future<void> _add() async {
    final p = widget.product;
    // Products with options need a choice first.
    if (p.hasVariants) {
      context.push('/product/${p.slug}');
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(cartProvider.notifier).add(productId: p.id);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Added ${p.name} to your cart')));
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final soldOut = widget.product.inStock == false;
    return SizedBox(
      width: double.infinity,
      height: 40,
      child: FilledButton(
        style: FilledButton.styleFrom(minimumSize: const Size(0, 40), padding: const EdgeInsets.symmetric(horizontal: Gap.sm)),
        onPressed: soldOut || _busy ? null : _add,
        child: _busy
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : Text(soldOut ? 'Sold out' : (widget.product.hasVariants ? 'Choose options' : 'Add to Cart'), style: AppText.labelMd),
      ),
    );
  }
}
