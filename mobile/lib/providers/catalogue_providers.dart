import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/catalogue.dart';
import '../models/shopping.dart';
import 'core_providers.dart';
import 'session_provider.dart';

final storeSettingsProvider = FutureProvider<StoreSettings>((ref) async {
  try {
    return await ref.watch(catalogueServiceProvider).settings();
  } catch (_) {
    return StoreSettings.fallback;
  }
});

/// Re-fetched when the customer signs in or out so wishlist hearts are right.
final homeFeedProvider = FutureProvider<HomeFeed>((ref) {
  ref.watch(isSignedInProvider);
  return ref.watch(catalogueServiceProvider).home();
});

final categoriesProvider = FutureProvider<List<Category>>((ref) => ref.watch(catalogueServiceProvider).categories());

final collectionsProvider = FutureProvider<List<ProductCollection>>((ref) => ref.watch(catalogueServiceProvider).collections());

final collectionProvider = FutureProvider.autoDispose.family<ProductCollection, String>((ref, slug) => ref.watch(catalogueServiceProvider).collection(slug));

final productDetailProvider = FutureProvider.autoDispose.family<ProductDetail, String>((ref, slug) {
  ref.watch(isSignedInProvider);
  return ref.watch(catalogueServiceProvider).product(slug);
});

final deliveryZonesProvider = FutureProvider<List<DeliveryZone>>((ref) => ref.watch(catalogueServiceProvider).deliveryZones());
