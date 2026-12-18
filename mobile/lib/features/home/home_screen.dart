import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../models/catalogue.dart';
import '../../providers/catalogue_providers.dart';
import '../../providers/session_provider.dart';
import '../../providers/shop_providers.dart';
import '../../widgets/app_image.dart';
import '../../widgets/brand_header.dart';
import '../../widgets/chips.dart';
import '../../widgets/product_card.dart';
import '../../widgets/search_field.dart';
import '../../widgets/section_header.dart';
import '../../widgets/state_views.dart';

/// Icon for a top-level category, matching the Stitch home chips.
IconData categoryIcon(String slug) {
  if (slug.contains('fashion') || slug.contains('cloth') || slug.contains('dress')) return Icons.checkroom_rounded;
  if (slug.contains('access') || slug.contains('bag') || slug.contains('jewel')) return Icons.shopping_bag_outlined;
  if (slug.contains('beauty') || slug.contains('skin') || slug.contains('care')) return Icons.spa_outlined;
  if (slug.contains('life') || slug.contains('home')) return Icons.local_cafe_outlined;
  return Icons.sell_outlined;
}

/// Opens whatever a banner points at.
void openBannerLink(BuildContext context, HomeBanner b) {
  final v = b.linkValue;
  if (v == null || v.isEmpty) return;
  switch (b.linkType) {
    case 'product':
      context.push('/product/$v');
    case 'category':
      context.push('/category/$v');
    case 'collection':
      context.push('/collection/$v');
    case 'url':
      final uri = Uri.tryParse(v);
      if (uri != null && uri.scheme == 'https') launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feed = ref.watch(homeFeedProvider);
    final user = ref.watch(sessionProvider).value;

    Future<void> refresh() async {
      ref.invalidate(homeFeedProvider);
      if (user != null) ref.invalidate(cartProvider);
      await ref.read(homeFeedProvider.future).catchError((_) => const HomeFeed(banners: [], categories: [], featuredCollections: [], newArrivals: [], trending: [], bestSellers: [], specialOffers: [], recommended: []));
    }

    return Scaffold(
      appBar: const BrandHeader(),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: refresh,
        child: CustomScrollView(slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(Gap.page, Gap.lg, Gap.page, 0),
            sliver: SliverList.list(children: [
              Text(user != null ? '${greeting()}, ${user.firstName}' : greeting(), style: AppText.headlineMd),
              const SizedBox(height: Gap.xs),
              Text('Fresh finds picked for you today.', style: AppText.bodyMd.copyWith(color: AppColors.onSurfaceVariant)),
              const SizedBox(height: Gap.lg),
              SearchField(onTap: () => context.go('/search')),
              const SizedBox(height: Gap.xl),
            ]),
          ),
          ...feed.when(
            skipLoadingOnRefresh: true,
            loading: () => [const SliverToBoxAdapter(child: _HomeSkeleton())],
            error: (e, _) => [SliverFillRemaining(hasScrollBody: false, child: ErrorView(error: e, onRetry: () => ref.invalidate(homeFeedProvider)))],
            data: (f) => _sections(context, f),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: Gap.xl)),
        ]),
      ),
    );
  }

  List<Widget> _sections(BuildContext context, HomeFeed f) {
    Widget pad(Widget child) => SliverPadding(padding: const EdgeInsets.symmetric(horizontal: Gap.page), sliver: SliverToBoxAdapter(child: child));
    const space = SliverToBoxAdapter(child: SizedBox(height: Gap.section));

    final isEmpty = f.newArrivals.isEmpty && f.bestSellers.isEmpty && f.trending.isEmpty && f.featuredCollections.isEmpty;
    if (isEmpty && f.banners.isEmpty) {
      return [
        const SliverFillRemaining(
          hasScrollBody: false,
          child: EmptyState(icon: Icons.storefront_outlined, title: 'New finds are on the way', message: 'Our team is stocking the shelves. Pull down to check again soon.'),
        ),
      ];
    }

    return [
      if (f.banners.isNotEmpty) ...[pad(_HeroCarousel(banners: f.banners)), space],
      if (f.categories.isNotEmpty) ...[
        SliverToBoxAdapter(
          child: SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: Gap.page),
              itemCount: f.categories.length + 1,
              separatorBuilder: (_, _) => const SizedBox(width: Gap.sm),
              itemBuilder: (context, i) {
                if (i == f.categories.length) {
                  return PillChip(label: 'All categories', icon: Icons.apps_rounded, onTap: () => context.push('/categories'));
                }
                final c = f.categories[i];
                return PillChip(
                  label: c.name,
                  icon: categoryIcon(c.slug),
                  selected: i == 0,
                  iconColor: [AppColors.primary, AppColors.secondary, AppColors.onTertiaryContainer, AppColors.warning][i % 4],
                  onTap: () => context.push(Uri(path: '/category/${c.slug}', queryParameters: {'name': c.name}).toString()),
                );
              },
            ),
          ),
        ),
        space,
      ],
      if (f.featuredCollections.isNotEmpty) ...[
        pad(SectionHeader(title: 'Featured Collections', action: 'View all', onAction: () => context.go('/collections'))),
        const SliverToBoxAdapter(child: SizedBox(height: Gap.md)),
        pad(_CollectionTiles(collections: f.featuredCollections.take(4).toList())),
        space,
      ],
      if (f.newArrivals.isNotEmpty) ...[
        pad(SectionHeader(title: 'New Arrivals', action: 'View all', onAction: () => context.push('/products?sort=newest&title=New%20Arrivals'))),
        const SliverToBoxAdapter(child: SizedBox(height: Gap.md)),
        SliverPadding(padding: const EdgeInsets.symmetric(horizontal: Gap.page), sliver: ProductGrid(products: f.newArrivals.take(4).toList(), sliver: true)),
        space,
      ],
      if (f.trending.isNotEmpty) ...[
        pad(SectionHeader(
          title: f.trendingCollection?.name ?? 'Trending Finds',
          action: 'View all',
          onAction: () => f.trendingCollection != null ? context.push('/collection/${f.trendingCollection!.slug}') : context.push('/products?sort=popular&title=Trending'),
        )),
        const SliverToBoxAdapter(child: SizedBox(height: Gap.md)),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 232,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: Gap.page),
              itemCount: f.trending.length,
              separatorBuilder: (_, _) => const SizedBox(width: Gap.md),
              itemBuilder: (_, i) => ProductMiniCard(product: f.trending[i]),
            ),
          ),
        ),
        space,
      ],
      if (f.bestSellers.isNotEmpty) ...[
        pad(SectionHeader(title: 'Best Sellers', action: 'View all', onAction: () => context.push('/products?sort=popular&title=Best%20Sellers'))),
        const SliverToBoxAdapter(child: SizedBox(height: Gap.md)),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.page),
          sliver: ProductGrid(products: f.bestSellers.take(4).toList(), imageHeight: 144, sliver: true),
        ),
        space,
      ],
      if (f.specialOffers.isNotEmpty) ...[pad(_OfferCard(products: f.specialOffers)), space],
      if (f.recommended.isNotEmpty) ...[
        pad(const SectionHeader(title: 'Recommended for You')),
        const SliverToBoxAdapter(child: SizedBox(height: Gap.md)),
        SliverPadding(padding: const EdgeInsets.symmetric(horizontal: Gap.page), sliver: ProductGrid(products: f.recommended, sliver: true)),
      ],
    ];
  }
}

