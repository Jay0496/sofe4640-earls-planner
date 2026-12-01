import 'package:material_ui/material_ui.dart';

/// Editorial theme and color palette for the Earls order planner.
class EarlsTheme {
  EarlsTheme._();

  static const Color earlsGreen = Color(0xFF00543F);
  static const Color deepGreen = Color(0xFF003F32);
  static const Color inkBlack = Color(0xFF1F2B25);
  static const Color bodyGrey = Color(0xFF59645D);
  static const Color pureWhite = Color(0xFFFFFFFF);
  static const Color stoneSection = Color(0xFFF3F4EF);
  static const Color charcoalHeader = deepGreen;
  static const Color hairline = Color(0xFFDCE3DD);
  static const Color warmAccent = earlsGreen;

  static ThemeData buildThemeData() {
    final ColorScheme colorScheme = ColorScheme.fromSeed(
      seedColor: earlsGreen,
      brightness: Brightness.light,
      primary: earlsGreen,
      onPrimary: pureWhite,
      secondary: warmAccent,
      onSecondary: pureWhite,
      surface: pureWhite,
      onSurface: inkBlack,
    );

    const TextTheme editorialTextTheme = TextTheme(
      headlineMedium: TextStyle(
        fontFamily: 'Georgia',
        fontSize: 26,
        fontWeight: FontWeight.w500,
        height: 1.25,
        color: inkBlack,
      ),
      titleLarge: TextStyle(
        fontFamily: 'Georgia',
        fontSize: 22,
        fontWeight: FontWeight.w500,
        color: inkBlack,
      ),
      titleMedium: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.8,
        color: inkBlack,
      ),
      bodyMedium: TextStyle(fontSize: 14, height: 1.45, color: bodyGrey),
      labelLarge: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: inkBlack,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: stoneSection,
      textTheme: editorialTextTheme,
      appBarTheme: const AppBarTheme(
        backgroundColor: pureWhite,
        foregroundColor: inkBlack,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        shape: Border(bottom: BorderSide(color: hairline, width: 1)),
      ),
      cardTheme: CardThemeData(
        color: pureWhite,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: hairline, width: 1),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: earlsGreen,
          foregroundColor: pureWhite,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: pureWhite,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 15,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: hairline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: earlsGreen, width: 1.5),
        ),
      ),
    );
  }
}
