import 'json.dart';
import 'money.dart';

class CategoryRef {
  const CategoryRef({required this.id, required this.name, required this.slug});
  final int id;
  final String name;
  final String slug;
  factory CategoryRef.fromJson(Json j) => CategoryRef(id: j['id'], name: j['name'], slug: j['slug']);
}

class Category {
  const Category({required this.id, required this.name, required this.slug, this.description, this.imageUrl, this.productsCount, this.children = const []});

  final int id;
  final String name;
  final String slug;
  final String? description;
  final String? imageUrl;
  final int? productsCount;
  final List<Category> children;

  factory Category.fromJson(Json j) => Category(
        id: j['id'],
        name: j['name'],
        slug: j['slug'],
        description: j['description'],
        imageUrl: j['image_url'],
        productsCount: (j['products_count'] as num?)?.toInt(),
        children: listOf(j['children'], Category.fromJson),
      );
}

class ProductCollection {
  const ProductCollection({required this.id, required this.name, required this.slug, this.description, this.bannerUrl, this.coverUrl, this.isFeatured = false, this.productsCount});

  final int id;
  final String name;
  final String slug;
  final String? description;
  final String? bannerUrl;
  final String? coverUrl;
  final bool isFeatured;
  final int? productsCount;

  String? get imageUrl => coverUrl ?? bannerUrl;

  factory ProductCollection.fromJson(Json j) => ProductCollection(
        id: j['id'],
        name: j['name'],
        slug: j['slug'],
        description: j['description'],
        bannerUrl: j['banner_url'],
        coverUrl: j['cover_url'],
        isFeatured: j['is_featured'] == true,
        productsCount: (j['products_count'] as num?)?.toInt(),
      );
}

/// Compact product for grids and carousels.
class ProductSummary {
  const ProductSummary({
    required this.id,
    required this.name,
    required this.slug,
    required this.price,
    this.imageUrl,
    this.originalPrice,
    this.discountPercent,
    this.category,
    this.inStock,
    this.inWishlist = false,
    this.hasVariants = false,
    this.promotion,
  });

  final int id;
  final String name;
  final String slug;
  final String? imageUrl;
  final Money price;
  final Money? originalPrice;
  final int? discountPercent;
  final CategoryRef? category;
  final bool? inStock;
  final bool inWishlist;
  final bool hasVariants;
  final String? promotion;

  ProductSummary copyWith({bool? inWishlist}) => ProductSummary(
        id: id, name: name, slug: slug, price: price, imageUrl: imageUrl, originalPrice: originalPrice,
        discountPercent: discountPercent, category: category, inStock: inStock, hasVariants: hasVariants,
        promotion: promotion, inWishlist: inWishlist ?? this.inWishlist,
      );

  factory ProductSummary.fromJson(Json j) => ProductSummary(
        id: j['id'],
        name: j['name'],
        slug: j['slug'],
        imageUrl: j['image_url'],
        price: Money.fromJson((j['price'] as Map).cast()),
        originalPrice: Money.maybe(j['original_price']),
        discountPercent: (j['discount_percent'] as num?)?.toInt(),
        category: j['category'] is Map ? CategoryRef.fromJson((j['category'] as Map).cast()) : null,
        inStock: j['in_stock'] as bool?,
        inWishlist: j['in_wishlist'] == true,
        hasVariants: j['has_variants'] == true,
        promotion: j['promotion'],
      );
}

class ProductVariant {
  const ProductVariant({required this.id, required this.sku, required this.options, required this.price, required this.availableQuantity, this.name, this.originalPrice, this.lowStock = false, this.isDefault = false});

  final int id;
  final String sku;
  final String? name;
  final Map<String, String> options;
  final Money price;
  final Money? originalPrice;
  final int availableQuantity;
  final bool lowStock;
  final bool isDefault;

  bool get inStock => availableQuantity > 0;

