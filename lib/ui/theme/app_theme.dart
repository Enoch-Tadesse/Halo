import 'package:material_ui/material_ui.dart';

/// Minimal dark-mode design tokens and Material 3 theme for `ta_clock`.
class AppTheme {
  const AppTheme._();

  static const Color background = Color(0xFF0A0D12);
  static const Color surface = Color(0xFF121721);
  static const Color surfaceElevated = Color(0xFF19202D);
  static const Color border = Color(0xFF1F2735);
  static const Color borderSubtle = Color(0xFF161D29);

  static const Color accentTeal = Color(0xFF2DD4BF);
  static const Color accentCyan = Color(0xFF38BDF8);
  static const Color danger = Color(0xFFFB7185);
  static const Color warning = Color(0xFFFBBF24);

  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFF8B98AB);
  static const Color textMuted = Color(0xFF5A6577);

  static ThemeData dark() {
    const colorScheme = ColorScheme.dark(
      surface: surface,
      primary: accentTeal,
      secondary: accentCyan,
      error: danger,
      onSurface: textPrimary,
      onPrimary: background,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: background,
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: border, width: 1),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: surfaceElevated,
        contentTextStyle: const TextStyle(color: textPrimary, fontSize: 13.5),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: border),
        ),
      ),
      dividerTheme: const DividerThemeData(color: borderSubtle, thickness: 1),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: surfaceElevated,
        headerForegroundColor: textPrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: border),
        ),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: surface,
        dialBackgroundColor: surfaceElevated,
        hourMinuteColor: surfaceElevated,
        hourMinuteTextColor: textPrimary,
        dialHandColor: accentTeal,
        dialTextColor: textPrimary,
        entryModeIconColor: textSecondary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: border),
        ),
      ),
    );
  }
}
