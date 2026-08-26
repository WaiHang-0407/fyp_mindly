import 'package:flutter/material.dart';

/// Semantic color tokens shared by every screen. Two roles cover almost
/// the whole app:
///  - [ink]: primary content color on the app's own background (white in
///    dark mode, near-navy in light mode).
///  - [inkInverse]: the opposite — used for content sitting on an
///    inverted/white surface regardless of app theme (e.g. a white pill
///    button's label).
/// Both are swapped as a pair, so anything already paired with
/// `Colors.white` as a surface and a dark navy as its label keeps working
/// once both are read from tokens.
class AppColors extends ThemeExtension<AppColors> {
  final Color gradientCenter;
  final Color gradientEdge;
  final Color ink;
  final Color inkInverse;
  final Color accent;
  final Color accentSecondary;
  final Color success;
  final Color danger;
  final Color warning;
  final Color dialogSurface;

  const AppColors({
    required this.gradientCenter,
    required this.gradientEdge,
    required this.ink,
    required this.inkInverse,
    required this.accent,
    required this.accentSecondary,
    required this.success,
    required this.danger,
    required this.warning,
    required this.dialogSurface,
  });

  static const dark = AppColors(
    gradientCenter: Color(0xFF113468),
    gradientEdge: Color(0xFF000022),
    ink: Colors.white,
    inkInverse: Color(0xFF10182E),
    accent: Color(0xFF9FE7D3),
    accentSecondary: Color(0xFFB9C7FF),
    success: Color(0xFF7CF29C),
    danger: Colors.redAccent,
    warning: Colors.amber,
    dialogSurface: Color(0xFF1A2340),
  );

  static const light = AppColors(
    gradientCenter: Colors.white,
    gradientEdge: Color(0xFFA8E6B4),
    ink: Color(0xFF1B2B20),
    inkInverse: Colors.white,
    accent: Color(0xFF1FBD73),
    accentSecondary: Color(0xFF7EE8A8),
    success: Color(0xFF2FAE5B),
    danger: Color(0xFFD2394A),
    warning: Color(0xFFB4791F),
    dialogSurface: Color(0xFFDCF3E1),
  );

  @override
  AppColors copyWith({
    Color? gradientCenter,
    Color? gradientEdge,
    Color? ink,
    Color? inkInverse,
    Color? accent,
    Color? accentSecondary,
    Color? success,
    Color? danger,
    Color? warning,
    Color? dialogSurface,
  }) {
    return AppColors(
      gradientCenter: gradientCenter ?? this.gradientCenter,
      gradientEdge: gradientEdge ?? this.gradientEdge,
      ink: ink ?? this.ink,
      inkInverse: inkInverse ?? this.inkInverse,
      accent: accent ?? this.accent,
      accentSecondary: accentSecondary ?? this.accentSecondary,
      success: success ?? this.success,
      danger: danger ?? this.danger,
      warning: warning ?? this.warning,
      dialogSurface: dialogSurface ?? this.dialogSurface,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      gradientCenter: Color.lerp(gradientCenter, other.gradientCenter, t)!,
      gradientEdge: Color.lerp(gradientEdge, other.gradientEdge, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      inkInverse: Color.lerp(inkInverse, other.inkInverse, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSecondary: Color.lerp(accentSecondary, other.accentSecondary, t)!,
      success: Color.lerp(success, other.success, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      dialogSurface: Color.lerp(dialogSurface, other.dialogSurface, t)!,
    );
  }
}

extension AppColorsX on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}
