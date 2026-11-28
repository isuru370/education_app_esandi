import 'package:flutter/material.dart';

class AppTextTheme{

  static TextTheme textTheme = const TextTheme(

    headlineLarge: TextStyle(
      fontSize:32,
      fontWeight:FontWeight.bold,
      fontFamily:'Oswald',
    ),

    headlineMedium: TextStyle(
      fontSize:26,
      fontWeight:FontWeight.bold,
      fontFamily:'Oswald',
    ),

    titleLarge: TextStyle(
      fontSize:20,
      fontWeight:FontWeight.w600,
    ),

    bodyLarge: TextStyle(
      fontSize:16,
    ),

    bodyMedium: TextStyle(
      fontSize:14,
    ),

  );

}