  factory ProductVariant.fromJson(Json j) => ProductVariant(
        id: j['id'],
        sku: j['sku'],
        name: j['name'],
        options: (j['options'] is Map) ? (j['options'] as Map).map((k, v) => MapEntry('$k', '$v')) : const {},
        price: Money.fromJson((j['price'] as Map).cast()),
        originalPrice: Money.maybe(j['original_price']),
        availableQuantity: (j['available_quantity'] as num).toInt(),
        lowStock: j['low_stock'] == true,
        isDefault: j['is_default'] == true,
      );
}

class ProductOption {
  const ProductOption(this.name, this.values);
  final String name;
  final List<String> values;
  factory ProductOption.fromJson(Json j) => ProductOption(j['name'], (j['values'] as List).map((e) => '$e').toList());
}

class ProductDetail {
  const ProductDetail({
    required this.id,
    required this.name,
    required this.slug,
    required this.price,
    required this.images,
    required this.variants,
    required this.options,
    required this.collections,
    this.description,
    this.shortDescription,
    this.originalPrice,
    this.discountPercent,
    this.category,
    this.hasVariants = false,
    this.inWishlist = false,
    this.ratingAverage,
    this.ratingCount = 0,
    this.related = const [],
  });

  final int id;
  final String name;
  final String slug;
  final String? description;
  final String? shortDescription;
  final Money price;
  final Money? originalPrice;
  final int? discountPercent;
  final List<String> images;
  final CategoryRef? category;
  final List<CategoryRef> collections;
  final bool hasVariants;
  final List<ProductOption> options;
  final List<ProductVariant> variants;
  final bool inWishlist;
  final double? ratingAverage;
  final int ratingCount;
  final List<ProductSummary> related;

  bool get inStock => variants.any((v) => v.inStock);

  /// The variant matching every chosen option, if any.
  ProductVariant? variantFor(Map<String, String> chosen) {
    if (!hasVariants) return variants.isEmpty ? null : variants.first;
    for (final v in variants) {
      if (options.every((o) => v.options[o.name] == chosen[o.name])) return v;
    }
    return null;
  }

  factory ProductDetail.fromJson(Json j, {List<dynamic>? related}) => ProductDetail(
        id: j['id'],
        name: j['name'],
        slug: j['slug'],
        description: j['description'],
        shortDescription: j['short_description'],
        price: Money.fromJson((j['price'] as Map).cast()),
        originalPrice: Money.maybe(j['original_price']),
        discountPercent: (j['discount_percent'] as num?)?.toInt(),
        images: (j['images'] as List? ?? const []).map((i) => (i as Map)['url'] as String).toList(),
        category: j['category'] is Map ? CategoryRef.fromJson((j['category'] as Map).cast()) : null,
        collections: listOf(j['collections'], CategoryRef.fromJson),
        hasVariants: j['has_variants'] == true,
        options: listOf(j['options'], ProductOption.fromJson),
        variants: listOf(j['variants'], ProductVariant.fromJson),
        inWishlist: j['in_wishlist'] == true,
        ratingAverage: (j['rating']?['average'] as num?)?.toDouble(),
        ratingCount: (j['rating']?['count'] as num?)?.toInt() ?? 0,
        related: listOf(related, ProductSummary.fromJson),
      );
}

class HomeBanner {
  const HomeBanner({required this.id, required this.title, required this.imageUrl, this.subtitle, this.ctaLabel, this.linkType = 'none', this.linkValue});

  final int id;
  final String title;
  final String? subtitle;
  final String imageUrl;
  final String? ctaLabel;
  final String linkType;
  final String? linkValue;

  factory HomeBanner.fromJson(Json j) => HomeBanner(
        id: j['id'],
        title: j['title'],
        subtitle: j['subtitle'],
        imageUrl: j['image_url'],
        ctaLabel: j['cta_label'],
        linkType: j['link']?['type'] ?? 'none',
        linkValue: j['link']?['value'],
      );
}

