/// How the user provided this outfit — kept separate from the existing
/// `OutfitSource` enum (tryon_result.dart), which drives the try-on
/// session itself and has no `catalog`-less shape that fits here.
enum MyOutfitSource { camera, gallery, aiDescribed }

extension MyOutfitSourceX on MyOutfitSource {
  static MyOutfitSource fromName(String name) {
    return MyOutfitSource.values.firstWhere(
      (s) => s.name == name,
      orElse: () => MyOutfitSource.gallery,
    );
  }
}

/// Mirrors a document in the `myOutfits` Firestore collection — one doc
/// per outfit a user has captured, uploaded, or described into their
/// personal collection (shown merged with the shared catalog on the
/// Outfit Collection screen).
class MyOutfit {
  const MyOutfit({
    required this.id,
    required this.userId,
    required this.name,
    required this.source,
    this.photoBase64,
    this.aiDescriptionMap,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String name;
  final MyOutfitSource source;

  /// Base64-encoded JPEG, set when source is camera/gallery. Stored
  /// directly in Firestore (not a Storage URL) so it can be decoded and
  /// reused as real Gemini input later — see CLAUDE.md's CORS notes.
  final String? photoBase64;

  /// Set when source is aiDescribed — same shape as
  /// `AiOutfitDescription.toMap()`.
  final Map<String, String>? aiDescriptionMap;

  final DateTime createdAt;

  factory MyOutfit.fromMap(Map<String, dynamic> map, String id) {
    return MyOutfit(
      id: id,
      userId: map['userId'] as String? ?? '',
      name: map['name'] as String? ?? 'My outfit',
      source: MyOutfitSourceX.fromName(map['source'] as String? ?? 'gallery'),
      photoBase64: map['photoBase64'] as String?,
      aiDescriptionMap: (map['aiDescriptionMap'] as Map?)
          ?.map((key, value) => MapEntry(key.toString(), value.toString())),
      createdAt: _parseDate(map['createdAt']) ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'name': name,
      'source': source.name,
      'photoBase64': photoBase64,
      'aiDescriptionMap': aiDescriptionMap,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  /// Same defensive Timestamp/String/null handling used by the other
  /// Firestore-backed models in this app.
  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}
