import 'package:material_ui/material_ui.dart';

class AppTheme {
  // Palette principale — or profond + nuit bleue + parchemin
  static const Color gold = Color(0xFFD4A84B);
  static const Color goldLight = Color(0xFFEDD276);
  static const Color goldDark = Color(0xFF9C7A2E);
  static const Color night = Color(0xFF0D1B2A);
  static const Color nightMid = Color(0xFF1A2E42);
  static const Color nightLight = Color(0xFF243D56);
  static const Color parchment = Color(0xFFFAF3E0);
  static const Color parchmentDark = Color(0xFFF0E5C5);
  static const Color textLight = Color(0xFFE8DCC8);
  static const Color textMuted = Color(0xFF8A9BAD);
  static const Color emerald = Color(0xFF2D7D6F);
  static const Color emeraldLight = Color(0xFF3A9E8E);

  static TextTheme get textTheme => TextTheme(
    displayLarge: TextStyle(
      fontFamily: 'CormorantGaramond',
      fontSize: 48,
      fontWeight: FontWeight.w700,
      color: gold,
    ),
    displayMedium: TextStyle(
      fontFamily: 'CormorantGaramond',
      fontSize: 36,
      fontWeight: FontWeight.w600,
      color: gold,
    ),
    headlineLarge: TextStyle(
      fontFamily: 'CormorantGaramond',
      fontSize: 28,
      fontWeight: FontWeight.w600,
      color: textLight,
    ),
    headlineMedium: TextStyle(
      fontFamily: 'CormorantGaramond',
      fontSize: 22,
      fontWeight: FontWeight.w600,
      color: textLight,
    ),
    titleLarge: TextStyle(
      fontFamily: 'Nunito',
      fontSize: 18,
      fontWeight: FontWeight.w700,
      color: textLight,
    ),
    titleMedium: TextStyle(
      fontFamily: 'Nunito',
      fontSize: 16,
      fontWeight: FontWeight.w600,
      color: textLight,
    ),
    bodyLarge: TextStyle(
      fontFamily: 'Nunito',
      fontSize: 16,
      fontWeight: FontWeight.w400,
      color: textLight,
    ),
    bodyMedium: TextStyle(
      fontFamily: 'Nunito',
      fontSize: 14,
      fontWeight: FontWeight.w400,
      color: textMuted,
    ),
    labelLarge: TextStyle(
      fontFamily: 'Nunito',
      fontSize: 14,
      fontWeight: FontWeight.w700,
      color: night,
    ),
  );

  static ThemeData get theme => ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: night,
    colorScheme: const ColorScheme.dark(
      primary: gold,
      secondary: emerald,
      surface: nightMid,
      onPrimary: night,
      onSecondary: Colors.white,
      onSurface: textLight,
    ),
    textTheme: textTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      titleTextStyle: TextStyle(
        fontFamily: 'CormorantGaramond',
        fontSize: 22,
        fontWeight: FontWeight.w600,
        color: gold,
      ),
      iconTheme: const IconThemeData(color: gold),
    ),
  );
}