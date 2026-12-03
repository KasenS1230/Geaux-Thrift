/// One item somebody is selling.
///
/// API prices are integer cents; the display model exposes dollars.
class Listing {
  const Listing({
    required this.id,
    required this.title,
    required this.price,
    required this.sellerName,
    required this.category,
    this.size,
    this.condition = 'Good',
    this.description = '',
    this.imageUrl,
    this.createdAt,
  });

  final String id;
  final String title;
  final double price;
  final String sellerName;
  final String category;

  /// Clothing size, null for things that do not have one (mugs, tickets...).
  final String? size;
  final String condition;
  final String description;

  /// Absolute URL of the listing photo, or null when the seller posted none.
  final String? imageUrl;

  /// When the listing was posted; null for listings built in code.
  final DateTime? createdAt;

  /// [baseUrl] resolves the server-relative `/images/...` path the API returns
  /// into something [Image.network] can actually fetch.
  factory Listing.fromJson(Map<String, dynamic> json, {Uri? baseUrl}) =>
      Listing(
        id: json['id'] as String,
        title: json['title'] as String,
        price: (json['priceCents'] as int) / 100,
        sellerName: json['sellerName'] as String,
        category: json['category'] as String,
        size: json['size'] as String?,
        condition: json['condition'] as String? ?? 'Good',
        description: json['description'] as String? ?? '',
        imageUrl: switch (json['imageUrl']) {
          final String path when baseUrl != null =>
            baseUrl.resolve(path).toString(),
          final String path => path,
          _ => null,
        },
        createdAt: switch (json['createdAt']) {
          final String raw => DateTime.tryParse(raw),
          _ => null,
        },
      );

  String get formattedPrice => '\$${price.toStringAsFixed(2)}';

  /// "Just now", "3h ago", "2d ago"... for the detail screen; null if unknown.
  String? postedAgo([DateTime? now]) {
    final posted = createdAt;
    if (posted == null) return null;
    final age = (now ?? DateTime.now()).difference(posted);
    if (age.inMinutes < 1) return 'Just now';
    if (age.inHours < 1) return '${age.inMinutes}m ago';
    if (age.inDays < 1) return '${age.inHours}h ago';
    if (age.inDays < 30) return '${age.inDays}d ago';
    return '${(age.inDays / 30).floor()}mo ago';
  }

  /// Used by the search bar on the browse tab.
  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return title.toLowerCase().contains(q) ||
        category.toLowerCase().contains(q) ||
        sellerName.toLowerCase().contains(q) ||
        description.toLowerCase().contains(q);
  }
}
