typedef Json = Map<String, dynamic>;

List<T> listOf<T>(dynamic v, T Function(Json) f) =>
    v is List ? v.whereType<Map>().map((e) => f(e.cast<String, dynamic>())).toList() : <T>[];

DateTime? dateOrNull(dynamic v) => v is String ? DateTime.tryParse(v) : null;

/// A page of results from a Laravel paginated resource.
class Paginated<T> {
  const Paginated({required this.items, required this.page, required this.lastPage, required this.total});

  final List<T> items;
  final int page;
  final int lastPage;
  final int total;

  bool get hasMore => page < lastPage;

  factory Paginated.fromJson(Json j, T Function(Json) f) {
    final meta = (j['meta'] as Map?)?.cast<String, dynamic>() ?? const {};
    return Paginated(
      items: listOf(j['data'], f),
      page: (meta['current_page'] as num?)?.toInt() ?? 1,
      lastPage: (meta['last_page'] as num?)?.toInt() ?? 1,
      total: (meta['total'] as num?)?.toInt() ?? 0,
    );
  }
}
