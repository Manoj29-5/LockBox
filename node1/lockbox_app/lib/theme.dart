import 'package:flutter/material.dart';

class AppColors {
  static const primary    = Color(0xFF1976D2); // deep blue
  static const secondary  = Color(0xFF0D47A1); // darker blue
  static const accent     = Color(0xFF00ACC1); // cyan accent
  static const background = Color(0xFF060D18); // near-black with blue tint
  static const darkBg     = Color(0xFF0A1628); // slightly lifted
  static const surface    = Color(0xFF0D1B2E); // cards/containers
  static const surface2   = Color(0xFF112238); // elevated surface
  static const border     = Color(0xFF1E3A5F); // subtle blue border
  static const textPrimary   = Color(0xFFE3F2FD); // near white with blue tint
  static const textSecondary = Color(0xFF7EB3D8); // muted blue-grey
  static const success    = Color(0xFF00C853); // green for active
  static const warning    = Color(0xFFFFA726); // orange for PIN/warning
  static const error      = Color(0xFFEF5350);  // red
}

String sanitizeEmail(String email) {
  return email.replaceAll('.', ',').replaceAll('@', '_at_');
}