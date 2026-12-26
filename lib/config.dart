import 'package:flutter/material.dart';

class AppConfig {
  /// ضع هنا Client ID الخاص بتطبيق GitHub OAuth (مع تفعيل Device Flow)
  /// اتركه فارغاً إذا كنت تريد استخدام الدخول عبر Personal Access Token فقط.
  static const String githubClientId = '';

  static const String appName = 'ZipSite';
}

class AppColors {
  static const Color bg = Color(0xFF0F172A);
  static const Color bgDeep = Color(0xFF090E1A);
  static const Color surface = Color(0xFF1E293B);
  static const Color border = Color(0xFF334155);
  static const Color primary = Color(0xFF3B82F6);
  static const Color accent = Color(0xFF22D3EE);
  static const Color success = Color(0xFF10B981);
  static const Color warning = Color(0xFFF59E0B);
  static const Color danger = Color(0xFFEF4444);
  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textMuted = Color(0xFF94A3B8);
}
