// SPDX-FileCopyrightText: © 2026 Alexandre Leclerc
//
// SPDX-License-Identifier: MPL-2.0

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_contacts/flutter_contacts.dart';

import '../../../core/widgets/contact_avatar.dart';
import '../../../core/widgets/highlighted_text.dart';
import '../../../l10n/app_localizations.dart';
import '../models/search_hit.dart';

/// Reusable list tile for a device contact.
/// Shows avatar (photo or deterministic monogram) and display name.
/// When [searchHit] is set: if hit is in name, highlight in title; else show subtitle.
class ContactListTile extends StatelessWidget {
  const ContactListTile({
    super.key,
    required this.contact,
    required this.onTap,
    this.searchHit,
    this.onLongPress,
    this.onQuickShareTap,
  });

  final Contact contact;
  final VoidCallback onTap;
  final SearchHit? searchHit;
  final VoidCallback? onLongPress;
  final VoidCallback? onQuickShareTap;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final highlightColor = colorScheme.primary;
    final highlightBg = colorScheme.primaryContainer.withValues(alpha: 0.7);
    final thumbnail = contact.photo?.thumbnail;
    final rawName = (contact.displayName ?? '').trim();
    final displayName = rawName.isNotEmpty ? rawName : loc.noName;

    final isHitInName = searchHit != null && searchHit!.displayText == rawName;

    final titleStyle = Theme.of(
      context,
    ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500);

    final Widget titleWidget = isHitInName
        ? HighlightedText(
            text: displayName,
            matchStart: searchHit!.matchStart,
            matchEnd: searchHit!.matchEnd,
            baseStyle: titleStyle,
            highlightColor: highlightColor,
            highlightBackgroundColor: highlightBg,
          )
        : Text(
            displayName,
            style: titleStyle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          );

    Widget? subtitleWidget;
    if (searchHit != null && !isHitInName) {
      subtitleWidget = HighlightedText(
        text: searchHit!.displayText,
        matchStart: searchHit!.matchStart,
        matchEnd: searchHit!.matchEnd,
        baseStyle: Theme.of(
          context,
        ).textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
        highlightColor: highlightColor,
        highlightBackgroundColor: highlightBg,
      );
    }

    return ListTile(
      contentPadding: EdgeInsets.fromLTRB(
        14,
        2,
        onQuickShareTap != null ? 10 : 14,
        2,
      ),
      leading: ContactAvatar(
        displayName: rawName,
        thumbnail: thumbnail,
        radius: 20,
      ),
      title: titleWidget,
      subtitle: subtitleWidget,
      trailing: onQuickShareTap == null
          ? null
          : IconButton(
              onPressed: () {
                HapticFeedback.lightImpact();
                onQuickShareTap!();
              },
              icon: const Icon(Icons.qr_code_2_rounded, size: 20),
              tooltip: loc.quickShare,
              color: colorScheme.primary,
              style: IconButton.styleFrom(
                backgroundColor: colorScheme.primaryContainer.withValues(
                  alpha: 0.5,
                ),
                minimumSize: const Size(38, 38),
                padding: EdgeInsets.zero,
              ),
            ),
      onTap: onTap,
      onLongPress: onLongPress,
    );
  }
}
