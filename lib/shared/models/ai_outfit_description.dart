import 'outfit_category.dart';

/// The user's free-text input for the "describe with AI" flow — a map
/// from category to description, where any category can be left blank.
/// Per product decision: no category is required or marked optional;
/// the generate action just needs >=1 non-blank entry.
class AiOutfitDescription {
  AiOutfitDescription({Map<OutfitCategory, String>? entries})
      : _entries = entries ?? {};

  final Map<OutfitCategory, String> _entries;

  String textFor(OutfitCategory category) => _entries[category] ?? '';

  void setText(OutfitCategory category, String value) {
    if (value.trim().isEmpty) {
      _entries.remove(category);
    } else {
      _entries[category] = value;
    }
  }

  /// Categories with non-blank text, in enum declaration order — used
  /// both to build the AI prompt and to show the "N categories selected"
  /// counter on the describe-outfit screen.
  List<OutfitCategory> get filledCategories =>
      OutfitCategory.values.where((c) => _entries.containsKey(c)).toList();

  int get filledCount => filledCategories.length;

  bool get hasAnyEntry => _entries.isNotEmpty;

  /// Builds the natural-language prompt sent to the AI generation
  /// endpoint. Joining with newlines and a colon-separated "category:
  /// description" format keeps this readable for a human debugging logs
  /// and is simple enough for a model to parse without strict JSON.
  ///
  /// NOTE: This is a first-pass prompt format, not a final one — once
  /// Nano Banana AI is wired up for real, expect to revisit this based
  /// on actual output quality.
  String toPrompt() {
    return filledCategories
        .map((c) => '${c.label}: ${textFor(c).trim()}')
        .join('\n');
  }

  Map<String, String> toMap() {
    return _entries.map((category, text) => MapEntry(category.key, text));
  }

  factory AiOutfitDescription.fromMap(Map<String, dynamic> map) {
    final entries = <OutfitCategory, String>{};
    map.forEach((key, value) {
      if (value is String && value.trim().isNotEmpty) {
        entries[OutfitCategoryX.fromKey(key)] = value;
      }
    });
    return AiOutfitDescription(entries: entries);
  }
}
