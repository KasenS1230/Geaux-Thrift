import 'package:flutter_test/flutter_test.dart';
import 'package:lsupop/models/listing_filters.dart';

void main() {
  test('filters compare by value, ignoring selection order', () {
    expect(
      const ListingFilters(sizes: {'S', 'M'}),
      const ListingFilters(sizes: {'M', 'S'}),
    );
    expect(
      const ListingFilters(sizes: {'S'}),
      isNot(const ListingFilters(sizes: {'M'})),
    );
    expect(
      const ListingFilters(minPriceCents: 100).hashCode,
      const ListingFilters(minPriceCents: 100).hashCode,
    );
  });
  test('active count and removal helpers', () {
    const filters = ListingFilters(
      minPriceCents: 500,
      sizes: {'M', 'XS'},
      conditions: {'Fair'},
    );
    expect(filters.activeCount, 3);
    expect(filters.orderedSizes, ['XS', 'M']);
    expect(filters.withoutPrice().hasPrice, isFalse);
    expect(filters.withoutSize('XS').sizes, {'M'});
    expect(filters.withoutCondition('Fair').conditions, isEmpty);
    expect(ListingFilters.none.isEmpty, isTrue);
  });
  test('sort options map to the API values the server accepts', () {
    expect(ListingSort.values.map((sort) => sort.apiValue), [
      'newest',
      'price_asc',
      'price_desc',
    ]);
  });
}
