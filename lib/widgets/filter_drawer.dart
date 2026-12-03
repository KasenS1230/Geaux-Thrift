import 'package:flutter/material.dart';

import '../data/listing_repository.dart';
import '../models/listing_filters.dart';
import '../theme/app_theme.dart';

/// "$5", "$5.50", etc. Whole dollars drop the ".00".
String formatPriceCents(int cents) => '\$${_centsToText(cents)}';

String _centsToText(int cents) =>
    cents % 100 == 0 ? '${cents ~/ 100}' : (cents / 100).toStringAsFixed(2);

/// Short label for an active price filter, e.g. "$5 – $20", "$5+", "Under $20".
String priceRangeLabel(int? minCents, int? maxCents) {
  if (minCents != null && maxCents != null) {
    return '${formatPriceCents(minCents)} – ${formatPriceCents(maxCents)}';
  }
  if (minCents != null) return '${formatPriceCents(minCents)}+';
  return 'Under ${formatPriceCents(maxCents!)}';
}

/// One-tap price ranges shown under the min/max fields.
const _presets = <(String, int?, int?)>[
  ('Under \$10', null, 1000),
  ('\$10 – \$25', 1000, 2500),
  ('\$25 – \$50', 2500, 5000),
  ('\$50+', 5000, null),
];

/// Left sidebar for Browse filters: price range, clothing size and condition.
/// Nothing applies until "Show results", so several changes cost one reload.
class FilterDrawer extends StatefulWidget {
  const FilterDrawer({
    super.key,
    this.filters = ListingFilters.none,
    required this.onApply,
  });

  /// Currently applied filters, used to pre-fill the controls.
  final ListingFilters filters;

  /// Called with the new filters when the user applies or clears.
  final ValueChanged<ListingFilters> onApply;

  @override
  State<FilterDrawer> createState() => _FilterDrawerState();
}

class _FilterDrawerState extends State<FilterDrawer> {
  late final _min = TextEditingController(
    text: widget.filters.minPriceCents == null
        ? ''
        : _centsToText(widget.filters.minPriceCents!),
  );
  late final _max = TextEditingController(
    text: widget.filters.maxPriceCents == null
        ? ''
        : _centsToText(widget.filters.maxPriceCents!),
  );
  late final Set<String> _sizes = {...widget.filters.sizes};
  late final Set<String> _conditions = {...widget.filters.conditions};
  final _form = GlobalKey<FormState>();

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  static int? _parse(String text) =>
      text.trim().isEmpty ? null : parsePriceCents(text);

  String? _validateMin(String? value) =>
      value == null || value.trim().isEmpty || parsePriceCents(value) != null
      ? null
      : 'Invalid price';

  String? _validateMax(String? value) {
    final invalid = _validateMin(value);
    if (invalid != null) return invalid;
    final min = _parse(_min.text), max = _parse(value ?? '');
    if (min != null && max != null && min > max) return 'Less than min';
    return null;
  }

  void _apply() {
    if (!_form.currentState!.validate()) return;
    widget.onApply(
      ListingFilters(
        minPriceCents: _parse(_min.text),
        maxPriceCents: _parse(_max.text),
        sizes: {..._sizes},
        conditions: {..._conditions},
      ),
    );
    Navigator.of(context).pop();
  }

  void _clear() {
    widget.onApply(ListingFilters.none);
    Navigator.of(context).pop();
  }

  void _toggle(Set<String> set, String value) =>
      setState(() => set.contains(value) ? set.remove(value) : set.add(value));

