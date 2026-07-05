/// Every route path as a constant — screens push/go using these instead
/// of hardcoded strings, so a typo becomes a compile-time error (unused
/// const warning) rather than a silent runtime navigation failure.
class AppRoutes {
  AppRoutes._();

  static const splash = '/';
  static const onboarding = '/onboarding';
  static const home = '/home';

  static const camera = '/camera';
  static const outfitSourcePicker = '/outfit-source';
  static const aiDescribeOutfit = '/outfit-source/describe';
  static const myOutfits = '/my-outfits';
  static const outfitDetail = '/my-outfits/detail';

  static const processing = '/processing';
  static const result = '/result';

  static const credits = '/credits';
  static const profile = '/profile';
  static const history = '/history';
  static const purchaseHistory = '/purchase-history';
  static const savedLooks = '/saved-looks';

  static const developer = '/developer';
  static const catalogEditor = '/developer/editor';
}
