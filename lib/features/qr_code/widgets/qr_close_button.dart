// SPDX-FileCopyrightText: © 2026 Alexandre Leclerc
//
// SPDX-License-Identifier: MPL-2.0

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../l10n/app_localizations.dart';

/// Computes a contrasting status bar icon style for a full-screen QR background.
SystemUiOverlayStyle qrSystemUiOverlayStyleFor(Color backgroundColor) {
  final isDark =
      ThemeData.estimateBrightnessForColor(backgroundColor) == Brightness.dark;
  return isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark;
}

/// Reusable frosted close button for QR full-screen views.
/// Positioned top-left; use inside a [Stack].
class QrCloseButton extends StatelessWidget {
  const QrCloseButton({
    super.key,
    required this.backgroundColor,
    required this.iconColor,
    required this.onTap,
  });

  final Color backgroundColor;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    return Positioned(
      top: MediaQuery.of(context).padding.top + 8,
      left: 12,
      child: _QrOverlayIconButton(
        icon: Icons.close_rounded,
        iconColor: iconColor,
        tooltip: loc.close,
        onTap: onTap,
      ),
    );
  }
}

/// Reusable frosted overflow/actions button for QR full-screen views.
/// Positioned top-right; use inside a [Stack].
class QrMoreButton extends StatelessWidget {
  const QrMoreButton({
    super.key,
    required this.backgroundColor,
    required this.iconColor,
    required this.onTap,
  });

  final Color backgroundColor;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    return Positioned(
      top: MediaQuery.of(context).padding.top + 8,
      right: 12,
      child: _QrOverlayIconButton(
        icon: Icons.more_horiz_rounded,
        iconColor: iconColor,
        tooltip: loc.details,
        onTap: onTap,
      ),
    );
  }
}

class _QrOverlayIconButton extends StatelessWidget {
  const _QrOverlayIconButton({
    required this.icon,
    required this.iconColor,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: SizedBox(
        width: 48,
        height: 48,
        child: Center(
          child: Material(
            color: iconColor.withValues(alpha: 0.10),
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              customBorder: const CircleBorder(),
              child: SizedBox(
                width: 42,
                height: 42,
                child: Icon(icon, color: iconColor, size: 22),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
