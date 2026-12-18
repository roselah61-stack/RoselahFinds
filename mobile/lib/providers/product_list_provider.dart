import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/catalogue.dart';
import 'core_providers.dart';
import 'session_provider.dart';

class ProductListState {
  const ProductListState({this.items = const [], this.total = 0, this.page = 0, this.hasMore = true, this.loadingMore = false, this.error});

  final List<ProductSummary> items;
  final int total;
  final int page;
  final bool hasMore;
  final bool loadingMore;
  final Object? error;

  ProductListState copyWith({List<ProductSummary>? items, int? total, int? page, bool? hasMore, bool? loadingMore, Object? Function()? error}) => ProductListState(
        items: items ?? this.items,
        total: total ?? this.total,
        page: page ?? this.page,
        hasMore: hasMore ?? this.hasMore,
        loadingMore: loadingMore ?? this.loadingMore,
        error: error != null ? error() : this.error,
      );
}

/// Infinite-scrolling product list for one [ProductQuery].
class ProductListController extends AsyncNotifier<ProductListState> {
  ProductListController(this.query);
  final ProductQuery query;

  @override
  Future<ProductListState> build() async {
    ref.watch(isSignedInProvider);
    final page = await ref.read(catalogueServiceProvider).products(query, page: 1);
    return ProductListState(items: page.items, total: page.total, page: 1, hasMore: page.hasMore);
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.loadingMore) return;
    state = AsyncData(current.copyWith(loadingMore: true, error: () => null));
    try {
      final next = await ref.read(catalogueServiceProvider).products(query, page: current.page + 1);
      if (!ref.mounted) return;
      state = AsyncData(current.copyWith(items: [...current.items, ...next.items], page: next.page, hasMore: next.hasMore, loadingMore: false));
    } catch (e) {
      if (!ref.mounted) return;
      state = AsyncData(current.copyWith(loadingMore: false, error: () => e));
    }
  }

  void setWishlisted(int productId, bool value) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(current.copyWith(items: [for (final p in current.items) p.id == productId ? p.copyWith(inWishlist: value) : p]));
  }
}

final productListProvider = AsyncNotifierProvider.autoDispose.family<ProductListController, ProductListState, ProductQuery>(ProductListController.new);
