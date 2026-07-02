enum OutfitCategory {
  topWear,
  bottomWear,
  footwear,
  jacketCoat,
  headwear,
  eyewear,
  accessories,
  jewelry,
}

extension OutfitCategoryX on OutfitCategory {
  String get label {
    switch (this) {
      case OutfitCategory.topWear: return 'Top wear';
      case OutfitCategory.bottomWear: return 'Bottom wear';
      case OutfitCategory.footwear: return 'Footwear';
      case OutfitCategory.jacketCoat: return 'Jacket / coat';
      case OutfitCategory.headwear: return 'Headwear';
      case OutfitCategory.eyewear: return 'Eyewear';
      case OutfitCategory.accessories: return 'Accessories';
      case OutfitCategory.jewelry: return 'Jewelry';
    }
  }

  String get icon {
    switch (this) {
      case OutfitCategory.topWear: return '👕';
      case OutfitCategory.bottomWear: return '👖';
      case OutfitCategory.footwear: return '👟';
      case OutfitCategory.jacketCoat: return '🧥';
      case OutfitCategory.headwear: return '🧢';
      case OutfitCategory.eyewear: return '🕶️';
      case OutfitCategory.accessories: return '👜';
      case OutfitCategory.jewelry: return '💍';
    }
  }

  String get placeholder {
    switch (this) {
      case OutfitCategory.topWear: return 'e.g. white linen shirt, oversized fit';
      case OutfitCategory.bottomWear: return 'e.g. navy tailored trousers';
      case OutfitCategory.footwear: return 'e.g. white leather sneakers';
      case OutfitCategory.jacketCoat: return 'e.g. tan suede bomber jacket';
      case OutfitCategory.headwear: return 'e.g. black wool beanie';
      case OutfitCategory.eyewear: return 'e.g. round tortoiseshell sunglasses';
      case OutfitCategory.accessories: return 'e.g. leather belt, canvas tote bag';
      case OutfitCategory.jewelry: return 'e.g. gold hoop earrings, thin chain';
    }
  }

  String get key {
    switch (this) {
      case OutfitCategory.topWear: return 'top_wear';
      case OutfitCategory.bottomWear: return 'bottom_wear';
      case OutfitCategory.footwear: return 'footwear';
      case OutfitCategory.jacketCoat: return 'jacket_coat';
      case OutfitCategory.headwear: return 'headwear';
      case OutfitCategory.eyewear: return 'eyewear';
      case OutfitCategory.accessories: return 'accessories';
      case OutfitCategory.jewelry: return 'jewelry';
    }
  }

  static OutfitCategory fromKey(String key) {
    return OutfitCategory.values.firstWhere(
      (c) => c.key == key,
      orElse: () => OutfitCategory.topWear,
    );
  }
}