class HomeFeed {
  const HomeFeed({
    required this.banners,
    required this.categories,
    required this.featuredCollections,
    required this.newArrivals,
    required this.trending,
    required this.bestSellers,
    required this.specialOffers,
    required this.recommended,
    this.trendingCollection,
  });

  final List<HomeBanner> banners;
  final List<Category> categories;
  final List<ProductCollection> featuredCollections;
  final List<ProductSummary> newArrivals;
  final List<ProductSummary> trending;
  final ProductCollection? trendingCollection;
  final List<ProductSummary> bestSellers;
  final List<ProductSummary> specialOffers;
  final List<ProductSummary> recommended;

  factory HomeFeed.fromJson(Json j) {
    final trending = (j['trending'] as Map?)?.cast<String, dynamic>() ?? const {};
    return HomeFeed(
      banners: listOf(j['banners'], HomeBanner.fromJson),
      categories: listOf(j['categories'], Category.fromJson),
      featuredCollections: listOf(j['featured_collections'], ProductCollection.fromJson),
      newArrivals: listOf(j['new_arrivals'], ProductSummary.fromJson),
      trending: listOf(trending['products'], ProductSummary.fromJson),
      trendingCollection: trending['collection'] is Map ? ProductCollection.fromJson((trending['collection'] as Map).cast()) : null,
      bestSellers: listOf(j['best_sellers'], ProductSummary.fromJson),
      specialOffers: listOf(j['special_offers'], ProductSummary.fromJson),
      recommended: listOf(j['recommended'], ProductSummary.fromJson),
    );
  }
}

/// Filters for the product listing / search screen. Mirrors GET /products.
class ProductQuery {
  const ProductQuery({this.search, this.category, this.collection, this.sort = 'newest', this.inStock = false, this.onSale = false, this.maxPrice, this.minPrice});

  final String? search;
  final String? category;
  final String? collection;
  final String sort;
  final bool inStock;
  final bool onSale;
  final int? minPrice;
  final int? maxPrice;

  int get activeFilterCount => [inStock, onSale, maxPrice != null, minPrice != null, category != null].where((x) => x).length;

  ProductQuery copyWith({String? search, String? category, String? collection, String? sort, bool? inStock, bool? onSale, int? Function()? maxPrice, int? Function()? minPrice, bool clearCategory = false}) =>
      ProductQuery(
        search: search ?? this.search,
        category: clearCategory ? null : (category ?? this.category),
        collection: collection ?? this.collection,
        sort: sort ?? this.sort,
        inStock: inStock ?? this.inStock,
        onSale: onSale ?? this.onSale,
        maxPrice: maxPrice != null ? maxPrice() : this.maxPrice,
        minPrice: minPrice != null ? minPrice() : this.minPrice,
      );

  Map<String, dynamic> toQuery(int page) => {
        'search': search,
        'category': category,
        'collection': collection,
        'sort': (search?.isNotEmpty ?? false) && sort == 'newest' ? 'relevance' : sort,
        'in_stock': inStock ? 1 : null,
        'on_sale': onSale ? 1 : null,
        'min_price': minPrice,
        'max_price': maxPrice,
        'page': page,
        'per_page': 20,
      };

  @override
  bool operator ==(Object other) =>
      other is ProductQuery && other.search == search && other.category == category && other.collection == collection &&
      other.sort == sort && other.inStock == inStock && other.onSale == onSale && other.maxPrice == maxPrice && other.minPrice == minPrice;

  @override
  int get hashCode => Object.hash(search, category, collection, sort, inStock, onSale, maxPrice, minPrice);

  static const sortLabels = {
    'newest': 'Newest',
    'popular': 'Popular',
    'price_asc': 'Price: low to high',
    'price_desc': 'Price: high to low',
    'name': 'Name',
    'relevance': 'Best match',
  };
}
