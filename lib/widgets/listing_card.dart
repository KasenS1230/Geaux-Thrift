import 'package:flutter/material.dart';

import '../models/listing.dart';
import '../theme/app_theme.dart';
import 'listing_photo.dart';

/// Height of the text block under a card's photo at the default text size.
/// The browse grid adds this to the photo height so every card has the same
/// shape and the photo is never squashed or stretched.
const listingCardInfoHeight = 84.0;

/// One item tile in the browse grid: photo on top (with a condition badge),
/// then price, title and seller.
class ListingCard extends StatelessWidget {
  const ListingCard({super.key, required this.listing, required this.onTap});

  final Listing listing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Always square: the photo is cropped to fit, never stretched,
            // whatever width the grid gives the card.
            AspectRatio(
              aspectRatio: 1,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ListingPhoto(imageUrl: listing.imageUrl),
                  Positioned(
                    left: Gap.sm,
                    top: Gap.sm,
                    child: _ConditionBadge(condition: listing.condition),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.md, 10, Gap.md, Gap.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    listing.formattedPrice,
                    style: textTheme.titleMedium?.copyWith(
                      color: LsuColors.purple,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: Gap.xs),
                  Text(
                    listing.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    listing.size == null
                        ? listing.sellerName
                        : '${listing.sellerName} · Size ${listing.size}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(height: 1.2),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small frosted pill over the photo, e.g. "Like new".
class _ConditionBadge extends StatelessWidget {
  const _ConditionBadge({required this.condition});

  final String condition;

  @override
  Widget build(BuildContext context) {
    if (condition.trim().isEmpty) return const SizedBox.shrink();
    final isNew = condition == 'New with tags';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isNew ? LsuColors.gold : Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(Radii.pill),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: 3),
        child: Text(
          condition,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: LsuColors.purple,
            height: 1.2,
          ),
        ),
      ),
    );
  }
}
