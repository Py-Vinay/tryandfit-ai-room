import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/models/ai_outfit_description.dart';
import '../../shared/models/outfit.dart';
import '../../shared/models/tryon_result.dart';
import '../../shared/services/storage_service.dart';

class TryOnSessionState {
  const TryOnSessionState({
    this.userPhotoPath,
    this.userPhotoMimeType,
    this.userPhotoBytes,
    this.justCapturedUserPhoto = false,
    this.outfitSource,
    this.selectedOutfit,
    this.aiDescription,
    this.outfitPhotoPath,
    this.outfitPhotoMimeType,
    this.outfitPhotoBytes,
    this.userPhotoUrl,
    this.outfitPhotoUrl,
    this.sessionId,
    this.resultImageUrl,
    this.resultImageBytes,
    this.resultDocId,
  });

  /// Local file path (mobile) or blob URL (web) of the user's own photo.
  final String? userPhotoPath;

  /// Real MIME type reported by the browser/OS at pick time (e.g.
  /// `image/png`). image_picker's `imageQuality` re-encoding is a no-op on
  /// Flutter Web, so the picked file's actual format can be anything —
  /// this must be captured at pick time since reconstructing an `XFile`
  /// from just the path later on loses this info.
  final String? userPhotoMimeType;

  /// Already-decoded bytes, set instead of [userPhotoPath] when the photo
  /// came from a default photo or a saved outfit's base64 rather than a
  /// fresh image_picker pick. When set, takes priority over re-reading
  /// [userPhotoPath] as a file. Always JPEG-encoded (see
  /// `generateStorableImageBase64`), so no separate mime type is tracked
  /// for it — treat it as `image/jpeg`.
  final Uint8List? userPhotoBytes;

  /// True only for the one Try On attempt right after "New try-on" (Home
  /// -> Camera). Set by `TryOnSessionNotifier.setFreshUserPhoto` and
  /// implicitly consumed/cleared the moment an outfit is picked (see
  /// `_withFreshOutfit`, which never carries it forward) — this makes it
  /// a true one-shot signal rather than "is any photo currently in
  /// session memory", which used to also (incorrectly) stay true after
  /// any earlier completed try-on this session, silently skipping the
  /// photo prompt for outfits picked directly from the Outfits tab.
  final bool justCapturedUserPhoto;

  final OutfitSource? outfitSource;

  /// Set when outfitSource == catalog.
  final Outfit? selectedOutfit;

  /// Set when outfitSource == aiDescribed.
  final AiOutfitDescription? aiDescription;

  /// Set when outfitSource == camera or gallery.
  final String? outfitPhotoPath;

  /// Real MIME type reported by the browser/OS at pick time. See
  /// [userPhotoMimeType] for why this must be captured at pick time.
  final String? outfitPhotoMimeType;

  /// Already-decoded bytes, set instead of [outfitPhotoPath] when the
  /// outfit photo came from a saved `MyOutfit`'s base64 rather than a
  /// fresh image_picker pick. Same reasoning as [userPhotoBytes].
  final Uint8List? outfitPhotoBytes;

  /// Firebase Storage download URL — set after upload in processing screen.
  final String? userPhotoUrl;

  /// Firebase Storage download URL — set after upload in processing screen.
  final String? outfitPhotoUrl;

  /// Unique ID for this try-on session, used as the Storage folder name.
  final String? sessionId;

  /// Firebase Storage URL of the Gemini-generated try-on result image.
  final String? resultImageUrl;

  /// Raw bytes of the generated image — used for immediate display on Flutter
  /// Web to avoid CORS issues fetching the Storage URL.
  final Uint8List? resultImageBytes;

  /// Firestore `tryOnHistory` doc id for this session's result — lets the
  /// Result screen toggle `isSaved` on the right doc without a live
  /// stream. Set once by `processing_screen.dart` after `saveTryOnResult`.
  final String? resultDocId;

  bool get hasPhoto => userPhotoPath != null || userPhotoBytes != null;

  bool get isReadyToGenerate {
    if (!hasPhoto) return false;
    switch (outfitSource) {
      case OutfitSource.catalog:
        return selectedOutfit != null;
      case OutfitSource.aiDescribed:
        return aiDescription?.hasAnyEntry ?? false;
      case OutfitSource.camera:
      case OutfitSource.gallery:
        return outfitPhotoPath != null || outfitPhotoBytes != null;
      case null:
        return false;
    }
  }

