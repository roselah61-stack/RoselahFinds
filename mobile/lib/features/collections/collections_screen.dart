import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../models/catalogue.dart';
import '../../providers/catalogue_providers.dart';
import '../../widgets/app_image.dart';
import '../../widgets/brand_header.dart';
import '../../widgets/chips.dart';
import '../../widgets/search_field.dart';
import '../../widgets/state_views.dart';
import '../products/product_browser.dart';

/// Stitch "Curated Collections": featured edit card, then the list of all edits.
class CollectionsScreen extends ConsumerStatefulWidget {
  const CollectionsScreen({super.key});

  @override
  ConsumerState<CollectionsScreen> createState() => _CollectionsScreenState();
}

class _CollectionsScreenState extends ConsumerState<CollectionsScreen> {
  String _filter = '';

  @override
  Widget build(BuildContext context) {
    final collections = ref.watch(collectionsProvider);
    return Scaffold(
      appBar: const BrandHeader(),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => ref.refresh(collectionsProvider.future).catchError((_) => <ProductCollection>[]),
        child: ListView(padding: const EdgeInsets.all(Gap.page), children: [
          Semantics(header: true, child: Text('Curated Collections', style: AppText.headlineLg)),
          const SizedBox(height: Gap.xs),
          Text('Edits put together by our team, refreshed every week.', style: AppText.bodyMd.copyWith(color: AppColors.onSurfaceVariant)),
          const SizedBox(height: Gap.lg),
          SearchField(hint: 'Filter collections...', onChanged: (v) => setState(() => _filter = v.trim().toLowerCase())),
          const SizedBox(height: Gap.xl),
          ...collections.when(
            loading: () => [const LoadingView(label: 'Loading collections')],
            error: (e, _) => [ErrorView(error: e, onRetry: () => ref.invalidate(collectionsProvider))],
            data: (all) {
              final list = _filter.isEmpty ? all : all.where((c) => c.name.toLowerCase().contains(_filter) || (c.description ?? '').toLowerCase().contains(_filter)).toList();
              if (list.isEmpty) {
                return [
                  EmptyState(
                    icon: Icons.collections_bookmark_outlined,
                    title: _filter.isEmpty ? 'No collections yet' : 'No collections match',
                    message: _filter.isEmpty ? 'New edits are coming soon.' : 'Try another word.',
                  ),
                ];
              }
              final featured = list.firstWhere((c) => c.isFeatured, orElse: () => list.first);
              final rest = list.where((c) => c.id != featured.id).toList();
              return [
                _FeaturedCollectionCard(collection: featured),
                if (rest.isNotEmpty) ...[
                  const SizedBox(height: Gap.xl),
                  Text('Browse all edits', style: AppText.headlineSm),
                  const SizedBox(height: Gap.md),
                  for (var i = 0; i < rest.length; i++) ...[_CollectionRow(collection: rest[i], highlighted: i == 1), const SizedBox(height: Gap.md)],
                ],
              ];
            },
          ),
        ]),
      ),
    );
  }
}

class _FeaturedCollectionCard extends StatelessWidget {
  const _FeaturedCollectionCard({required this.collection});
  final ProductCollection collection;

  @override
  Widget build(BuildContext context) {
    final c = collection;
    return Material(
      color: AppColors.surfaceLowest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.xl), side: const BorderSide(color: AppColors.outlineVariant)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/collection/${c.slug}'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            height: 176,
            width: double.infinity,
            child: Stack(fit: StackFit.expand, children: [
              ExcludeSemantics(child: AppImage(c.imageUrl)),
              const Positioned(top: 12, left: 12, child: Tag('Featured Edit')),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.all(Gap.lg),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.name, style: AppText.headlineMd),
              if (c.description != null) ...[
                const SizedBox(height: Gap.xs),
                Text(c.description!, style: AppText.bodyMd.copyWith(color: AppColors.onSurfaceVariant), maxLines: 3, overflow: TextOverflow.ellipsis),
              ],
              const SizedBox(height: Gap.md),
              Row(children: [
                if (c.productsCount != null) Text('${c.productsCount} items', style: AppText.labelMd),
                const Spacer(),
                const Icon(Icons.arrow_forward_rounded, color: AppColors.primary),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _CollectionRow extends StatelessWidget {
  const _CollectionRow({required this.collection, this.highlighted = false});
  final ProductCollection collection;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final c = collection;
    return Material(
      color: highlighted ? AppColors.secondaryContainer : AppColors.surfaceLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.lg),
        side: BorderSide(color: highlighted ? AppColors.secondaryContainer : AppColors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/collection/${c.slug}'),
        child: Padding(
          padding: const EdgeInsets.all(Gap.md),
          child: Row(children: [
            ExcludeSemantics(child: AppImage(c.imageUrl, width: 80, height: 80, radius: Radii.md)),
            const SizedBox(width: Gap.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c.name, style: AppText.titleMd),
                if (c.productsCount != null) Text('${c.productsCount} items', style: AppText.labelSm.copyWith(color: AppColors.onSurfaceVariant)),
                if (c.description != null) ...[
                  const SizedBox(height: Gap.xs),
                  Text(c.description!, style: AppText.bodySm, maxLines: 2, overflow: TextOverflow.ellipsis),
                ],
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.onSurfaceVariant),
          ]),
        ),
      ),
    );
  }
}

/// Products in one collection, with its banner and description on top.
class CollectionProductsScreen extends ConsumerStatefulWidget {
  const CollectionProductsScreen({super.key, required this.slug});
  final String slug;

  @override
  ConsumerState<CollectionProductsScreen> createState() => _CollectionProductsScreenState();
}

class _CollectionProductsScreenState extends ConsumerState<CollectionProductsScreen> {
  late ProductQuery _query = ProductQuery(collection: widget.slug, sort: 'popular');

  @override
  Widget build(BuildContext context) {
    final collection = ref.watch(collectionProvider(widget.slug));
    return Scaffold(
      appBar: DetailAppBar(title: collection.value?.name ?? 'Collection'),
      body: collection.when(
        loading: () => const LoadingView(label: 'Loading collection'),
        error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(collectionProvider(widget.slug))),
        data: (c) => ProductBrowser(
          query: _query,
          onQueryChanged: (q) => setState(() => _query = q),
          emptyTitle: 'This edit is being restocked',
          emptyMessage: 'Check back soon or browse other collections.',
          header: [
            if (c.bannerUrl != null || c.coverUrl != null) ...[
              ExcludeSemantics(child: AppImage(c.bannerUrl ?? c.coverUrl, height: 160, width: double.infinity, radius: Radii.xl)),
              const SizedBox(height: Gap.lg),
            ],
            Semantics(header: true, child: Text(c.name, style: AppText.headlineLg)),
            if (c.description != null) ...[
              const SizedBox(height: Gap.xs),
              Text(c.description!, style: AppText.bodyMd.copyWith(color: AppColors.onSurfaceVariant)),
            ],
            const SizedBox(height: Gap.lg),
          ],
        ),
      ),
    );
  }
}
