import 'package:flutter/material.dart';

class Brand {
  static const navy = Color(0xFF0B2A4F);
  static const blue = Color(0xFF0A5DB5);
  static const green = Color(0xFF15963A);
  static const lime = Color(0xFF4EAE2A);
  static const wash = Color(0xFFF4F7FB);
  static const line = Color(0xFFE2E8F0);
  static const softBlue = Color(0xFFE8F0FA);
  static const softGreen = Color(0xFFE7F5EC);
  static const muted = Color(0xFF5E6B7A);
}

class AppTheme {
  static const String fontFamily = 'PlusJakartaSans';

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: Brand.navy,
      primary: Brand.navy,
      secondary: Brand.green,
      tertiary: Brand.lime,
      surface: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: Brand.wash,
      appBarTheme: const AppBarTheme(
        backgroundColor: Brand.wash,
        foregroundColor: Brand.navy,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: Brand.navy,
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Brand.line),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: Brand.navy,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(56),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: Brand.green,
          minimumSize: const Size.fromHeight(56),
          shape: const StadiumBorder(),
          side: const BorderSide(color: Brand.green, width: 1.5),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: const BorderSide(color: Brand.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: const BorderSide(color: Brand.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: const BorderSide(color: Brand.blue, width: 2),
        ),
      ),
    );
  }
}

class CsLogo extends StatelessWidget {
  const CsLogo({super.key, this.height = 64});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/cornerstreams_logo.png',
      height: height,
      fit: BoxFit.contain,
    );
  }
}
