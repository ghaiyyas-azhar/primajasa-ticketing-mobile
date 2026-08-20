/// Wraps the standard Laravel paginator payload returned inside `data`.
///
/// Backend shape:
/// ```json
/// {
///   "current_page": 1, "data": [...], "first_page_url": "...",
///   "last_page": 1, "per_page": 10, "total": 3, "next_page_url": null, ...
/// }
/// ```
class Paginated<T> {
  const Paginated({
    required this.items,
    required this.currentPage,
    required this.lastPage,
    required this.perPage,
    required this.total,
  });

  final List<T> items;

  final int currentPage;

  final int lastPage;

  final int perPage;

  final int total;

  bool get hasMore => currentPage < lastPage;

  factory Paginated.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    final rawItems = json['data'];
    return Paginated(
      items: rawItems is List
          ? rawItems
              .whereType<Map<String, dynamic>>()
              .map(fromJson)
              .toList()
          : const [],
      currentPage: _asInt(json['current_page']),
      lastPage: _asInt(json['last_page']),
      perPage: _asInt(json['per_page']),
      total: _asInt(json['total']),
    );
  }

  static int _asInt(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toInt();
    return int.tryParse('$value') ?? 0;
  }
}
