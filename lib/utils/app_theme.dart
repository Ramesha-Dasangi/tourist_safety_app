// lib/utils/app_theme.dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  // Primary palette
  static const primary = Color(0xFF1A56DB);
  static const primaryDark = Color(0xFF1340A6);
  static const accent = Color(0xFF00C9A7);
  static const danger = Color(0xFFE53935);
  static const warning = Color(0xFFFB8C00);
  static const success = Color(0xFF43A047);

  // Tourist brand
  static const touristPrimary = Color(0xFF00897B);
  static const touristSurface = Color(0xFFE0F2F1);

  // Guide brand
  static const guidePrimary = Color(0xFF1565C0);
  static const guideSurface = Color(0xFFE3F2FD);

  // Neutral
  static const surface = Color(0xFFF8F9FA);
  static const cardBg = Colors.white;
  static const textPrimary = Color(0xFF1A1A2E);
  static const textSecondary = Color(0xFF6B7280);
  static const border = Color(0xFFE5E7EB);
}

class AppTheme {
  static ThemeData get light => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: Brightness.light,
        ),
        textTheme: GoogleFonts.nunitoTextTheme(),
        scaffoldBackgroundColor: AppColors.surface,
        cardTheme: const CardThemeData(
          elevation: 0,
          color: AppColors.cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(16)),
            side: BorderSide(color: AppColors.border, width: 1),
          ),
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 1,
          titleTextStyle: GoogleFonts.nunito(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
          iconTheme: const IconThemeData(color: AppColors.textPrimary),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            textStyle: GoogleFonts.nunito(
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
}

class AppConstants {
  // Firebase paths
  static const String groupsPath = 'groups';
  static const String locationsPath = 'locations';
  static const String alertsPath = 'alerts';
  static const String chatPath = 'chat';
  static const String membersPath = 'members';

  // Separation threshold in meters
  static const double separationThreshold = 100.0;

  // Location update interval (seconds)
  static const int locationUpdateInterval = 5;

  // Map defaults
  static const double defaultZoom = 15.0;
  static const double groupZoom = 14.0;
}
