import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:url_launcher/url_launcher.dart';
import '../widgets/photo_viewer_screen.dart';

/// Decodes [sourceBytes], resizes so its longest side is [maxDimension],
/// re-encodes as JPEG at [quality], and returns it base64-encoded — small
/// enough to store directly in a Firestore document field (well under the
/// 1MB doc limit), which sidesteps Firebase Storage's CORS restriction on
/// `Image.network()` on Flutter Web (see CLAUDE.md).
///
/// Returns null if the bytes can't be decoded as an image.
String? generateThumbnailBase64(
  Uint8List sourceBytes, {
  int maxDimension = 160,
  int quality = 60,
}) {
  debugPrint('[ImageUtils] generateThumbnailBase64: sourceBytes.length=${sourceBytes.length}');
  try {
    final decoded = img.decodeImage(sourceBytes);
    if (decoded == null) {
      debugPrint('[ImageUtils] img.decodeImage returned null — could not decode source bytes');
      return null;
    }
    debugPrint('[ImageUtils] decoded ${decoded.width}x${decoded.height}');

    final resized = decoded.width >= decoded.height
        ? img.copyResize(decoded, width: maxDimension)
        : img.copyResize(decoded, height: maxDimension);

    final jpegBytes = img.encodeJpg(resized, quality: quality);
    final result = base64Encode(jpegBytes);
    debugPrint('[ImageUtils] thumbnail generated: ${jpegBytes.length} bytes, base64 length=${result.length}');
    return result;
  } catch (e, st) {
    debugPrint('[ImageUtils] generateThumbnailBase64 threw: $e\n$st');
    return null;
  }
}

/// Like [generateThumbnailBase64] but sized for reuse as real Gemini
/// input later (default photo, saved outfit photo), not just a small
/// preview — kept as a separate function since the two have different
/// quality tolerances. Falls back to a smaller/lower-quality re-encode if
/// the result would sit too close to Firestore's ~1MB document limit,
/// rather than risking a rare `invalid-argument` write failure.
///
/// Returns null if the bytes can't be decoded as an image.
String? generateStorableImageBase64(
  Uint8List sourceBytes, {
  int maxDimension = 1024,
  int quality = 70,
}) {
  final result = generateThumbnailBase64(
    sourceBytes,
    maxDimension: maxDimension,
    quality: quality,
  );
  if (result != null && result.length > 900000) {
    debugPrint('[ImageUtils] storable image too large (${result.length} b64 chars), retrying smaller');
    return generateThumbnailBase64(sourceBytes, maxDimension: 800, quality: 60);
  }
  return result;
}

/// Opens a Firebase Storage image URL directly (new tab on web, external
/// app on Android) so the user can save/download it themselves. This is
/// plain browser navigation, not a script-mediated fetch, so — unlike
/// `Image.network()` — it isn't blocked by Storage's CORS restriction on
/// Flutter Web (see CLAUDE.md).
Future<void> openImageUrl(BuildContext context, String? url) async {
  if (url == null || url.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Image not available yet')),
    );
    return;
  }
  final launched =
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  if (!launched && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not open image')),
    );
  }
}

/// Shows the full result image with a "Save to phone" option, picking
/// whichever approach actually works on the current platform: a real
/// in-app viewer + native gallery save on Android/iOS, or opening the URL
/// in a new tab on web (the only thing that works there, since Storage's
/// CORS restriction blocks `Image.network()` from rendering it in-app).
Future<void> viewOrDownloadImage(BuildContext context, String? url) async {
  if (url == null || url.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Image not available yet')),
    );
    return;
  }
  if (kIsWeb) {
    await openImageUrl(context, url);
    return;
  }
  await Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => PhotoViewerScreen(imageUrl: url)),
  );
}
