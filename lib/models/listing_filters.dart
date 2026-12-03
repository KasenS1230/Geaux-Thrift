/// Clothing sizes offered when posting and filtering. Matches the server's
/// `listingSizes`; the server stores these spellings, so filters find them.
const listingSizes = ['XS', 'S', 'M', 'L', 'XL', 'XXL', 'One Size'];

/// Item conditions, best first. Matches the server's `listingConditions`.
const listingConditions = ['New with tags', 'Like new', 'Good', 'Fair'];

/// How browse results are ordered. [apiValue] is what `GET /listings?sort=`
/// expects; [label] is what the sort menu shows.
enum ListingSort {
  newest('newest', 'Newest'),
  priceLowToHigh('price_asc', 'Price: Low to High'),
  priceHighToLow('price_desc', 'Price: High to Low');

  const ListingSort(this.apiValue, this.label);
  final String apiValue;
  final String label;
}

/// Everything the filter sidebar controls. Immutable, so a change is always a
/// new object and widgets can compare old and new with `==`.
class ListingFilters {
  const ListingFilters({
    this.minPriceCents,
    this.maxPriceCents,
    this.sizes = const {},
    this.conditions = const {},
  });

  /// Price bounds in cents; null means no bound.
  final int? minPriceCents;
  final int? maxPriceCents;

  /// Selected sizes / conditions; empty means "any".
  final Set<String> sizes;
  final Set<String> conditions;

  static const none = ListingFilters();

  bool get hasPrice => minPriceCents != null || maxPriceCents != null;

  /// Number of filter groups in use, for the badge on the Filters button.
  int get activeCount =>
      (hasPrice ? 1 : 0) +
      (sizes.isNotEmpty ? 1 : 0) +
      (conditions.isNotEmpty ? 1 : 0);

  bool get isEmpty => activeCount == 0;

  ListingFilters withoutPrice() =>
      ListingFilters(sizes: sizes, conditions: conditions);

  ListingFilters withoutSize(String size) => ListingFilters(
    minPriceCents: minPriceCents,
    maxPriceCents: maxPriceCents,
    sizes: {...sizes}..remove(size),
    conditions: conditions,
  );

  ListingFilters withoutCondition(String condition) => ListingFilters(
    minPriceCents: minPriceCents,
    maxPriceCents: maxPriceCents,
    sizes: sizes,
    conditions: {...conditions}..remove(condition),
  );

  /// Selected values in the canonical (menu) order, so requests are stable.
  List<String> get orderedSizes => [
    for (final s in listingSizes)
      if (sizes.contains(s)) s,
  ];
  List<String> get orderedConditions => [
    for (final c in listingConditions)
      if (conditions.contains(c)) c,
  ];

  @override
  bool operator ==(Object other) =>
      other is ListingFilters &&
      other.minPriceCents == minPriceCents &&
      other.maxPriceCents == maxPriceCents &&
      other.sizes.length == sizes.length &&
      other.sizes.containsAll(sizes) &&
      other.conditions.length == conditions.length &&
      other.conditions.containsAll(conditions);

  @override
  int get hashCode => Object.hash(
    minPriceCents,
    maxPriceCents,
    Object.hashAllUnordered(sizes),
    Object.hashAllUnordered(conditions),
  );
}
