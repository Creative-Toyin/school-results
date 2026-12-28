import 'package:flutter/material.dart';

class SchoolColours {
  final Color primary;
  final Color secondary;
  final Color accent;

  const SchoolColours({
    required this.primary,
    required this.secondary,
    required this.accent,
    s,
  });
}

// "#0A5DB5" or "0A5DB5" becomes a Color. Anything else returns null.
Color? parseHex(String input) {
  final hex = input.trim().replaceAll('#', '');
  if (!RegExp(r'^[0-9A-Fa-f]{6}$').hasMatch(hex)) return null;
  return Color(int.parse('FF$hex', radix: 16));
}

// A Color becomes "#RRGGBB" for saving.
String toHex(Color color) {
  final rgb = color.toARGB32() & 0xFFFFFF;
  return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
}

// White text needs a contrast of at least 4.5 to be easy to read.
bool isReadable(Color background) {
  final contrast = 1.05 / (background.computeLuminance() + 0.05);
  return contrast >= 4.5;
}
