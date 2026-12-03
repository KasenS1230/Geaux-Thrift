import 'package:flutter/material.dart';

import '../models/cart.dart';
import '../models/listing.dart';
import '../theme/app_theme.dart';
import '../widgets/listing_photo.dart';

/// Full page for one item. This is where the "more information about the item"
/// lives — right now it shows what the model carries.
///
/// Phones and small tablets get one column (photo, then details). From
/// [Breakpoints.expanded] up, the photo sits on the left and the details on
/// the right, so the photo never becomes a giant cropped banner.
///
/// TODO(team): photo carousel (listings carry one photo today), seller profile
/// link, save/favorite button, "similar items" row, and report-listing option.
class ListingDetailScreen extends StatelessWidget {
  const ListingDetailScreen({
    super.key,
    required this.listing,
    required this.cart,
  });

  final Listing listing;
  final Cart cart;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(listing.title)),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= Breakpoints.expanded;
          final details = _Details(listing: listing, cart: cart);

          if (wide) {
            return ListView(
              padding: const EdgeInsets.all(Gap.xl),
              children: [
                MaxWidth(
                  maxWidth: 1080,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 6,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(Radii.lg),
                          child: AspectRatio(
                            aspectRatio: 1,
                            child: ListingPhoto(
                              imageUrl: listing.imageUrl,
                              iconSize: 72,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: Gap.xxl),
                      Expanded(flex: 5, child: details),
                    ],
                  ),
                ),
              ],
            );
          }

          // Single column: the photo is square on phones, but capped in
          // height on larger screens so the details stay in view.
          final photoHeight = constraints.maxWidth.clamp(0.0, 400.0);
          return ListView(
            padding: const EdgeInsets.only(bottom: Gap.xl),
            children: [
              ColoredBox(
                color: LsuColors.surfaceMuted,
                child: Center(
                  child: SizedBox(
                    width: photoHeight == constraints.maxWidth
                        ? double.infinity
                        : photoHeight,
                    height: photoHeight,
                    child: ListingPhoto(
                      imageUrl: listing.imageUrl,
                      iconSize: 72,
                    ),
                  ),
                ),
              ),
              MaxWidth(
                maxWidth: 680,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Gap.lg + 4,
                    Gap.xl - 4,
                    Gap.lg + 4,
                    0,
                  ),
                  child: details,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.listing, required this.cart});

  final Listing listing;
  final Cart cart;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final posted = listing.postedAgo();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(listing.title, style: textTheme.headlineSmall),
        const SizedBox(height: Gap.sm),
        Text(
          listing.formattedPrice,
          style: textTheme.headlineSmall?.copyWith(
            color: LsuColors.purple,
            fontWeight: FontWeight.w800,
          ),
        ),
        if (posted != null) ...[
          const SizedBox(height: Gap.xs),
          Text('Listed $posted', style: textTheme.bodySmall),
        ],
        const SizedBox(height: Gap.lg),
        Wrap(
          spacing: Gap.sm,
          runSpacing: Gap.sm,
          children: [
            _InfoChip(icon: Icons.category_outlined, label: listing.category),
            if (listing.size != null)
              _InfoChip(
                icon: Icons.straighten_rounded,
                label: 'Size ${listing.size}',
              ),
            if (listing.condition.trim().isNotEmpty)
              _InfoChip(
                icon: Icons.verified_outlined,
                label: listing.condition,
              ),
          ],
        ),
        const SizedBox(height: Gap.xl),
        _ActionButtons(listing: listing, cart: cart),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: Gap.xl),
          child: Divider(),
        ),
        Text('Description', style: textTheme.titleMedium),
        const SizedBox(height: Gap.sm),
        Text(
          listing.description.isEmpty
              ? 'No description yet.'
              : listing.description,
          style: textTheme.bodyLarge?.copyWith(
            color: listing.description.isEmpty
                ? LsuColors.textSecondary
                : LsuColors.textPrimary,
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: Gap.xl),
          child: Divider(),
        ),
        Card(
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: Gap.lg,
              vertical: Gap.xs,
            ),
            leading: CircleAvatar(
              backgroundColor: LsuColors.purple,
              child: Text(
                listing.sellerName.characters.first,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            title: Text(
              listing.sellerName,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: const Text('LSU student · joined 2025'),
            trailing: const Icon(Icons.chevron_right_rounded),
            // TODO(team): open the seller's profile page.
            onTap: () {},
          ),
        ),
      ],
    );
  }
}

/// "Message seller" and "Add to Cart": side by side when there is room,
/// stacked on narrow phones.
class _ActionButtons extends StatelessWidget {
  const _ActionButtons({required this.listing, required this.cart});

  final Listing listing;
  final Cart cart;

  @override
  Widget build(BuildContext context) {
    final message = FilledButton.icon(
      // TODO(team): start (or open) a conversation with the seller and jump
      // to the Messages tab.
      onPressed: () {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Messaging the seller is coming soon.')),
        );
      },
      icon: const Icon(Icons.chat_bubble_outline_rounded),
      label: const Text('Message seller'),
    );

    final cartButton = ListenableBuilder(
      listenable: cart,
      builder: (context, _) {
        final inCart = cart.contains(listing.id);
        return OutlinedButton.icon(
          onPressed: () {
            final messenger = ScaffoldMessenger.of(context);
            if (inCart) {
              cart.removeItem(listing.id);
              messenger.showSnackBar(
                const SnackBar(content: Text('Removed from cart')),
              );
            } else {
              cart.addItem(listing);
              messenger.showSnackBar(
                const SnackBar(content: Text('Added to cart')),
              );
            }
          },
          icon: Icon(
            inCart
                ? Icons.remove_shopping_cart_outlined
                : Icons.add_shopping_cart_outlined,
          ),
          label: Text(inCart ? 'Remove from Cart' : 'Add to Cart'),
        );
      },
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 420) {
          return Row(
            children: [
              Expanded(child: cartButton),
              const SizedBox(width: Gap.md),
              Expanded(child: message),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            message,
            const SizedBox(height: Gap.md),
            cartButton,
          ],
        );
      },
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: LsuColors.gold.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(Radii.pill),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: LsuColors.purple),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: LsuColors.purpleDark,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
