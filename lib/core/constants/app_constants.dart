/// Central place for every fixed value used across the app.
/// Change a number here once instead of hunting through 7 screens.
///
/// DESIGN DIRECTION: vibrant violet, dark canvas. A deep near-black-violet
/// background gives the saturated purple accent something to pop against,
/// a lighter lavender carries secondary/info moments so the palette has
/// range instead of one flat purple doing every job, and one gradient
/// glow card is reserved for the single hero moment per screen.
library;

import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Brand — saturated violet, not the flat muted lilac of earlier drafts.
  static const Color accent = Color(0xFF7C3AED);
  static const Color accentLight = Color(0xFFA855F7);
  static const Color accentLavender = Color(0xFFC9A6FF);
  static const Color accentSurface = Color(0xFF2A1F4D);
  static const Color gradientStart = Color(0xFF2D1F5C);
  static const Color gradientEnd = Color(0xFF1C182A);

  // Core dark surfaces — three levels of elevation, violet-tinted black.
  static const Color background = Color(0xFF15131C);
  static const Color surface = Color(0xFF1C182A);
  static const Color surfaceElevated = Color(0xFF1E1A2B);
  static const Color surfaceSunken = Color(0xFF0F0D15);

  // Text on dark.
  static const Color textPrimary = Color(0xFFF5F3FB);
  static const Color textSecondary = Color(0xFF8A84A8);
  static const Color textTertiary = Color(0xFF5C5775);
  static const Color textOnAccent = Color(0xFFFFFFFF);

  // Borders — subtle violet-gray, since the dark background does most of the work.
  static const Color border = Color(0xFF2A2640);
  static const Color borderLight = Color(0xFF221F33);
  static const Color borderStrong = Color(0xFF34304A);

  // Semantic — kept vivid (not desaturated) to match this direction's
  // deliberately punchy, high-contrast feel.
  static const Color success = Color(0xFF4ADE80);
  static const Color successSurface = Color(0xFF16261D);
  static const Color error = Color(0xFFFB7185);
  static const Color errorSurface = Color(0xFF2A1620);
  static const Color warning = Color(0xFFFBBF24);
  static const Color warningSurface = Color(0xFF2A2316);
}

class AppSpacing {
  AppSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
}

class AppRadius {
  AppRadius._();

  // Matches the approved mockup: a bit rounder than minimal-flat,
  // short of full pill — reads considered rather than default Material.
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double pill = 999;
}

class AppDurations {
  AppDurations._();

  static const Duration fast = Duration(milliseconds: 150);
  static const Duration normal = Duration(milliseconds: 250);
  static const Duration slow = Duration(milliseconds: 400);
}

/// Business rules from the founder blueprint's monetization strategy.
/// These should eventually be read from a Firestore "remote config" doc
/// so prices can change without an app store release, but hardcoded
/// constants are fine for the MVP.
class AppConfig {
  AppConfig._();

  static const int freeCreditsOnSignup = 5;
  static const int creditsPerGeneration = 1;

  // Credit pack identifiers — MUST match product IDs configured in
  // Google Play Console and App Store Connect exactly.
  static const String packStarterId = 'credits_starter_10';
  static const String packProId = 'credits_pro_50';
  static const String packPowerId = 'credits_power_150';
  static const String subUnlimitedMonthlyId = 'sub_unlimited_monthly';

  static const List<String> allProductIds = [
    packStarterId,
    packProId,
    packPowerId,
    subUnlimitedMonthlyId,
  ];

  static const String appName = 'TryandFit AI Room';
  static const String packageId = 'com.nextgenapp.tryandfitairoom';
  static const String supportEmail = 'support@tryandfitairoom.app';
  static const String privacyPolicyUrl = 'https://tryandfitairoom.app/privacy';
  static const String termsUrl = 'https://tryandfitairoom.app/terms';

  /// Gates the hidden "Developer" menu item/screens (catalog editor) —
  /// only this account sees them. Firestore rules independently enforce
  /// the same email check server-side, so this client-side gate is just
  /// about not showing the menu item to anyone else, not the real
  /// security boundary.
  static const String developerEmail = 'vinayverma6230@gmail.com';
}
