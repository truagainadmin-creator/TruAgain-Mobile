import 'package:flutter/material.dart';

class AppColors {
  // Official TruAgain brand colors
  static const Color trustNavy = Color(0xFF09234B);
  static const Color confidenceBlue = Color(0xFF0754C7);
  static const Color achievementGold = Color(0xFFD9A21B);
  static const Color accentBlue = Color(0xFF397FF0);

  // Mapped semantic tokens
  static const Color primaryButtonColor = confidenceBlue;
  static const LinearGradient primaryButtonGradient = LinearGradient(
      colors: [trustNavy, confidenceBlue],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight);
  static const Color pieChartPink = Color(0xFFE4626F);
  static const Color pieChartBlue = confidenceBlue;
  static const Color pieChartOrange = achievementGold;
  static const Color pieChartGreen = Color(0xFF15B097);
  static const Color neutralText = Color(0xFF898384);
}