class _HeroCarousel extends StatefulWidget {
  const _HeroCarousel({required this.banners});
  final List<HomeBanner> banners;

  @override
  State<_HeroCarousel> createState() => _HeroCarouselState();
}

class _HeroCarouselState extends State<_HeroCarousel> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      SizedBox(
        height: 192,
        child: PageView.builder(
          itemCount: widget.banners.length,
          onPageChanged: (i) => setState(() => _index = i),
          itemBuilder: (context, i) => _HeroBanner(banner: widget.banners[i]),
        ),
      ),
      if (widget.banners.length > 1) ...[
        const SizedBox(height: Gap.sm),
        _Dots(count: widget.banners.length, index: _index),
      ],
    ]);
  }
}

class _HeroBanner extends StatelessWidget {
  const _HeroBanner({required this.banner});
  final HomeBanner banner;

  @override
  Widget build(BuildContext context) {
    final hasLink = banner.linkType != 'none' && (banner.linkValue?.isNotEmpty ?? false);
    return Semantics(
      button: hasLink,
      label: banner.title,
      child: GestureDetector(
        onTap: hasLink ? () => openBannerLink(context, banner) : null,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(Radii.xl),
          child: Stack(fit: StackFit.expand, children: [
            AppImage(banner.imageUrl),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0xB3000000)]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(Gap.lg),
              child: ExcludeSemantics(
                child: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (banner.subtitle != null) ...[Tag(banner.subtitle!), const SizedBox(height: Gap.sm)],
                  Text(banner.title, style: AppText.headlineMd.copyWith(color: Colors.white), maxLines: 2, overflow: TextOverflow.ellipsis),
                  if (hasLink) ...[
                    const SizedBox(height: Gap.sm),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.sm),
                      decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(Radii.full)),
                      child: Text(banner.ctaLabel ?? 'Shop Now', style: AppText.labelMd.copyWith(color: AppColors.onPrimary)),
                    ),
                  ],
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.index});
  final int count;
  final int index;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < count; i++)
            AnimatedContainer(
              duration: Motion.stateChange,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: i == index ? 18 : 6,
              height: 6,
              decoration: BoxDecoration(color: i == index ? AppColors.primary : AppColors.outlineVariant, borderRadius: BorderRadius.circular(Radii.full)),
            ),
        ]),
      );
}

