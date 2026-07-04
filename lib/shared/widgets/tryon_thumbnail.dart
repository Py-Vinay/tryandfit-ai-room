import 'dart:convert';
import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';
import '../models/tryon_result.dart';

/// Prefers the generated result's thumbnail (the actual try-on look, new
/// outfit and all) since that's what a History/Saved Looks entry is
/// really about. Falls back to the original uploaded photo's thumbnail
/// for pending/failed attempts or entries from before this field
/// existed, then to `userPhotoUrl` via `Image.network` (works on
/// Android, but typically shows the fallback icon on Flutter Web due to
/// Firebase Storage CORS — see CLAUDE.md), then to a generic icon.
class TryOnThumbnail extends StatelessWidget {
  const TryOnThumbnail({super.key, required this.result});

  final TryOnResult result;

  static const _fallbackIcon = Icon(Icons.checkroom,
      color: AppColors.accentLavender, size: 22);

  @override
  Widget build(BuildContext context) {
    final thumbnailBase64 =
        result.resultThumbnailBase64 ?? result.userPhotoThumbnailBase64;
    if (thumbnailBase64 != null && thumbnailBase64.isNotEmpty) {
      try {
        final bytes = base64Decode(thumbnailBase64);
        return Image.memory(bytes,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _fallbackIcon);
      } catch (_) {
        return _fallbackIcon;
      }
    }
    if (result.userPhotoUrl.isNotEmpty) {
      return Image.network(result.userPhotoUrl,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _fallbackIcon);
    }
    return _fallbackIcon;
  }
}