  void _pickPreset(int? min, int? max) {
    setState(() {
      _min.text = min == null ? '' : _centsToText(min);
      _max.text = max == null ? '' : _centsToText(max);
    });
    _form.currentState!.validate();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final currentMin = _parse(_min.text), currentMax = _parse(_max.text);

    // Comfortable on phones, never wider than needed on tablets/desktop.
    final width = (MediaQuery.sizeOf(context).width * 0.88).clamp(280.0, 360.0);

    return Drawer(
      width: width,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(20)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Purple header that matches the app bar, with a gold accent.
            Container(
              color: LsuColors.purple,
              padding: EdgeInsets.fromLTRB(
                20,
                MediaQuery.paddingOf(context).top + 18,
                8,
                18,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Filters',
                          style: textTheme.titleLarge?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          width: 28,
                          height: 3,
                          decoration: BoxDecoration(
                            color: LsuColors.gold,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  Gap.xl - 4,
                  Gap.xl,
                  Gap.xl - 4,
                  Gap.xl,
                ),
                children: [
                  const _SectionTitle('Price range'),
                  const SizedBox(height: Gap.md),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _PriceField(
                          controller: _min,
                          label: 'Min price',
                          validator: _validateMin,
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.fromLTRB(8, 14, 8, 0),
                        child: Text(
                          '–',
                          style: TextStyle(color: Colors.black45),
                        ),
                      ),
                      Expanded(
                        child: _PriceField(
                          controller: _max,
                          label: 'Max price',
                          validator: _validateMax,
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: Gap.lg),
                  Text(
                    'Quick picks',
                    style: textTheme.labelMedium?.copyWith(
                      color: LsuColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: Gap.sm),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (label, min, max) in _presets)
                        _PresetChip(
                          label: label,
                          selected: currentMin == min && currentMax == max,
                          onTap: () => _pickPreset(min, max),
                        ),
                    ],
                  ),
                  const _SectionDivider(),
                  _SectionTitle(
                    'Size',
                    trailing: _sizes.isEmpty
                        ? 'Any'
                        : '${_sizes.length} selected',
                  ),
                  const SizedBox(height: Gap.md),
                  Wrap(
                    spacing: Gap.sm,
                    runSpacing: Gap.sm,
                    children: [
                      for (final size in listingSizes)
                        _PresetChip(
                          label: size,
                          selected: _sizes.contains(size),
                          onTap: () => _toggle(_sizes, size),
                        ),
                    ],
                  ),
                  const _SectionDivider(),
                  _SectionTitle(
                    'Condition',
                    trailing: _conditions.isEmpty
                        ? 'Any'
                        : '${_conditions.length} selected',
                  ),
                  const SizedBox(height: Gap.md),
                  Wrap(
                    spacing: Gap.sm,
                    runSpacing: Gap.sm,
                    children: [
                      for (final condition in listingConditions)
                        _PresetChip(
                          label: condition,
                          selected: _conditions.contains(condition),
                          onTap: () => _toggle(_conditions, condition),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            // Footer actions, pinned to the bottom.
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: LsuColors.outline)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Gap.md,
                    Gap.md,
                    Gap.xl - 4,
                    Gap.md,
                  ),
                  child: Row(
                    children: [
                      TextButton(
                        onPressed: _clear,
                        style: TextButton.styleFrom(
                          foregroundColor: LsuColors.textSecondary,
                          minimumSize: const Size(64, 48),
                        ),
                        child: const Text('Clear all'),
                      ),
                      const SizedBox(width: Gap.sm),
                      Expanded(
                        child: FilledButton(
                          onPressed: _apply,
                          child: const Text('Show results'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PriceField extends StatelessWidget {
  const _PriceField({
    required this.controller,
    required this.label,
    required this.validator,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final FormFieldValidator<String> validator;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      validator: validator,
      onChanged: onChanged,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: TextInputAction.done,
      decoration: InputDecoration(
        labelText: label,
        prefixText: '\$ ',
        isDense: true,
        fillColor: LsuColors.background,
      ),
    );
  }
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Colors come from the app's chip theme (purple when selected).
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, {this.trailing});

  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(child: Text(title, style: textTheme.titleSmall)),
        if (trailing != null)
          Text(
            trailing!,
            style: textTheme.labelMedium?.copyWith(
              color: LsuColors.textSecondary,
            ),
          ),
      ],
    );
  }
}

class _SectionDivider extends StatelessWidget {
  const _SectionDivider();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: Gap.xl),
    child: Divider(),
  );
}