/// Two-column coloured tiles: icon, "N items", name, short description.
class _CollectionTiles extends StatelessWidget {
  const _CollectionTiles({required this.collections});
  final List<ProductCollection> collections;

  static const _tones = [
    (AppColors.secondaryContainer, AppColors.onSecondaryContainer, Icons.auto_awesome_outlined),
    (AppColors.tertiaryContainer, AppColors.onTertiaryContainer, Icons.local_offer_outlined),
    (AppColors.primaryContainer, AppColors.onPrimaryContainer, Icons.favorite_border_rounded),
    (Color(0xFFFFF1CC), Color(0xFF5A4300), Icons.wb_sunny_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final width = (c.maxWidth - Gap.md) / 2;
      return Wrap(spacing: Gap.md, runSpacing: Gap.md, children: [
        for (var i = 0; i < collections.length; i++)
          SizedBox(
            width: width,
            child: Semantics(
              button: true,
              label: '${collections[i].name} collection',
              child: Material(
                color: _tones[i % 4].$1,
                borderRadius: BorderRadius.circular(Radii.lg),
                child: InkWell(
                  borderRadius: BorderRadius.circular(Radii.lg),
                  onTap: () => context.push('/collection/${collections[i].slug}'),
                  child: Padding(
                    padding: const EdgeInsets.all(Gap.lg),
                    child: ExcludeSemantics(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Icon(_tones[i % 4].$3, color: _tones[i % 4].$2, size: 22),
                          const Spacer(),
                          if (collections[i].productsCount != null)
                            Text('${collections[i].productsCount} items', style: AppText.labelSm.copyWith(color: _tones[i % 4].$2)),
                        ]),
                        const SizedBox(height: Gap.xl),
                        Text(collections[i].name, style: AppText.titleMd.copyWith(color: _tones[i % 4].$2), maxLines: 1, overflow: TextOverflow.ellipsis),
                        if (collections[i].description != null)
                          Text(collections[i].description!, style: AppText.bodySm.copyWith(color: _tones[i % 4].$2), maxLines: 2, overflow: TextOverflow.ellipsis),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ]);
    });
  }
}

class _OfferCard extends StatelessWidget {
  const _OfferCard({required this.products});
  final List<ProductSummary> products;

  @override
  Widget build(BuildContext context) {
    final best = products.map((p) => p.discountPercent ?? 0).fold(0, (a, b) => a > b ? a : b);
    final image = products.firstWhere((p) => p.imageUrl != null, orElse: () => products.first).imageUrl;
    return Container(
      padding: const EdgeInsets.all(Gap.lg),
      decoration: BoxDecoration(color: AppColors.primaryContainer, borderRadius: BorderRadius.circular(Radii.xl)),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Tag('Special Offer'),
            const SizedBox(height: Gap.sm),
            Text(best > 0 ? 'Up to $best% off selected finds' : 'Deals on selected finds', style: AppText.headlineSm.copyWith(color: AppColors.onPrimaryContainer)),
            const SizedBox(height: Gap.xs),
            Text('${products.length} items on offer, while stocks last.', style: AppText.bodySm.copyWith(color: AppColors.onPrimaryContainer)),
            const SizedBox(height: Gap.md),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
              onPressed: () => context.push('/products?on_sale=1&title=Special%20Offers'),
              child: const Text('Shop Offers'),
            ),
          ]),
        ),
        const SizedBox(width: Gap.md),
        ExcludeSemantics(child: AppImage(image, width: 104, height: 120, radius: Radii.lg)),
      ]),
    );
  }
}

class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton();

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Loading the store',
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: Gap.page),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SkeletonBox(height: 192, radius: Radii.xl),
            SizedBox(height: Gap.xl),
            Row(children: [SkeletonBox(height: 36, width: 100, radius: Radii.full), SizedBox(width: Gap.sm), SkeletonBox(height: 36, width: 120, radius: Radii.full)]),
            SizedBox(height: Gap.xl),
            SkeletonBox(height: 20, width: 160),
            SizedBox(height: Gap.md),
            Row(children: [Expanded(child: SkeletonBox(height: 220, radius: Radii.lg)), SizedBox(width: Gap.md), Expanded(child: SkeletonBox(height: 220, radius: Radii.lg))]),
          ]),
        ),
      );
}
