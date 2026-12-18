import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../models/catalogue.dart';
import '../../providers/catalogue_providers.dart';
import '../../providers/core_providers.dart';
import '../../widgets/brand_header.dart';
import '../../widgets/chips.dart';
import '../../widgets/search_field.dart';
import '../products/product_browser.dart';

/// Search tab: recent searches and categories until the customer types, then live results.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key, this.initialQuery});
  final String? initialQuery;

  static const recentKey = 'recent_searches';

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  late ProductQuery _query = ProductQuery(search: widget.initialQuery, sort: 'relevance');
  Timer? _debounce;

  bool get _searching => (_query.search?.trim().length ?? 0) >= 2;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  List<String> get _recent => ref.read(sharedPreferencesProvider).getStringList(SearchScreen.recentKey) ?? const [];

  void _remember(String term) {
    term = term.trim();
    if (term.length < 2) return;
    final next = [term, ..._recent.where((t) => t.toLowerCase() != term.toLowerCase())].take(8).toList();
    ref.read(sharedPreferencesProvider).setStringList(SearchScreen.recentKey, next);
  }

  void _setSearch(String v, {bool submit = false}) {
    _debounce?.cancel();
    void apply() => setState(() => _query = _query.copyWith(search: v.trim()));
    if (submit) {
      _remember(v);
      apply();
    } else {
      _debounce = Timer(const Duration(milliseconds: 400), apply);
    }
  }

  @override
  Widget build(BuildContext context) {
    final searchBox = SearchField(
      key: ValueKey(widget.initialQuery),
      hint: 'Search dresses, bags, skincare...',
      initialValue: _query.search,
      autofocus: widget.initialQuery == null,
      onChanged: _setSearch,
      onSubmitted: (v) => _setSearch(v, submit: true),
    );

    return Scaffold(
      appBar: const BrandHeader(),
      body: _searching
          ? ProductBrowser(
              query: _query,
              onQueryChanged: (q) => setState(() => _query = q),
              header: [searchBox, const SizedBox(height: Gap.md)],
              emptyTitle: 'No finds for "${_query.search}"',
              emptyMessage: 'Check the spelling or try a broader word like "bag" or "dress".',
            )
          : _Suggestions(
              searchBox: searchBox,
              recent: _recent,
              onPick: (t) => context.go(Uri(path: '/search', queryParameters: {'q': t}).toString()),
              onClear: () => setState(() => ref.read(sharedPreferencesProvider).remove(SearchScreen.recentKey)),
            ),
    );
  }

  @override
  void didUpdateWidget(SearchScreen old) {
    super.didUpdateWidget(old);
    if (old.initialQuery != widget.initialQuery && widget.initialQuery != null) {
      _remember(widget.initialQuery!);
      _query = _query.copyWith(search: widget.initialQuery);
    }
  }
}

class _Suggestions extends ConsumerWidget {
  const _Suggestions({required this.searchBox, required this.recent, required this.onPick, required this.onClear});
  final Widget searchBox;
  final List<String> recent;
  final ValueChanged<String> onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider).value ?? const [];
    return ListView(padding: const EdgeInsets.all(Gap.page), children: [
      Semantics(header: true, child: Text('Search', style: AppText.headlineLg)),
      const SizedBox(height: Gap.md),
      searchBox,
      const SizedBox(height: Gap.xl),
      if (recent.isNotEmpty) ...[
        Row(children: [
          Expanded(child: Text('Recent searches', style: AppText.titleMd)),
          TextButton(onPressed: onClear, child: const Text('Clear')),
        ]),
        Wrap(spacing: Gap.sm, runSpacing: Gap.sm, children: [
          for (final t in recent) PillChip(label: t, icon: Icons.history_rounded, onTap: () => onPick(t)),
        ]),
        const SizedBox(height: Gap.xl),
      ],
      if (categories.isNotEmpty) ...[
        Text('Browse categories', style: AppText.titleMd),
        const SizedBox(height: Gap.sm),
        for (final c in categories)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(backgroundColor: AppColors.primaryContainer, child: Icon(Icons.sell_outlined, color: AppColors.primary, size: 20)),
            title: Text(c.name, style: AppText.titleSm),
            subtitle: c.productsCount != null ? Text('${c.productsCount} products', style: AppText.bodySm) : null,
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => context.push(Uri(path: '/category/${c.slug}', queryParameters: {'name': c.name}).toString()),
          ),
      ],
    ]);
  }
}
