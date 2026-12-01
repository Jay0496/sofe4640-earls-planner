import 'package:material_ui/material_ui.dart';

/// Editorial theme and color palette for the Earls order planner.
class EarlsTheme {
  EarlsTheme._();

  static const Color inkBlack = Color(0xFF1A1A1A);
  static const Color bodyGrey = Color(0xFF4A4A48);
  static const Color pureWhite = Color(0xFFFFFFFF);
  static const Color stoneSection = Color(0xFFECEBE7);
  static const Color charcoalHeader = Color(0xFF232220);
  static const Color hairline = Color(0xFFDCDAD5);
  static const Color warmAccent = Color(0xFF2B2B29);

  static ThemeData buildThemeData() {
    final ColorScheme colorScheme = ColorScheme.fromSeed(
      seedColor: inkBlack,
      brightness: Brightness.light,
      primary: inkBlack,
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
      bodyMedium: TextStyle(
        fontSize: 14,
        height: 1.45,
        color: bodyGrey,
      ),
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
        shape: Border(
          bottom: BorderSide(color: hairline, width: 1),
        ),
      ),
      cardTheme: CardThemeData(
        color: pureWhite,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(2),
          side: const BorderSide(color: hairline, width: 1),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: inkBlack,
          foregroundColor: pureWhite,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: pureWhite,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(2),
          borderSide: const BorderSide(color: hairline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(2),
          borderSide: const BorderSide(color: hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(2),
          borderSide: const BorderSide(color: inkBlack, width: 1.2),
        ),
      ),
    );
  }
}