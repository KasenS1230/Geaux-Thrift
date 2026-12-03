import 'dart:async';

import 'package:flutter/material.dart';

import '../data/listing_repository.dart';
import '../models/cart.dart';
import '../models/listing.dart';
import '../models/listing_filters.dart';
import '../theme/app_theme.dart';
import '../widgets/filter_drawer.dart';
import '../widgets/listing_card.dart';
import 'listing_detail_screen.dart';

class BrowseTab extends StatefulWidget {
  const BrowseTab({
    super.key,
    required this.query,
    required this.repository,
    required this.cart,
    this.revision = 0,
    this.filters = ListingFilters.none,
    this.onFiltersChanged,
  });
  final String query;
  final ListingRepository repository;
  final Cart cart;
  final int revision;

  /// Price, size and condition chosen in the filter sidebar.
  final ListingFilters filters;

  /// Called when a filter is removed from the active-filter chips here.
  final ValueChanged<ListingFilters>? onFiltersChanged;

  @override
  State<BrowseTab> createState() => _BrowseTabState();
}

class _BrowseTabState extends State<BrowseTab> {
  String _category = anyCategory;
  ListingSort _sort = ListingSort.newest;

  /// Chips to show. Starts with the built-ins so the row is never empty, then
  /// becomes whatever the server reports.
  List<String> _categories = fallbackCategories;
  List<Listing> _items = [];
  bool _loading = true, _more = false;
  String? _error;
  int _generation = 0;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _load();
    _loadCategories();
  }

  /// Refreshes the chip row.
  ///
  /// A failure here is silent: the built-in chips still work, and the listing
  /// request alongside it reports the same outage more usefully.
  Future<void> _loadCategories() async {
    try {
      final categories = await widget.repository.fetchCategories();
      if (!mounted) return;
      setState(() {
        _categories = categories;
        // A category can only be added, never removed, so the selection stays
        // valid; guard anyway rather than leave a chip selected that is gone.
        if (_category != anyCategory && !categories.contains(_category)) {
          _category = anyCategory;
          _load();
        }
      });
    } on ListingApiException {
      // Keep whatever chips are already showing.
    }
  }

  @override
  void didUpdateWidget(covariant BrowseTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query ||
        oldWidget.revision != widget.revision) {
      _debounce?.cancel();
      // Invalidate requests immediately, before the new search starts.
      _generation++;
      _loading = true;
      _error = null;
      if (oldWidget.revision != widget.revision) _loadCategories();
      _debounce = Timer(const Duration(milliseconds: 300), () => _load());
    } else if (oldWidget.filters != widget.filters) {
      // Filter changes come from a button press, so load right away.
      _debounce?.cancel();
      _generation++;
      _loading = true;
      _error = null;
      _debounce = Timer(Duration.zero, () => _load());
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _load({bool append = false}) async {
    _debounce?.cancel();
    final generation = ++_generation;
    final filters = widget.filters;
    setState(() {
      _loading = true;
      _error = null;
      if (!append) _items = [];
    });
    try {
      final page = await widget.repository.fetch(
        query: widget.query,
        category: _category,
        minPriceCents: filters.minPriceCents,
        maxPriceCents: filters.maxPriceCents,
        sizes: filters.orderedSizes,
        conditions: filters.orderedConditions,
        sort: _sort,
        offset: append ? _items.length : 0,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _items = [..._items, ...page];
        _more = page.length == 50;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _loading = false;
        _error = error is ListingApiException
            ? error.message
            : 'Could not load listings. Please try again.';
      });
    }
  }

  void _setSort(ListingSort sort) {
    if (sort == _sort) return;
    _sort = sort;
    _load();
  }

  void _openListing(Listing listing) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ListingDetailScreen(listing: listing, cart: widget.cart),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    // Phones get 16px gutters; anything wider gets a bit more air.
    final gutter = width < Breakpoints.compact ? Gap.lg : Gap.xl;

    return MaxWidth(
      child: Column(
        children: [
          _CategoryRow(
            gutter: gutter,
            categories: [anyCategory, ..._categories],
            selected: _category,
            onSelected: (category) {
              if (category == _category) return;
              _category = category;
              _load();
            },
          ),
          _Toolbar(
            gutter: gutter,
            filters: widget.filters,
            sort: _sort,
            onSort: _setSort,
            onFiltersChanged: widget.onFiltersChanged,
          ),
          SizedBox(
            height: 3,
            child: _loading ? const LinearProgressIndicator() : null,
          ),
          if (_error != null)
            _ErrorBanner(
              message: _error!,
              onRetry: () => _load(append: _items.isNotEmpty),
            ),
          Expanded(
            child: RefreshIndicator(
              color: LsuColors.purple,
              onRefresh: () async {
                await Future.wait([_load(), _loadCategories()]);
              },
              child: _items.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        if (!_loading && _error == null)
                          _EmptyState(hasFilters: !widget.filters.isEmpty),
                      ],
                    )
                  : LayoutBuilder(
                      builder: (context, constraints) => GridView.builder(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(
                          gutter,
                          Gap.sm,
                          gutter,
                          Gap.xl,
                        ),
                        gridDelegate: listingGridDelegate(
                          context,
                          constraints.maxWidth - gutter * 2,
                        ),
                        itemCount: _items.length,
                        itemBuilder: (context, index) => ListingCard(
                          listing: _items[index],
                          onTap: () => _openListing(_items[index]),
                        ),
                      ),
                    ),
            ),
          ),
          if (_more && !_loading && _error == null)
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.sm),
              child: TextButton.icon(
                onPressed: () => _load(append: true),
                icon: const Icon(Icons.expand_more_rounded),
                label: const Text('Load more'),
              ),
            ),
        ],
      ),
    );
  }
}

