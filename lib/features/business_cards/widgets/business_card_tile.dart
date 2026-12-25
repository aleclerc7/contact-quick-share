// SPDX-FileCopyrightText: © 2026 Alexandre Leclerc
//
// SPDX-License-Identifier: MPL-2.0

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/highlighted_text.dart';
import '../../contacts/models/search_hit.dart';
import '../../settings/providers/settings_notifier.dart';
import '../../settings/services/default_appearance_resolver.dart';
import '../models/business_card.dart';

/// Wallet-style tile that looks like a business card.
/// Shows card color, optional logo, card name, name, org, title, phone, email.
/// When [searchHit] is set: if hit in card/display name, highlight there; else show subtitle.
/// When [selected] is true, shows a checkmark indicator (e.g. for pickers).
class BusinessCardTile extends ConsumerWidget {
  const BusinessCardTile({
    super.key,
    required this.card,
    required this.onTap,
    this.searchHit,
    this.selected = false,
    this.onLongPress,
  });

  final BusinessCard card;
  final VoidCallback onTap;
  final SearchHit? searchHit;
  final bool selected;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsNotifierProvider).valueOrNull;
    final resolver = DefaultAppearanceResolver(
      settings: settings,
      colorScheme: Theme.of(context).colorScheme,
    );
    final bgColor = resolver.resolveBackgroundColor(card.backgroundColor);
    final textColor = resolver.resolveTextColor(card.textColor);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(18);

    final isHitInCardName =
        searchHit != null && searchHit!.displayText == card.cardName;
    final isHitInDisplayName =
        searchHit != null && searchHit!.displayText == card.displayFullName;
    final showSubtitle =
        searchHit != null && !isHitInCardName && !isHitInDisplayName;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: bgColor.withValues(alpha: isDark ? 0.28 : 0.14),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: bgColor,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: selected
              ? BorderSide(color: textColor.withValues(alpha: 0.75), width: 2)
              : BorderSide(color: textColor.withValues(alpha: 0.14), width: 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                textColor.withValues(alpha: 0.06),
                Colors.transparent,
              ],
            ),
          ),
          child: InkWell(
            onTap: () {
              HapticFeedback.lightImpact();
              onTap();
            },
            onLongPress: onLongPress == null
                ? null
                : () {
                    HapticFeedback.mediumImpact();
                    onLongPress!();
                  },
            borderRadius: radius,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
              child: Row(
                children: [
                  _buildAvatar(textColor),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (card.cardName.isNotEmpty)
                          isHitInCardName
                              ? HighlightedText(
                                  text: card.cardName,
                                  matchStart: searchHit!.matchStart,
                                  matchEnd: searchHit!.matchEnd,
                                  baseStyle: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 16,
                                    letterSpacing: -0.2,
                                    color: textColor,
                                  ),
                                  highlightColor: bgColor,
                                  highlightBackgroundColor: textColor,
                                )
                              : Text(
                                  card.cardName,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 16,
                                    letterSpacing: -0.2,
                                    color: textColor,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                        if (card.displayFullName.isNotEmpty) ...[
                          if (card.cardName.isNotEmpty)
                            const SizedBox(height: 3),
                          isHitInDisplayName
                              ? HighlightedText(
                                  text: card.displayFullName,
                                  matchStart: searchHit!.matchStart,
                                  matchEnd: searchHit!.matchEnd,
                                  baseStyle: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: textColor.withValues(alpha: 0.94),
                                  ),
                                  highlightColor: bgColor,
                                  highlightBackgroundColor: textColor,
                                )
                              : Text(
                                  card.displayFullName,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: textColor.withValues(alpha: 0.94),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                        ],
                        if (card.displayOrg.isNotEmpty ||
                            card.displayTitle.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            [
                              if (card.displayOrg.isNotEmpty) card.displayOrg,
                              if (card.displayTitle.isNotEmpty)
                                card.displayTitle,
                            ].join(' • '),
                            style: TextStyle(
                              fontSize: 12.5,
                              color: textColor.withValues(alpha: 0.78),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                        if (card.primaryPhone.isNotEmpty ||
                            card.primaryEmail.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            card.primaryPhone.isNotEmpty
                                ? card.primaryPhone
                                : card.primaryEmail,
                            style: TextStyle(
                              fontSize: 12,
                              color: textColor.withValues(alpha: 0.72),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                        if (showSubtitle) ...[
                          const SizedBox(height: 2),
                          HighlightedText(
                            text: searchHit!.displayText,
                            matchStart: searchHit!.matchStart,
                            matchEnd: searchHit!.matchEnd,
                            baseStyle: TextStyle(
                              fontSize: 12,
                              color: textColor.withValues(alpha: 0.75),
                            ),
                            highlightColor: bgColor,
                            highlightBackgroundColor: textColor,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  if (selected)
                    Icon(
                      Icons.check_circle_rounded,
                      color: textColor.withValues(alpha: 0.92),
                      size: 24,
                    )
                  else
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: textColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        Icons.qr_code_2_rounded,
                        size: 19,
                        color: textColor.withValues(alpha: 0.88),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAvatar(Color textColor) {
    final hasPhoto = card.cardPhoto != null && card.cardPhoto!.isNotEmpty;
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: textColor.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: textColor.withValues(alpha: 0.18),
          width: 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: hasPhoto
          ? Image.memory(card.cardPhoto!, fit: BoxFit.cover)
          : Icon(
              Icons.badge_outlined,
              size: 26,
              color: textColor.withValues(alpha: 0.82),
            ),
    );
  }
}
