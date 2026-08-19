import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';
export 'app_colors.dart';

/// Shared frosted-glass card styling used across every screen so cards,
/// panels and list tiles share one background/border/radius language on
/// top of [GradientBackground]. Fill/border tint from [AppColors.ink], so
/// it reads as a light frost on dark backgrounds and a soft ink tint on
/// light backgrounds.
class AppCard {
  static const double radius = 20;
  static const double smallRadius = 14;

  static const double _baseBgAlpha = 0.1;
  static const double _baseBorderAlpha = 0.14;
  static const double _emphasizedBgAlpha = 0.14;
  static const double _emphasizedBorderAlpha = 0.28;

  static BoxDecoration decoration(
    BuildContext context, {
    bool emphasized = false,
    double radius = AppCard.radius,
  }) {
    final ink = context.colors.ink;
    return BoxDecoration(
      color: ink.withValues(alpha: emphasized ? _emphasizedBgAlpha : _baseBgAlpha),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: ink.withValues(
          alpha: emphasized ? _emphasizedBorderAlpha : _baseBorderAlpha,
        ),
      ),
    );
  }
}

class AppTheme {
  static ThemeData _themeFor(AppColors colors, Brightness brightness) {
    return ThemeData(
      brightness: brightness,
      textTheme: GoogleFonts.montserratTextTheme().apply(
        bodyColor: colors.ink,
        displayColor: colors.ink,
      ),
      primarySwatch: Colors.deepPurple,
      scaffoldBackgroundColor: Colors.transparent,
      extensions: [colors],

      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0, // remove shadow
        titleTextStyle: GoogleFonts.montserrat(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: colors.ink,
        ),
        iconTheme: IconThemeData(color: colors.ink),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          textStyle: GoogleFonts.montserrat(
            fontSize: 16,
            fontWeight: FontWeight.w500,
            color: colors.ink,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
    );
  }

  static ThemeData darkTheme = _themeFor(AppColors.dark, Brightness.dark);
  static ThemeData lightTheme = _themeFor(AppColors.light, Brightness.light);

  /// Kept for any code that still references the old single-theme name;
  /// resolves to the dark theme so existing behavior is unchanged.
  static ThemeData materialTheme = darkTheme;
}
