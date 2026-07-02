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
    required this.outfitSource,
    this.outfitId,
    this.outfitName,
    this.aiPromptUsed,
    required this.status,
    this.resultImageUrl,
    this.errorMessage,
    required this.creditsCost,
    required this.createdAt,
    this.completedAt,
  });

  final String id;
  final String userId;
  final String userPhotoUrl;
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
  final String? errorMessage;

  final int creditsCost;
  final DateTime createdAt;
  final DateTime? completedAt;

  factory TryOnResult.fromMap(Map<String, dynamic> map, String id) {
    return TryOnResult(
      id: id,
      userId: map['userId'] as String? ?? '',
      userPhotoUrl: map['userPhotoUrl'] as String? ?? '',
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
      errorMessage: map['errorMessage'] as String?,
      creditsCost: map['creditsCost'] as int? ?? 1,
      createdAt: DateTime.tryParse(map['createdAt'] as String? ?? '') ?? DateTime.now(),
      completedAt: map['completedAt'] != null
          ? DateTime.tryParse(map['completedAt'] as String)
          : null,
    );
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
  }) {
    return TryOnResult(
      id: id,
      userId: userId,
      userPhotoUrl: userPhotoUrl,
      outfitSource: outfitSource,
      outfitId: outfitId,
      outfitName: outfitName,
      aiPromptUsed: aiPromptUsed,
      status: status ?? this.status,
      resultImageUrl: resultImageUrl ?? this.resultImageUrl,
      errorMessage: errorMessage ?? this.errorMessage,
      creditsCost: creditsCost,
      createdAt: createdAt,
      completedAt: completedAt ?? this.completedAt,
    );
  }
}