  TryOnSessionState copyWith({
    String? userPhotoPath,
    String? userPhotoMimeType,
    Uint8List? userPhotoBytes,
    bool? justCapturedUserPhoto,
    OutfitSource? outfitSource,
    Outfit? selectedOutfit,
    AiOutfitDescription? aiDescription,
    String? outfitPhotoPath,
    String? outfitPhotoMimeType,
    Uint8List? outfitPhotoBytes,
    String? userPhotoUrl,
    String? outfitPhotoUrl,
    String? sessionId,
    String? resultImageUrl,
    Uint8List? resultImageBytes,
    String? resultDocId,
  }) {
    return TryOnSessionState(
      userPhotoPath: userPhotoPath ?? this.userPhotoPath,
      userPhotoMimeType: userPhotoMimeType ?? this.userPhotoMimeType,
      userPhotoBytes: userPhotoBytes ?? this.userPhotoBytes,
      justCapturedUserPhoto: justCapturedUserPhoto ?? this.justCapturedUserPhoto,
      outfitSource: outfitSource ?? this.outfitSource,
      selectedOutfit: selectedOutfit ?? this.selectedOutfit,
      aiDescription: aiDescription ?? this.aiDescription,
      outfitPhotoPath: outfitPhotoPath ?? this.outfitPhotoPath,
      outfitPhotoMimeType: outfitPhotoMimeType ?? this.outfitPhotoMimeType,
      outfitPhotoBytes: outfitPhotoBytes ?? this.outfitPhotoBytes,
      userPhotoUrl: userPhotoUrl ?? this.userPhotoUrl,
      outfitPhotoUrl: outfitPhotoUrl ?? this.outfitPhotoUrl,
      sessionId: sessionId ?? this.sessionId,
      resultImageUrl: resultImageUrl ?? this.resultImageUrl,
      resultImageBytes: resultImageBytes ?? this.resultImageBytes,
      resultDocId: resultDocId ?? this.resultDocId,
    );
  }
}

class TryOnSessionNotifier extends StateNotifier<TryOnSessionState> {
  TryOnSessionNotifier() : super(const TryOnSessionState());

  void setUserPhoto(String path, [String? mimeType]) {
    state = state.copyWith(userPhotoPath: path, userPhotoMimeType: mimeType);
  }

  /// Used when the user's photo comes from decoded base64 (a fresh pick
  /// made via the Try On flow's own photo prompt) rather than being set
  /// through [setFreshUserPhoto].
  void setUserPhotoBytes(Uint8List bytes) {
    state = state.copyWith(userPhotoBytes: bytes);
  }

  /// Used specifically by "New try-on" (Home -> Camera) — marks this
  /// photo as freshly, deliberately provided, so the very next Try On
  /// tap skips its own photo prompt and uses it directly. See
  /// [TryOnSessionState.justCapturedUserPhoto].
  void setFreshUserPhoto(Uint8List bytes) {
    state = state.copyWith(userPhotoBytes: bytes, justCapturedUserPhoto: true);
  }

  void chooseSource(OutfitSource source) {
    state = state.copyWith(outfitSource: source);
  }

  /// The three outfit-selection methods below (`selectCatalogOutfit`,
  /// `setOutfitPhotoBytes`, `updateAiDescription`) each build a fresh
  /// state via this helper rather than `copyWith`, so a leftover value
  /// from a *previous* outfit pick this session (e.g. an old
  /// `aiDescription` still set from an earlier AI-described try-on)
  /// can never leak into a new one — `copyWith`'s `field ?? this.field`
  /// merge only overwrites what's explicitly passed, so switching outfit
  /// types without clearing the others previously left stale data behind
  /// that `GeminiService.generateTryOn` could pick up by mistake (it
  /// prefers `aiDescription` over `outfitName` whenever the former is
  /// non-null, regardless of the current outfit source).
  TryOnSessionState _withFreshOutfit({
    required OutfitSource outfitSource,
    Outfit? selectedOutfit,
    AiOutfitDescription? aiDescription,
    Uint8List? outfitPhotoBytes,
  }) {
    return TryOnSessionState(
      userPhotoPath: state.userPhotoPath,
      userPhotoMimeType: state.userPhotoMimeType,
      userPhotoBytes: state.userPhotoBytes,
      outfitSource: outfitSource,
      selectedOutfit: selectedOutfit,
      aiDescription: aiDescription,
      outfitPhotoBytes: outfitPhotoBytes,
    );
  }

  void selectCatalogOutfit(Outfit outfit) {
    state = _withFreshOutfit(
      outfitSource: OutfitSource.catalog,
      selectedOutfit: outfit,
    );
  }

  /// Used when the outfit photo comes from a saved `MyOutfit`'s decoded
  /// base64 rather than a fresh image_picker pick.
  void setOutfitPhotoBytes(Uint8List bytes, OutfitSource source) {
    state = _withFreshOutfit(outfitSource: source, outfitPhotoBytes: bytes);
  }

  void updateAiDescription(AiOutfitDescription description) {
    state = _withFreshOutfit(
      outfitSource: OutfitSource.aiDescribed,
      aiDescription: description,
    );
  }

  void setUploadedUrls({
    required String sessionId,
    required String userPhotoUrl,
    String? outfitPhotoUrl,
  }) {
    state = state.copyWith(
      sessionId: sessionId,
      userPhotoUrl: userPhotoUrl,
      outfitPhotoUrl: outfitPhotoUrl,
    );
  }

  void setResultImageUrl(String url) {
    state = state.copyWith(resultImageUrl: url);
  }

  void setResultImageBytes(Uint8List bytes) {
    state = state.copyWith(resultImageBytes: bytes);
  }

  void setResultDocId(String docId) {
    state = state.copyWith(resultDocId: docId);
  }

  void reset() {
    state = const TryOnSessionState();
  }
}

final tryOnSessionProvider =
    StateNotifierProvider<TryOnSessionNotifier, TryOnSessionState>(
  (ref) => TryOnSessionNotifier(),
);

final storageServiceProvider = Provider<StorageService>(
  (_) => StorageService(),
);
