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
    this.outfitSource,
    this.selectedOutfit,
    this.aiDescription,
    this.outfitPhotoPath,
    this.outfitPhotoMimeType,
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

  bool get hasPhoto => userPhotoPath != null;

  bool get isReadyToGenerate {
    if (!hasPhoto) return false;
    switch (outfitSource) {
      case OutfitSource.catalog:
        return selectedOutfit != null;
      case OutfitSource.aiDescribed:
        return aiDescription?.hasAnyEntry ?? false;
      case OutfitSource.camera:
      case OutfitSource.gallery:
        return outfitPhotoPath != null;
      case null:
        return false;
    }
  }

  TryOnSessionState copyWith({
    String? userPhotoPath,
    String? userPhotoMimeType,
    OutfitSource? outfitSource,
    Outfit? selectedOutfit,
    AiOutfitDescription? aiDescription,
    String? outfitPhotoPath,
    String? outfitPhotoMimeType,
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
      outfitSource: outfitSource ?? this.outfitSource,
      selectedOutfit: selectedOutfit ?? this.selectedOutfit,
      aiDescription: aiDescription ?? this.aiDescription,
      outfitPhotoPath: outfitPhotoPath ?? this.outfitPhotoPath,
      outfitPhotoMimeType: outfitPhotoMimeType ?? this.outfitPhotoMimeType,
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

  void chooseSource(OutfitSource source) {
    state = state.copyWith(outfitSource: source);
  }

  void selectCatalogOutfit(Outfit outfit) {
    state = state.copyWith(
      outfitSource: OutfitSource.catalog,
      selectedOutfit: outfit,
    );
  }

  void setOutfitPhoto(String path, OutfitSource source, [String? mimeType]) {
    state = state.copyWith(
      outfitPhotoPath: path,
      outfitSource: source,
      outfitPhotoMimeType: mimeType,
    );
  }

  void updateAiDescription(AiOutfitDescription description) {
    state = state.copyWith(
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
