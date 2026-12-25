// SPDX-FileCopyrightText: © 2026 Alexandre Leclerc
//
// SPDX-License-Identifier: MPL-2.0

import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

/// Reusable contact avatar showing photo thumbnail or deterministic monogram initials.
class ContactAvatar extends StatelessWidget {
  const ContactAvatar({
    super.key,
    required this.displayName,
    this.thumbnail,
    this.radius = 20,
    this.borderRadius,
  });

  final String displayName;
  final Uint8List? thumbnail;
  final double radius;
  final double? borderRadius;

  static const _lightPalettes = <(Color bg, Color fg)>[
    (Color(0xFFDBEAFE), Color(0xFF1D4ED8)), // blue
    (Color(0xFFCCFBF1), Color(0xFF0F766E)), // teal
    (Color(0xFFD1FAE5), Color(0xFF047857)), // emerald
    (Color(0xFFFEF3C7), Color(0xFFB45309)), // amber
    (Color(0xFFFFEDD5), Color(0xFFC2410C)), // coral/orange
    (Color(0xFFFFE4E6), Color(0xFFBE123C)), // rose
    (Color(0xFFE0E7FF), Color(0xFF4338CA)), // indigo
    (Color(0xFFF3E8FF), Color(0xFF7E22CE)), // violet
  ];

  static const _darkPalettes = <(Color bg, Color fg)>[
    (Color(0xFF1E3A5F), Color(0xFF93C5FD)), // blue
    (Color(0xFF134E4A), Color(0xFF5EEAD4)), // teal
    (Color(0xFF064E3B), Color(0xFF6EE7B7)), // emerald
    (Color(0xFF5C3A0E), Color(0xFFFCD34D)), // amber
    (Color(0xFF5A2A14), Color(0xFFFDBA74)), // coral/orange
    (Color(0xFF5F1B33), Color(0xFFFDA4AF)), // rose
    (Color(0xFF2E2A6B), Color(0xFFA5B4FC)), // indigo
    (Color(0xFF452163), Color(0xFFD8B4FE)), // violet
  ];

  static final _alphanumeric = RegExp(r'[\p{L}\p{N}]', unicode: true);

  static String _extractInitials(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '';

    final words = trimmed
        .split(RegExp(r'\s+'))
        .where((w) => w.characters.any((g) => _alphanumeric.hasMatch(g)))
        .toList();

    if (words.isEmpty) return '';

    if (words.length >= 2) {
      final first = words.first.characters.firstWhere(
        (g) => _alphanumeric.hasMatch(g),
        orElse: () => '',
      );
      final last = words.last.characters.firstWhere(
        (g) => _alphanumeric.hasMatch(g),
        orElse: () => '',
      );
      return '$first$last'.toUpperCase();
    }

    final chars = words.first.characters
        .where((g) => _alphanumeric.hasMatch(g))
        .take(2)
        .join();
    return chars.toUpperCase();
  }

  static (Color bg, Color fg) _paletteFor(String name, Brightness brightness) {
    final normalized = name.trim().toLowerCase();
    var hash = 0;
    for (final codeUnit in normalized.codeUnits) {
      hash = (hash * 31 + codeUnit) & 0x7FFFFFFF;
    }
    final palettes = brightness == Brightness.dark
        ? _darkPalettes
        : _lightPalettes;
    return palettes[hash % palettes.length];
  }

  @override
  Widget build(BuildContext context) {
    final size = radius * 2;
    final hasPhoto = thumbnail != null && thumbnail!.isNotEmpty;

    if (hasPhoto) {
      if (borderRadius != null) {
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(borderRadius!),
          ),
          clipBehavior: Clip.antiAlias,
          child: Image.memory(thumbnail!, fit: BoxFit.cover),
        );
      }
      return CircleAvatar(
        radius: radius,
        backgroundImage: MemoryImage(thumbnail!),
      );
    }

    final brightness = Theme.of(context).brightness;
    final (bg, fg) = _paletteFor(displayName, brightness);
    final initials = _extractInitials(displayName);
    final fontSize = (radius * 0.78).clamp(11.0, 24.0);

    final content = initials.isNotEmpty
        ? Text(
            initials,
            style: TextStyle(
              color: fg,
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
              height: 1,
            ),
          )
        : Icon(Icons.person_rounded, color: fg, size: radius * 1.1);

    if (borderRadius != null) {
      return Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(borderRadius!),
        ),
        child: content,
      );
    }

    return CircleAvatar(radius: radius, backgroundColor: bg, child: content);
  }
}
