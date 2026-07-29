import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Shared frosted-glass card styling used across every screen so cards,
/// panels and list tiles share one background/border/radius language on
/// top of [GradientBackground].
class AppCard {
  static const double radius = 20;
  static const double smallRadius = 14;

  static const double _baseBgAlpha = 0.1;
  static const double _baseBorderAlpha = 0.14;
  static const double _emphasizedBgAlpha = 0.14;
  static const double _emphasizedBorderAlpha = 0.28;

  static BoxDecoration decoration({
    bool emphasized = false,
    double radius = AppCard.radius,
  }) {
    return BoxDecoration(
      color: Colors.white.withValues(
        alpha: emphasized ? _emphasizedBgAlpha : _baseBgAlpha,
      ),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: Colors.white.withValues(
          alpha: emphasized ? _emphasizedBorderAlpha : _baseBorderAlpha,
        ),
      ),
    );
  }
}

class AppTheme {
  static ThemeData materialTheme = ThemeData(
    textTheme: GoogleFonts.montserratTextTheme().apply(
      bodyColor: Colors.white,
      displayColor: Colors.white,
    ),
    primarySwatch: Colors.deepPurple,
    scaffoldBackgroundColor: Colors.transparent,

    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0, // remove shadow
      titleTextStyle: GoogleFonts.montserrat(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: Colors.white,
      ),
      iconTheme: const IconThemeData(color: Colors.white),
    ),

    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        textStyle: GoogleFonts.montserrat(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: Colors.white,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
    ),
  );
}
