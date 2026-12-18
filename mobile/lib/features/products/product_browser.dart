import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../models/catalogue.dart';
import '../../providers/catalogue_providers.dart';
import '../../providers/product_list_provider.dart';
import '../../widgets/buttons.dart';
import '../../widgets/chips.dart';
import '../../widgets/product_card.dart';
import '../../widgets/state_views.dart';

/// Price ceilings offered in the filter sheet, in UGX.
const priceCeilings = [50000, 120000, 250000, 500000];

/// Filter / sort bar plus an infinitely scrolling product grid for a [ProductQuery].
/// Used by the catalogue, category, collection and search screens.
class ProductBrowser extends ConsumerStatefulWidget {
  const ProductBrowser({super.key, required this.query, required this.onQueryChanged, this.header = const [], this.emptyTitle = 'No finds match', this.emptyMessage = 'Try removing a filter or searching for something else.', this.lockCategory = false});

  final ProductQuery query;
  final ValueChanged<ProductQuery> onQueryChanged;
  final List<Widget> header;
  final String emptyTitle;
  final String emptyMessage;
  final bool lockCategory;

  @override
  ConsumerState<ProductBrowser> createState() => _ProductBrowserState();
}

class _ProductBrowserState extends ConsumerState<ProductBrowser> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 600) ref.read(productListProvider(widget.query).notifier).loadMore();
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  ProductQuery get q => widget.query;

  Future<void> _openFilters() async {
    final result = await showModalBottomSheet<ProductQuery>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.surfaceLowest,
      builder: (_) => FilterSheet(initial: q, lockCategory: widget.lockCategory),
    );
    if (result != null) widget.onQueryChanged(result);
  }

  Future<void> _openSort() async {
    final options = ProductQuery.sortLabels.entries.where((e) => e.key != 'relevance' || (q.search?.isNotEmpty ?? false));
    final result = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.surfaceLowest,
      builder: (context) => SafeArea(
        child: RadioGroup<String>(
          groupValue: q.sort,
          onChanged: (v) => Navigator.pop(context, v),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(padding: const EdgeInsets.only(bottom: Gap.sm), child: Text('Sort by', style: AppText.headlineSm)),
            for (final e in options) RadioListTile<String>(value: e.key, title: Text(e.value, style: AppText.bodyLg)),
            const SizedBox(height: Gap.md),
          ]),
        ),
      ),
    );
    if (result != null) widget.onQueryChanged(q.copyWith(sort: result));
  }

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(productListProvider(q));
    final categories = ref.watch(categoriesProvider).value ?? const [];
    final categoryName = q.category == null ? null : _findCategory(categories, q.category!)?.name ?? 'Category';

    final activeChips = <Widget>[
      if (q.inStock) FilterTag(label: 'In Stock', tone: FilterTone.coral, onTap: () => widget.onQueryChanged(q.copyWith(inStock: false))),
      if (q.onSale) FilterTag(label: 'On Sale', tone: FilterTone.coral, onTap: () => widget.onQueryChanged(q.copyWith(onSale: false))),
      if (q.maxPrice != null) FilterTag(label: 'Under UGX ${compactUgx(q.maxPrice!)}', tone: FilterTone.lavender, onTap: () => widget.onQueryChanged(q.copyWith(maxPrice: () => null))),
      if (!widget.lockCategory)
        q.category != null
            ? FilterTag(label: categoryName!, tone: FilterTone.lavender, onTap: () => widget.onQueryChanged(q.copyWith(clearCategory: true)))
            : FilterTag(label: 'All Categories', onTap: _openFilters),
    ];

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => ref.refresh(productListProvider(q).future).catchError((_) => const ProductListState()),
      child: CustomScrollView(
        controller: _scroll,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(Gap.page, Gap.lg, Gap.page, 0),
            sliver: SliverList.list(children: [
              ...widget.header,
              Row(children: [
                Expanded(
                  child: SecondaryButton(
                    label: q.activeFilterCount > 0 ? 'Filter (${q.activeFilterCount})' : 'Filter',
                    icon: Icons.tune_rounded,
                    onPressed: _openFilters,
                  ),
                ),
                const SizedBox(width: Gap.md),
                Expanded(child: SecondaryButton(label: 'Sort: ${ProductQuery.sortLabels[q.sort] ?? 'Newest'}', icon: Icons.swap_vert_rounded, onPressed: _openSort)),
              ]),
              const SizedBox(height: Gap.md),
              Wrap(spacing: Gap.sm, runSpacing: Gap.sm, children: activeChips),
              const SizedBox(height: Gap.lg),
            ]),
          ),
          ...list.when(
            skipLoadingOnReload: false,
            loading: () => [const SliverFillRemaining(hasScrollBody: false, child: LoadingView(label: 'Loading products'))],
            error: (e, _) => [SliverFillRemaining(hasScrollBody: false, child: ErrorView(error: e, onRetry: () => ref.invalidate(productListProvider(q))))],
            data: (s) => [
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: Gap.page),
                sliver: SliverToBoxAdapter(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(s.total == 1 ? '1 find' : '${s.total} finds', style: AppText.labelMd.copyWith(color: AppColors.onSurfaceVariant)),
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: Gap.md)),
              if (s.items.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyState(
                    icon: Icons.search_off_rounded,
                    title: widget.emptyTitle,
                    message: widget.emptyMessage,
                    actionLabel: q.activeFilterCount > 0 ? 'Clear filters' : null,
                    onAction: () => widget.onQueryChanged(ProductQuery(search: q.search, collection: q.collection, sort: q.sort, category: widget.lockCategory ? q.category : null)),
                  ),
                )
              else
                SliverPadding(padding: const EdgeInsets.symmetric(horizontal: Gap.page), sliver: ProductGrid(products: s.items, sliver: true)),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(Gap.xl),
                  child: s.loadingMore
                      ? const Center(child: CircularProgressIndicator())
                      : s.error != null
                          ? Center(child: TextButton.icon(onPressed: () => ref.read(productListProvider(q).notifier).loadMore(), icon: const Icon(Icons.refresh_rounded), label: const Text('Couldn\'t load more. Try again')))
                          : const SizedBox.shrink(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Category? _findCategory(List<Category> all, String slug) {
  for (final c in all) {
    if (c.slug == slug) return c;
    final child = _findCategory(c.children, slug);
    if (child != null) return child;
  }
  return null;
}

/// Bottom sheet with availability, price and category filters.
class FilterSheet extends ConsumerStatefulWidget {
  const FilterSheet({super.key, required this.initial, this.lockCategory = false});
  final ProductQuery initial;
  final bool lockCategory;

  @override
  ConsumerState<FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends ConsumerState<FilterSheet> {
  late ProductQuery _q = widget.initial;

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesProvider);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Flexible(
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.symmetric(horizontal: Gap.page), children: [
              Text('Filter finds', style: AppText.headlineSm),
              const SizedBox(height: Gap.md),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('In stock only'),
                value: _q.inStock,
                onChanged: (v) => setState(() => _q = _q.copyWith(inStock: v)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('On sale'),
                value: _q.onSale,
                onChanged: (v) => setState(() => _q = _q.copyWith(onSale: v)),
              ),
              const SizedBox(height: Gap.md),
              Text('Price', style: AppText.titleSm),
              const SizedBox(height: Gap.sm),
              Wrap(spacing: Gap.sm, runSpacing: Gap.sm, children: [
                PillChip(label: 'Any price', selected: _q.maxPrice == null, onTap: () => setState(() => _q = _q.copyWith(maxPrice: () => null))),
                for (final p in priceCeilings)
                  PillChip(label: 'Under ${compactUgx(p)}', selected: _q.maxPrice == p, onTap: () => setState(() => _q = _q.copyWith(maxPrice: () => p))),
              ]),
              if (!widget.lockCategory) ...[
                const SizedBox(height: Gap.xl),
                Text('Category', style: AppText.titleSm),
                const SizedBox(height: Gap.sm),
                categories.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (e, _) => Text('Categories couldn\'t load.', style: AppText.bodySm),
                  data: (list) => Wrap(spacing: Gap.sm, runSpacing: Gap.sm, children: [
                    PillChip(label: 'All', selected: _q.category == null, onTap: () => setState(() => _q = _q.copyWith(clearCategory: true))),
                    for (final c in list) ...[
                      PillChip(label: c.name, selected: _q.category == c.slug, onTap: () => setState(() => _q = _q.copyWith(category: c.slug))),
                      for (final child in c.children)
                        PillChip(label: child.name, selected: _q.category == child.slug, onTap: () => setState(() => _q = _q.copyWith(category: child.slug))),
                    ],
                  ]),
                ),
              ],
              const SizedBox(height: Gap.xl),
            ]),
          ),
          StickyActionBar(
            child: Row(children: [
              Expanded(
                child: SecondaryButton(
                  label: 'Reset',
                  onPressed: () => setState(() => _q = ProductQuery(search: _q.search, collection: _q.collection, sort: _q.sort, category: widget.lockCategory ? _q.category : null)),
                ),
              ),
              const SizedBox(width: Gap.md),
              Expanded(child: PrimaryButton(label: 'Show results', onPressed: () => Navigator.pop(context, _q))),
            ]),
          ),
        ]),
      ),
    );
  }
}
