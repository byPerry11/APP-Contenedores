import 'package:flutter/material.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

class AppTheme {
  static const primaryColor = Color(0xFF3B82F6); // Blue 500
  static const backgroundColor = Color(0xFF020617); // Slate 950
  static const glassColor = Color(0x1AFFFFFF); // Semi-transparent white
  static const glassBorderColor = Color(0x33FFFFFF); // Glass border

  static ShadThemeData dark() {
    return ShadThemeData(
      brightness: Brightness.dark,
      colorScheme: const ShadSlateColorScheme.dark(
        primary: primaryColor,
        background: backgroundColor,
      ),
      primaryButtonTheme: const ShadButtonTheme(
        size: ShadButtonSize.lg,
      ),
      inputTheme: ShadInputTheme(
        decoration: ShadDecoration(
          border: ShadBorder.all(
            color: glassBorderColor,
            width: 1,
            radius: const BorderRadius.all(Radius.circular(12)),
          ),
          focusedBorder: ShadBorder.all(
            color: primaryColor,
            width: 2,
            radius: const BorderRadius.all(Radius.circular(12)),
          ),
        ),
      ),
    );
  }

  // Estilo de cristal (Glassmorphism) reutilizable
  static BoxDecoration glassDecoration({
    double blur = 10,
    double opacity = 0.1,
    BorderRadius? borderRadius,
  }) {
    return BoxDecoration(
      color: Colors.white.withValues(alpha: opacity),
      borderRadius: borderRadius ?? BorderRadius.circular(16),
      border: Border.all(
        color: Colors.white.withValues(alpha: 0.2),
        width: 1.5,
      ),
    );
  }
}
