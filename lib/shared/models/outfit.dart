import 'outfit_category.dart';

/// Mirrors a document in the `outfitCatalog` Firestore collection.
/// These are the pre-made, browsable outfits shown on the catalog
/// screen — distinct from AiOutfitDescription, which is free-text the
/// user types themselves rather than picking from a curated set.
/// Managed via the hidden Developer screen (see `AppConfig.developerEmail`).
class Outfit {
  const Outfit({
    required this.id,
    required this.name,
    required this.imageUrl,
    required this.category,
    this.tags = const [],
    this.isFeatured = false,
    this.affiliateLink,
  });

  final String id;
  final String name;
  final String imageUrl;
  final OutfitCategory category;
  final List<String> tags;
  final bool isFeatured;

  /// Set when this catalog item links to a real product (e.g. a Myntra
  /// listing) — the "Buy this" affiliate link, entered by hand via the
  /// Developer screen until a real feed integration exists.
  final String? affiliateLink;

  factory Outfit.fromMap(Map<String, dynamic> map, String id) {
    return Outfit(
      id: id,
      name: map['name'] as String? ?? 'Untitled outfit',
      imageUrl: map['imageUrl'] as String? ?? '',
      category: OutfitCategoryX.fromKey(map['category'] as String? ?? 'top_wear'),
      tags: (map['tags'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      isFeatured: map['isFeatured'] as bool? ?? false,
      affiliateLink: map['affiliateLink'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'imageUrl': imageUrl,
      'category': category.key,
      'tags': tags,
      'isFeatured': isFeatured,
      'affiliateLink': affiliateLink,
    };
  }
}
