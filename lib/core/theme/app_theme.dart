import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../constants/app_constants.dart';

/// One theme object consumed by MaterialApp. Keeping this separate from
/// constants means we can swap fonts later without touching screen code,
/// since screens should reference Theme.of(context) rather than AppColors
/// directly wherever possible.
///
/// Font pairing: Manrope for headlines (geometric, more distinctive than
/// default system sans) and Inter for body/UI chrome (proven legibility
/// at small sizes — matters on dense screens like the credits store).
class AppTheme {
  AppTheme._();

  static TextStyle _headline(double size, {FontWeight weight = FontWeight.w700}) {
    return GoogleFonts.manrope(
      fontSize: size,
      fontWeight: weight,
      color: AppColors.textPrimary,
      letterSpacing: -0.2,
    );
  }

  static TextStyle _body(double size, {Color? color, FontWeight weight = FontWeight.w400}) {
    return GoogleFonts.inter(
      fontSize: size,
      fontWeight: weight,
      color: color ?? AppColors.textPrimary,
    );
  }

  /// Category label above a describe-outfit input — deliberately larger
  /// and bolder than the input text below it (inputText), so the field
  /// name dominates and the typed content reads as secondary detail.
  /// That size gap is what makes the form feel considered rather than
  /// every line shouting at the same volume.
  static TextStyle get categoryLabel => GoogleFonts.inter(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
      );

  /// Typed/placeholder text inside the violet-sheen describe-outfit
  /// inputs. Intentionally smaller than categoryLabel (13px) above —
  /// see note there. Pass explicitly to TextField's `style:`, since
  /// these inputs bypass InputDecorationTheme entirely (see
  /// outfitDescribeInputDecoration below).
  static const TextStyle inputText = TextStyle(
    fontSize: 12,
    color: Colors.white,
  );

  static TextStyle get inputHint => GoogleFonts.inter(
        fontSize: 12,
        color: Colors.white.withValues(alpha: 0.45),
      );

  /// The "shiny" diagonal violet sheen used specifically on the AI
  /// describe-outfit category inputs. This needs a real BoxDecoration
  /// (LinearGradient), which InputDecorationTheme.fillColor can't
  /// express — that field only accepts a flat Color. So these inputs
  /// wrap a borderless TextField in a Container using this decoration,
  /// rather than going through the global inputDecorationTheme below.
  static const BoxDecoration outfitDescribeInputDecoration = BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0x52A855F7), Color(0x2E7C3AED)],
    ),
    borderRadius: BorderRadius.all(Radius.circular(AppRadius.md)),
    border: Border.fromBorderSide(
      BorderSide(color: Color(0x80C9A6FF), width: 1),
    ),
  );

  /// Same sheen, focused state — border brightens so the active field
  /// is unambiguous even though all fields share one tinted family.
  static const BoxDecoration outfitDescribeInputDecorationFocused = BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0x6BA855F7), Color(0x402D1F5C)],
    ),
    borderRadius: BorderRadius.all(Radius.circular(AppRadius.md)),
    border: Border.fromBorderSide(
      BorderSide(color: AppColors.accentLavender, width: 1.5),
    ),
  );

  /// The one deliberate gradient moment per screen — use sparingly.
  /// Reach for this on hero cards only, never on buttons or repeated
  /// list items, or it stops being a signature and becomes wallpaper.
  static const BoxDecoration heroGradient = BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [AppColors.gradientStart, AppColors.gradientEnd],
      stops: [0.0, 0.6],
    ),
    borderRadius: BorderRadius.all(Radius.circular(AppRadius.lg)),
  );

  static ThemeData get dark {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.accent,
        primary: AppColors.accent,
        onPrimary: AppColors.textOnAccent,
        secondary: AppColors.accentLavender,
        surface: AppColors.surface,
        onSurface: AppColors.textPrimary,
        brightness: Brightness.dark,
        error: AppColors.error,
      ),
      scaffoldBackgroundColor: AppColors.background,
      fontFamily: GoogleFonts.inter().fontFamily,
    );

    return base.copyWith(
      textTheme: base.textTheme.copyWith(
        headlineMedium: _headline(24),
        headlineSmall: _headline(20),
        titleLarge: _headline(17),
        titleMedium: _headline(15),
        bodyLarge: _body(16),
        bodyMedium: _body(14),
        bodySmall: _body(12, color: AppColors.textSecondary),
        labelSmall: _body(
          11,
          color: AppColors.textSecondary,
          weight: FontWeight.w600,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        titleTextStyle: _headline(17),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.accent,
          foregroundColor: AppColors.textOnAccent,
          disabledBackgroundColor: AppColors.surfaceElevated,
          disabledForegroundColor: AppColors.textTertiary,
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600),
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          minimumSize: const Size.fromHeight(52),
          side: const BorderSide(color: AppColors.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.accentLavender,
          textStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        // Matches the surface color used by cards/thumbnails on Home —
        // AppColors.surface, not surfaceElevated — so text inputs read
        // as part of the same visual family rather than a slightly
        // different shade.
        fillColor: AppColors.surface,
        hintStyle: _body(14, color: AppColors.textSecondary),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.border, width: 0.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.border, width: 0.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.accentLight, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.error, width: 1),
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: const BorderSide(color: AppColors.border, width: 0.5),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.borderLight,
        thickness: 0.5,
        space: 0,
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: AppColors.background,
        selectedItemColor: AppColors.accentLight,
        unselectedItemColor: AppColors.textTertiary,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        selectedLabelStyle: _body(10, weight: FontWeight.w600),
        unselectedLabelStyle: _body(10),
      ),
      iconTheme: const IconThemeData(color: AppColors.textPrimary),
      splashColor: AppColors.accent.withValues(alpha: 0.12),
      highlightColor: Colors.transparent,
    );
  }
}
