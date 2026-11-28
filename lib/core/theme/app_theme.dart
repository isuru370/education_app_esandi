import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/app_radius.dart';
import 'app_text_theme.dart';

class AppTheme {

  static ThemeData lightTheme = ThemeData(

    useMaterial3: true,

    fontFamily: "Poppins",

    brightness: Brightness.light,

    textTheme: AppTextTheme.textTheme,

    scaffoldBackgroundColor: AppColors.scaffold,

    colorScheme: ColorScheme.light(

      primary: AppColors.primary,

      secondary: AppColors.secondary,

      surface: Colors.white,

      error: AppColors.error,

    ),

    appBarTheme: const AppBarTheme(

      backgroundColor: Colors.white,

      elevation: 0,

      centerTitle: true,

      foregroundColor: AppColors.primary,

    ),

    elevatedButtonTheme: ElevatedButtonThemeData(

      style: ElevatedButton.styleFrom(

        backgroundColor: AppColors.primary,

        foregroundColor: Colors.white,

        minimumSize: const Size(double.infinity,55),

        shape: RoundedRectangleBorder(

          borderRadius:
          BorderRadius.circular(AppRadius.md),

        ),

      ),

    ),

    cardTheme: CardThemeData(

      color: Colors.white,

      elevation: 3,

      shape: RoundedRectangleBorder(

        borderRadius:
        BorderRadius.circular(AppRadius.lg),

      ),

    ),

    inputDecorationTheme: InputDecorationTheme(

      filled: true,

      fillColor: Colors.white,

      contentPadding: const EdgeInsets.symmetric(

        horizontal:16,

        vertical:14,

      ),

      enabledBorder: OutlineInputBorder(

        borderRadius:
        BorderRadius.circular(AppRadius.md),

        borderSide: const BorderSide(

          color: AppColors.border,

        ),

      ),

      focusedBorder: OutlineInputBorder(

        borderRadius:
        BorderRadius.circular(AppRadius.md),

        borderSide: const BorderSide(

          color: AppColors.secondary,

          width:2,

        ),

      ),

    ),

  );

}