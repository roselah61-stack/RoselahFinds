import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/network/api_exception.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_spacing.dart';
import '../models/catalogue.dart';
import '../providers/session_provider.dart';
import '../providers/shop_providers.dart';

/// Heart toggle. Guests are sent to sign in first.
class WishlistButton extends ConsumerWidget {
  const WishlistButton({super.key, required this.product, this.size = 32, this.bordered = false});

  final ProductSummary product;
  final double size;
  final bool bordered;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ids = ref.watch(wishlistIdsProvider);
    final signedIn = ref.watch(isSignedInProvider);
    final saved = signedIn ? ids.contains(product.id) : false;

    Future<void> toggle() async {
      if (!signedIn) {
        context.push('/login?from=${Uri.encodeComponent('/product/${product.slug}')}');
        return;
      }
      final messenger = ScaffoldMessenger.of(context);
      try {
        final added = await ref.read(wishlistProvider.notifier).toggle(product);
        messenger.showSnackBar(SnackBar(content: Text(added ? 'Saved to your wishlist' : 'Removed from your wishlist'), duration: const Duration(seconds: 2)));
      } on ApiException catch (e) {
        messenger.showSnackBar(SnackBar(content: Text(e.message)));
      }
    }

    return Semantics(
      button: true,
      toggled: saved,
      label: saved ? 'Remove ${product.name} from wishlist' : 'Save ${product.name} to wishlist',
      child: Material(
        color: AppColors.surfaceLowest,
        shape: CircleBorder(side: bordered ? const BorderSide(color: AppColors.outlineVariant) : BorderSide.none),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: toggle,
          child: SizedBox(
            width: size,
            height: size,
            child: AnimatedSwitcher(
              duration: Motion.stateChange,
              transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
              child: Icon(
                saved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                key: ValueKey(saved),
                size: size * 0.58,
                color: saved ? AppColors.primary : AppColors.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
