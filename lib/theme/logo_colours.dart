import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'school_colours.dart';

const _brand = SchoolColours(
  primary: Color(0xFF0A5DB5),
  secondary: Color(0xFF15963A),
  accent: Color(0xFF4EAE2A),
);

// Looks at the logo and suggests three colours, most common first.
Future<SchoolColours> suggestFromLogo(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes, targetWidth: 80);
  final frame = await codec.getNextFrame();
  final data = await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba);
  if (data == null) return _brand;

  final pixels = data.buffer.asUint8List();
  final counts = <int, int>{};
  for (var i = 0; i + 3 < pixels.length; i += 4) {
    if (pixels[i + 3] < 128) continue; // see-through, skip
    final r = pixels[i], g = pixels[i + 1], b = pixels[i + 2];
    final hi = [r, g, b].reduce((x, y) => x > y ? x : y);
    final lo = [r, g, b].reduce((x, y) => x < y ? x : y);
    if (hi - lo < 40) continue; // white, black and grey, skip
    final key = ((r ~/ 32) << 16) | ((g ~/ 32) << 8) | (b ~/ 32);
    counts[key] = (counts[key] ?? 0) + 1;
  }

  final ranked = counts.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  final picks = <List<int>>[];
  for (final entry in ranked) {
    final rgb = [
      (entry.key >> 16) * 32 + 16,
      ((entry.key >> 8) & 0xFF) * 32 + 16,
      (entry.key & 0xFF) * 32 + 16,
    ];
    if (picks.any((p) => _distanceSquared(p, rgb) < 6400)) {
      continue; // too similar
    }
    picks.add(rgb);
    if (picks.length == 3) break;
  }

  Color toColour(List<int> rgb) => Color.fromARGB(255, rgb[0], rgb[1], rgb[2]);

  return SchoolColours(
    primary: makeReadable(
      picks.isNotEmpty ? toColour(picks[0]) : _brand.primary,
    ),
    secondary: makeReadable(
      picks.length > 1 ? toColour(picks[1]) : _brand.secondary,
    ),
    accent: picks.length > 2 ? toColour(picks[2]) : _brand.accent,
  );
}

// Darkens a colour until white text can be read on it.
Color makeReadable(Color colour) {
  var result = colour;
  for (var i = 0; i < 20 && !isReadable(result); i++) {
    result = Color.lerp(result, Colors.black, 0.1)!;
  }
  return result;
}

int _distanceSquared(List<int> a, List<int> b) {
  var sum = 0;
  for (var i = 0; i < 3; i++) {
    final d = a[i] - b[i];
    sum += d * d;
  }
  return sum;
}
