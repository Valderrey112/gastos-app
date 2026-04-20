import 'package:flutter/material.dart';

class AppTheme {
  // Paleta sobria, cálida, inspirada en tierra/oliva
  static const _verde = Color(0xFF7A8C62);      // acento principal
  static const _verdeOscuro = Color(0xFF5C6B48);
  static const _crema = Color(0xFFF5F1EA);      // fondo claro
  static const _cremaOscuro = Color(0xFFEDE6D6);
  static const _tinta = Color(0xFF2B2A26);      // texto
  static const _tintaSuave = Color(0xFF6B6A65);
  static const _alerta = Color(0xFFB4656F);
  static const _oscuro = Color(0xFF1C1B18);
  static const _oscuroSuave = Color(0xFF2A2926);

  static ThemeData light() {
    final base = ThemeData.light(useMaterial3: true);
    return base.copyWith(
      colorScheme: const ColorScheme.light(
        primary: _verde,
        onPrimary: Colors.white,
        secondary: _verdeOscuro,
        onSecondary: Colors.white,
        surface: _crema,
        onSurface: _tinta,
        error: _alerta,
        onError: Colors.white,
      ),
      scaffoldBackgroundColor: _crema,
      textTheme: _textTheme(base.textTheme, _tinta, _tintaSuave),
      appBarTheme: const AppBarTheme(
        backgroundColor: _crema,
        foregroundColor: _tinta,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: _tinta,
          fontSize: 22,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: EdgeInsets.zero,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: _verde,
        foregroundColor: Colors.white,
        elevation: 2,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: _cremaOscuro),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: _cremaOscuro),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _verde, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      dividerTheme: const DividerThemeData(color: _cremaOscuro, thickness: 1, space: 1),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: _verde.withValues(alpha: 0.15),
        labelTextStyle: WidgetStateProperty.all(
          const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
        ),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: _verde);
          }
          return const IconThemeData(color: _tintaSuave);
        }),
      ),
    );
  }

  static ThemeData dark() {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      colorScheme: const ColorScheme.dark(
        primary: _verde,
        onPrimary: Colors.white,
        secondary: _verdeOscuro,
        onSecondary: Colors.white,
        surface: _oscuro,
        onSurface: Color(0xFFE8E4DA),
        error: _alerta,
        onError: Colors.white,
      ),
      scaffoldBackgroundColor: _oscuro,
      textTheme: _textTheme(base.textTheme, const Color(0xFFE8E4DA), const Color(0xFF9A9690)),
      appBarTheme: const AppBarTheme(
        backgroundColor: _oscuro,
        foregroundColor: Color(0xFFE8E4DA),
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: Color(0xFFE8E4DA),
          fontSize: 22,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: _oscuroSuave,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: EdgeInsets.zero,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: _verde,
        foregroundColor: Colors.white,
        elevation: 2,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _oscuroSuave,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF3A3935)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF3A3935)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _verde, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      dividerTheme: const DividerThemeData(color: Color(0xFF2F2E2B), thickness: 1, space: 1),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: _oscuroSuave,
        indicatorColor: _verde.withValues(alpha: 0.25),
        labelTextStyle: WidgetStateProperty.all(
          const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
        ),
      ),
    );
  }

  static TextTheme _textTheme(TextTheme base, Color tinta, Color tintaSuave) {
    return base
        .copyWith(
          displayLarge: TextStyle(color: tinta, fontWeight: FontWeight.w700, letterSpacing: -1),
          headlineMedium: TextStyle(color: tinta, fontWeight: FontWeight.w600, letterSpacing: -0.5),
          titleLarge: TextStyle(color: tinta, fontWeight: FontWeight.w600),
          titleMedium: TextStyle(color: tinta, fontWeight: FontWeight.w500),
          bodyLarge: TextStyle(color: tinta),
          bodyMedium: TextStyle(color: tinta),
          bodySmall: TextStyle(color: tintaSuave),
          labelLarge: TextStyle(color: tinta, fontWeight: FontWeight.w500),
        )
        .apply(fontFamily: 'Roboto');
  }
}
