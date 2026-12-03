import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// The photo for a listing, falling back to a placeholder box whenever a
/// listing has no photo or the image cannot be loaded.
///
/// The photo always *covers* the box it is given (cropping, never
/// stretching), so callers decide the shape — usually with an [AspectRatio] —
/// and every screen size gets an undistorted image.
class ListingPhoto extends StatelessWidget {
  const ListingPhoto({super.key, required this.imageUrl, this.iconSize = 40});

  final String? imageUrl;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: double.infinity,
      height: double.infinity,
      color: LsuColors.surfaceMuted,
      child: Icon(
        Icons.photo_outlined,
        size: iconSize,
        color: LsuColors.purple.withValues(alpha: 0.45),
      ),
    );
    final url = imageUrl;
    if (url == null) return placeholder;
    return Image.network(
      url,
      width: double.infinity,
      height: double.infinity,
      fit: BoxFit.cover,
      alignment: Alignment.center,
      filterQuality: FilterQuality.medium,
      errorBuilder: (context, error, stackTrace) => placeholder,
      loadingBuilder: (context, child, progress) =>
          progress == null ? child : placeholder,
    );
  }
}