/// Grid layout for listing cards that keeps every photo square.
///
/// The column count follows the available width (2 on phones, up to 6 on
/// wide screens), and each tile's height is its width (the photo) plus the
/// text block, scaled with the user's font size. Cards therefore keep one
/// shape at every screen size instead of stretching with a fixed aspect ratio.
SliverGridDelegate listingGridDelegate(BuildContext context, double width) {
  const spacing = Gap.md;
  const targetTileWidth = 220.0;
  final columns = (width / targetTileWidth).ceil().clamp(2, 6);
  final tileWidth = (width - spacing * (columns - 1)) / columns;
  final infoHeight = MediaQuery.textScalerOf(context)
      .scale(listingCardInfoHeight)
      .clamp(listingCardInfoHeight, double.infinity);
  return SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: columns,
    crossAxisSpacing: spacing,
    mainAxisSpacing: spacing,
    mainAxisExtent: tileWidth + infoHeight,
  );
}

/// Horizontally scrolling category chips. A Row (not a lazy ListView) so every
/// chip exists even when it is scrolled off-screen.
class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.gutter,
    required this.categories,
    required this.selected,
    required this.onSelected,
  });

  final double gutter;
  final List<String> categories;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: EdgeInsets.fromLTRB(gutter, Gap.md, gutter, Gap.xs),
    child: Row(
      children: [
        for (final category in categories)
          Padding(
            padding: const EdgeInsets.only(right: Gap.sm),
            child: ChoiceChip(
              label: Text(category),
              selected: selected == category,
              onSelected: (_) => onSelected(category),
            ),
          ),
      ],
    ),
  );
}

/// Active filters (each removable) on the left, the sort menu on the right.
class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.gutter,
    required this.filters,
    required this.sort,
    required this.onSort,
    required this.onFiltersChanged,
  });

  final double gutter;
  final ListingFilters filters;
  final ListingSort sort;
  final ValueChanged<ListingSort> onSort;
  final ValueChanged<ListingFilters>? onFiltersChanged;

  @override
  Widget build(BuildContext context) {
    void update(ListingFilters next) => onFiltersChanged?.call(next);

    final chips = <Widget>[
      // The price filter lives in the sidebar, so show it here too.
      if (filters.hasPrice)
        _ActiveFilterChip(
          icon: Icons.sell_outlined,
          label: priceRangeLabel(filters.minPriceCents, filters.maxPriceCents),
          tooltip: 'Clear price filter',
          onDeleted: () => update(filters.withoutPrice()),
        ),
      for (final size in filters.orderedSizes)
        _ActiveFilterChip(
          icon: Icons.straighten_rounded,
          label: 'Size $size',
          tooltip: 'Remove size $size',
          onDeleted: () => update(filters.withoutSize(size)),
        ),
      for (final condition in filters.orderedConditions)
        _ActiveFilterChip(
          icon: Icons.verified_outlined,
          label: condition,
          tooltip: 'Remove $condition',
          onDeleted: () => update(filters.withoutCondition(condition)),
        ),
    ];

    return Padding(
      padding: EdgeInsets.fromLTRB(gutter, Gap.xs, gutter - Gap.xs, Gap.xs),
      child: Row(
        children: [
          Expanded(
            child: chips.isEmpty
                ? const SizedBox.shrink()
                : SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: chips),
                  ),
          ),
          _SortButton(sort: sort, onSelected: onSort),
        ],
      ),
    );
  }
}

class _ActiveFilterChip extends StatelessWidget {
  const _ActiveFilterChip({
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.onDeleted,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final VoidCallback onDeleted;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: Gap.sm),
    child: InputChip(
      avatar: Icon(icon, size: 16, color: LsuColors.purple),
      label: Text(label),
      onDeleted: onDeleted,
      deleteButtonTooltipMessage: tooltip,
      // `color` (not backgroundColor) so it wins over the app chip theme.
      color: WidgetStatePropertyAll(LsuColors.gold.withValues(alpha: 0.22)),
      side: BorderSide.none,
      visualDensity: VisualDensity.compact,
    ),
  );
}

class _SortButton extends StatelessWidget {
  const _SortButton({required this.sort, required this.onSelected});

  final ListingSort sort;
  final ValueChanged<ListingSort> onSelected;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return PopupMenuButton<ListingSort>(
      tooltip: 'Sort listings',
      initialValue: sort,
      onSelected: onSelected,
      position: PopupMenuPosition.under,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.md),
      ),
      itemBuilder: (context) => [
        for (final option in ListingSort.values)
          CheckedPopupMenuItem(
            value: option,
            checked: option == sort,
            child: Text(option.label),
          ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.swap_vert_rounded,
              size: 18,
              color: LsuColors.purple,
            ),
            const SizedBox(width: Gap.xs),
            Text(
              sort.label,
              style: textTheme.labelLarge?.copyWith(color: LsuColors.purple),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(Gap.md),
    child: Column(
      children: [
        Text(message, textAlign: TextAlign.center),
        const SizedBox(height: Gap.xs),
        TextButton(onPressed: onRetry, child: const Text('Retry')),
      ],
    ),
  );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.hasFilters});

  final bool hasFilters;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.xxl, vertical: 56),
      child: Column(
        children: [
          Icon(
            Icons.search_off_rounded,
            size: 48,
            color: LsuColors.purple.withValues(alpha: 0.4),
          ),
          const SizedBox(height: Gap.md),
          Text(
            'No listings found',
            style: textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: Gap.xs),
          Text(
            hasFilters
                ? 'Try removing a filter or searching for something else.'
                : 'Try another search or post an item.',
            style: textTheme.bodyMedium?.copyWith(
              color: LsuColors.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
