import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AppColors {
  static const night = Color(0xFF0B1024);
  static const surface = Color(0xFF1A2140);
  static const violet = Color(0xFF7C6CFF);
  static const teal = Color(0xFF3ED9C4);
  static const coral = Color(0xFFFF6B7A);
  static const gold = Color(0xFFFFC857);
  static const sky = Color(0xFF4DB5FF);
  static const muted = Color(0xFFB4BCDC);
}

/// The two typefaces of the app: a rounded display face and a readable body.
/// Both are bundled, see `assets/fonts`; nothing is downloaded.
class AppText {
  static const displayFont = 'Fredoka';
  static const bodyFont = 'Poppins';

  static TextStyle display(double size,
          {Color color = Colors.white, FontWeight weight = FontWeight.w600}) =>
      TextStyle(
          fontFamily: displayFont,
          fontSize: size,
          color: color,
          fontWeight: weight,
          height: 1.15);

  static TextStyle body(double size,
          {Color color = Colors.white, FontWeight weight = FontWeight.w500}) =>
      TextStyle(
          fontFamily: bodyFont,
          fontSize: size,
          color: color,
          fontWeight: weight,
          height: 1.35);
}

/// Adds the licences of the bundled fonts to the app's licence list.
void registerFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    for (final font in [AppText.displayFont, AppText.bodyFont]) {
      yield LicenseEntryWithLineBreaks(
          [font], await rootBundle.loadString('assets/fonts/OFL-$font.txt'));
    }
  });
}

ThemeData buildAppTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    fontFamily: AppText.bodyFont,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.violet,
      brightness: Brightness.dark,
    ),
    scaffoldBackgroundColor: AppColors.night,
  );
  return base.copyWith(
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.surface,
      contentTextStyle: TextStyle(color: Colors.white),
    ),
  );
}
