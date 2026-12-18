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
import '../../widgets/state_views.dart';

/// Stitch "All Categories": image cards with the product count. Sub-categories show as chips.
class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider);
    return Scaffold(
      appBar: const DetailAppBar(title: 'Categories'),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => ref.refresh(categoriesProvider.future).catchError((_) => <Category>[]),
        child: categories.when(
          loading: () => const LoadingView(label: 'Loading categories'),
          error: (e, _) => ListView(children: [ErrorView(error: e, onRetry: () => ref.invalidate(categoriesProvider))]),
          data: (list) => list.isEmpty
              ? ListView(children: const [EmptyState(icon: Icons.category_outlined, title: 'No categories yet', message: 'Check back soon for new finds.')])
              : ListView(padding: const EdgeInsets.all(Gap.page), children: [
                  Semantics(header: true, child: Text('All Categories', style: AppText.headlineLg)),
                  const SizedBox(height: Gap.xs),
                  Text('Fashion, accessories, beauty and lifestyle finds.', style: AppText.bodyMd.copyWith(color: AppColors.onSurfaceVariant)),
                  const SizedBox(height: Gap.lg),
                  for (final c in list) ...[_CategoryCard(category: c), const SizedBox(height: Gap.md)],
                ]),
        ),
      ),
    );
  }
}

void openCategory(BuildContext context, Category c) =>
    context.push(Uri(path: '/category/${c.slug}', queryParameters: {'name': c.name}).toString());

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.category});
  final Category category;

  @override
  Widget build(BuildContext context) {
    final c = category;
    return Material(
      color: AppColors.surfaceLowest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.lg), side: const BorderSide(color: AppColors.outlineVariant)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openCategory(context, c),
        child: Padding(
          padding: const EdgeInsets.all(Gap.sm),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ExcludeSemantics(child: AppImage(c.imageUrl, height: 128, width: double.infinity, radius: Radii.md)),
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.sm, Gap.md, Gap.sm, Gap.sm),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(c.name, style: AppText.headlineSm)),
                  if (c.productsCount != null) Text('${c.productsCount} products', style: AppText.bodySm),
                ]),
                if (c.description != null) ...[
                  const SizedBox(height: Gap.xs),
                  Text(c.description!, style: AppText.bodySm, maxLines: 2, overflow: TextOverflow.ellipsis),
                ],
                if (c.children.isNotEmpty) ...[
                  const SizedBox(height: Gap.md),
                  Wrap(spacing: Gap.sm, runSpacing: Gap.sm, children: [
                    for (final child in c.children) PillChip(label: child.name, onTap: () => openCategory(context, child)),
                  ]),
                ],
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
