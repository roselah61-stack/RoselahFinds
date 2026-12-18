import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/catalogue.dart';
import '../models/shopping.dart';
import 'core_providers.dart';
import 'session_provider.dart';

/// The customer's cart. Totals and stock checks always come from the server.
class CartController extends AsyncNotifier<Cart> {
  @override
  Future<Cart> build() async {
    final signedIn = ref.watch(isSignedInProvider);
    if (!signedIn) return Cart.empty;
    return ref.read(cartServiceProvider).get();
  }

  Future<void> add({int? variantId, int? productId, int quantity = 1}) async {
    state = AsyncData(await ref.read(cartServiceProvider).add(variantId: variantId, productId: productId, quantity: quantity));
  }

  Future<void> setQuantity(CartLine line, int quantity) async {
    state = AsyncData(await ref.read(cartServiceProvider).update(line.id, quantity));
  }

  Future<void> remove(CartLine line) async {
    state = AsyncData(await ref.read(cartServiceProvider).remove(line.id));
  }

  Future<void> refresh() async => ref.invalidateSelf();
}

final cartProvider = AsyncNotifierProvider<CartController, Cart>(CartController.new);

final cartCountProvider = Provider<int>((ref) => ref.watch(cartProvider).value?.itemCount ?? 0);

/// Wishlisted products. Toggling updates instantly and rolls back if the server refuses.
class WishlistController extends AsyncNotifier<List<ProductSummary>> {
  @override
  Future<List<ProductSummary>> build() async {
    if (!ref.watch(isSignedInProvider)) return const [];
    return ref.read(wishlistServiceProvider).list();
  }

  bool contains(int productId) => state.value?.any((p) => p.id == productId) ?? false;

  Future<bool> toggle(ProductSummary product) async {
    final before = state.value ?? const [];
    final adding = !before.any((p) => p.id == product.id);
    state = AsyncData(adding ? [product.copyWith(inWishlist: true), ...before] : before.where((p) => p.id != product.id).toList());
    try {
      adding ? await ref.read(wishlistServiceProvider).add(product.id) : await ref.read(wishlistServiceProvider).remove(product.id);
      return adding;
    } catch (e) {
      state = AsyncData(before);
      rethrow;
    }
  }
}

final wishlistProvider = AsyncNotifierProvider<WishlistController, List<ProductSummary>>(WishlistController.new);

/// Product ids on the wishlist, for heart icons anywhere in the app.
final wishlistIdsProvider = Provider<Set<int>>((ref) => {...?ref.watch(wishlistProvider).value?.map((p) => p.id)});

final addressesProvider = FutureProvider<List<Address>>((ref) {
  if (!ref.watch(isSignedInProvider)) return const [];
  return ref.watch(profileServiceProvider).addresses();
});

final ordersProvider = FutureProvider.autoDispose.family<List<Order>, String>((ref, filter) async {
  if (!ref.watch(isSignedInProvider)) return const [];
  return (await ref.watch(orderServiceProvider).list(filter: filter)).items;
});

final orderProvider = FutureProvider.autoDispose.family<Order, int>((ref, id) => ref.watch(orderServiceProvider).get(id));

final notificationsProvider = FutureProvider.autoDispose<(List<AppNotification>, int)>((ref) {
  if (!ref.watch(isSignedInProvider)) return (const <AppNotification>[], 0);
  return ref.watch(notificationServiceProvider).list();
});

final profileStatsProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  if (!ref.watch(isSignedInProvider)) return const {};
  return (await ref.watch(profileServiceProvider).profile()).$2;
});
