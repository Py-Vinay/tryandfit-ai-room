/// How the outfit half of a try-on was sourced — drives both analytics
/// (which path users actually use) and how the result screen labels
/// the generation ("Business formal" vs "Your custom look").
enum OutfitSource { catalog, camera, gallery, aiDescribed }

enum TryOnStatus { pending, processing, completed, failed }

/// Mirrors a document in the `tryOnHistory` Firestore collection.
/// One document per generation attempt, successful or not — keeping
/// failed attempts (rather than deleting them) lets support diagnose
/// "it charged me but didn't work" reports.
class TryOnResult {
  const TryOnResult({
    required this.id,
    required this.userId,
    required this.userPhotoUrl,
    this.userPhotoThumbnailBase64,
    required this.outfitSource,
    this.outfitId,
    this.outfitName,
    this.aiPromptUsed,
    required this.status,
    this.resultImageUrl,
    this.resultThumbnailBase64,
    this.errorMessage,
    required this.creditsCost,
    required this.createdAt,
    this.completedAt,
    this.isSaved = false,
  });

  final String id;
  final String userId;
  final String userPhotoUrl;

  /// Small base64-encoded JPEG stored directly in the doc, used for the
  /// History list thumbnail. `userPhotoUrl` is a Firebase Storage URL,
  /// which `Image.network()` can't load on Flutter Web due to Storage
  /// CORS — see CLAUDE.md. Null for entries created before this field
  /// existed.
  final String? userPhotoThumbnailBase64;

  final OutfitSource outfitSource;

  /// Set when outfitSource == catalog — references Outfit.id.
  final String? outfitId;

  /// Display label shown on the result screen. For catalog items this
  /// is the Outfit.name; for AI-described looks it's a short synthesized
  /// label (e.g. first 2-3 filled categories joined).
  final String? outfitName;

  /// Set when outfitSource == aiDescribed — the exact prompt sent,
  /// stored for debugging generation quality and for "try again with
  /// edits" flows later.
  final String? aiPromptUsed;

  final TryOnStatus status;
  final String? resultImageUrl;

  /// Small base64-encoded JPEG of the *generated* look (new outfit) —
  /// this is what History/Saved Looks tiles should display, not
  /// [userPhotoThumbnailBase64]. Set once generation completes
  /// (`FirestoreService.completeTryOn()`); null for pending/failed
  /// attempts and for entries created before this field existed.
  final String? resultThumbnailBase64;

  final String? errorMessage;

  final int creditsCost;
  final DateTime createdAt;
  final DateTime? completedAt;

  /// Whether the user bookmarked this look — drives the "Saved looks"
  /// screen and Profile stat. Toggled via `FirestoreService.setSaved()`.
  final bool isSaved;

  factory TryOnResult.fromMap(Map<String, dynamic> map, String id) {
    return TryOnResult(
      id: id,
      userId: map['userId'] as String? ?? '',
      userPhotoUrl: map['userPhotoUrl'] as String? ?? '',
      userPhotoThumbnailBase64: map['userPhotoThumbnailBase64'] as String?,
      outfitSource: OutfitSource.values.firstWhere(
        (s) => s.name == map['outfitSource'],
        orElse: () => OutfitSource.catalog,
      ),
      outfitId: map['outfitId'] as String?,
      outfitName: map['outfitName'] as String?,
      aiPromptUsed: map['aiPromptUsed'] as String?,
      status: TryOnStatus.values.firstWhere(
        (s) => s.name == map['status'],
        orElse: () => TryOnStatus.pending,
      ),
      resultImageUrl: map['resultImageUrl'] as String?,
      resultThumbnailBase64: map['resultThumbnailBase64'] as String?,
      errorMessage: map['errorMessage'] as String?,
      creditsCost: map['creditsCost'] as int? ?? 1,
      createdAt: _parseDate(map['createdAt']) ?? DateTime.now(),
      completedAt: _parseDate(map['completedAt']),
      isSaved: map['isSaved'] as bool? ?? false,
    );
  }

  /// Firestore `Timestamp` values arrive here already converted to
  /// `DateTime` by `FirestoreService._convertTimestamps`, but this stays
  /// defensive about a raw ISO string too (e.g. if ever read from a
  /// source that didn't run that conversion).
  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'userPhotoUrl': userPhotoUrl,
      'outfitSource': outfitSource.name,
      'outfitId': outfitId,
      'outfitName': outfitName,
      'aiPromptUsed': aiPromptUsed,
      'status': status.name,
      'resultImageUrl': resultImageUrl,
      'errorMessage': errorMessage,
      'creditsCost': creditsCost,
      'createdAt': createdAt.toIso8601String(),
      'completedAt': completedAt?.toIso8601String(),
    };
  }

  TryOnResult copyWith({
    TryOnStatus? status,
    String? resultImageUrl,
    String? errorMessage,
    DateTime? completedAt,
    bool? isSaved,
  }) {
    return TryOnResult(
      id: id,
      userId: userId,
      userPhotoUrl: userPhotoUrl,
      userPhotoThumbnailBase64: userPhotoThumbnailBase64,
      outfitSource: outfitSource,
      outfitId: outfitId,
      outfitName: outfitName,
      aiPromptUsed: aiPromptUsed,
      status: status ?? this.status,
      resultImageUrl: resultImageUrl ?? this.resultImageUrl,
      resultThumbnailBase64: resultThumbnailBase64,
      errorMessage: errorMessage ?? this.errorMessage,
      creditsCost: creditsCost,
      createdAt: createdAt,
      completedAt: completedAt ?? this.completedAt,
      isSaved: isSaved ?? this.isSaved,
    );
  }
}
