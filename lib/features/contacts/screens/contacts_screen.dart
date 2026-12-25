// SPDX-FileCopyrightText: © 2026 Alexandre Leclerc
//
// SPDX-License-Identifier: MPL-2.0

import 'dart:async';

import 'package:alphabet_list_view/alphabet_list_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/app_providers.dart';
import '../../../l10n/app_localizations.dart';
import '../../business_cards/models/business_card.dart';
import '../../business_cards/providers/business_cards_list_notifier.dart';
import '../../business_cards/providers/new_business_card_seed_provider.dart';
import '../../business_cards/screens/business_card_detail_screen.dart';
import '../../business_cards/screens/business_card_picker_for_copy_screen.dart';
import '../../business_cards/utils/business_card_duplicate.dart';
import '../../business_cards/utils/business_card_from_device_contact.dart';
import '../../business_cards/widgets/business_card_tile.dart';
import '../../business_cards/widgets/confirm_delete_business_card_dialog.dart';
import '../../qr_code/models/qr_appearance.dart';
import '../../settings/settings.dart';
import '../models/search_hit.dart';
import '../providers/contacts_list_notifier.dart';
import '../providers/contacts_permission_provider.dart';
import '../providers/filtered_business_cards_provider.dart';
import '../widgets/contact_list_tile.dart';
import 'contact_field_selection_screen.dart';
import 'contact_picker_for_new_card_screen.dart';

/// Main screen: search, business cards (★), device contacts (A–Z).
/// Tap opens field selection (placeholder for now).
class ContactsScreen extends ConsumerStatefulWidget {
  const ContactsScreen({super.key});

  @override
  ConsumerState<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends ConsumerState<ContactsScreen>
    with WidgetsBindingObserver {
  final _searchController = TextEditingController();
  final _searchFocusNode = FocusNode();
  Timer? _debounceTimer;

  void _onFocusChanged() => setState(() {});

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _searchController.addListener(_onSearchChanged);
    _searchFocusNode.addListener(_onFocusChanged);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(contactsPermissionProvider);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchController.removeListener(_onSearchChanged);
    _searchFocusNode.removeListener(_onFocusChanged);
    _searchController.dispose();
    _searchFocusNode.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  void _onSearchChanged() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      ref
          .read(contactsSearchQueryProvider.notifier)
          .setQuery(_searchController.text);
    });
  }

  void _onClearSearch() {
    _debounceTimer?.cancel();
    _searchController.clear();
    _searchFocusNode.unfocus();
    ref.read(contactsSearchQueryProvider.notifier).setQuery('');
  }

  Future<void> _openAppSettings() async {
    await FlutterContacts.permissions.openSettings();
  }

  void _onSettingsTap() {
    _searchFocusNode.unfocus();
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (context) => const SettingsScreen()),
    );
  }

  void _onContactTap(Contact contact) {
    _searchFocusNode.unfocus();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => ContactFieldSelectionScreen(contact: contact),
      ),
    );
  }

  void _onContactQuickShareTap(Contact contact) {
    _searchFocusNode.unfocus();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => ContactFieldSelectionScreen(
          contact: contact,
          startInQrView: true,
        ),
      ),
    );
  }

  void _showNewBusinessCardOptions() {
    _searchFocusNode.unfocus();
    final loc = AppLocalizations.of(context)!;
    final cards = ref.read(businessCardsListNotifierProvider).valueOrNull;
    final hasExistingCards = cards != null && cards.isNotEmpty;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final colorScheme = Theme.of(sheetContext).colorScheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: Text(
                    loc.addBusinessCardSheetTitle,
                    style: Theme.of(sheetContext).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                ListTile(
                  leading: _sheetIconBadge(
                    colorScheme.primaryContainer.withValues(alpha: 0.65),
                    colorScheme.primary,
                    Icons.note_add_outlined,
                  ),
                  title: Text(
                    loc.addBusinessCardStartBlank,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _openBlankNewCard();
                  },
                ),
                if (hasExistingCards)
                  ListTile(
                    leading: _sheetIconBadge(
                      colorScheme.primaryContainer.withValues(alpha: 0.65),
                      colorScheme.primary,
                      Icons.badge_outlined,
                    ),
                    title: Text(
                      loc.addBusinessCardFromExistingCard,
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      unawaited(_openBusinessCardPickerForCopy());
                    },
                  ),
                ListTile(
                  leading: _sheetIconBadge(
                    colorScheme.primaryContainer.withValues(alpha: 0.65),
                    colorScheme.primary,
                    Icons.contact_page_outlined,
                  ),
                  title: Text(
                    loc.addBusinessCardFromContact,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    unawaited(_onAddFromContactForNewCard());
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static Widget _sheetIconBadge(
    Color backgroundColor,
    Color iconColor,
    IconData icon,
  ) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, size: 20, color: iconColor),
    );
  }

  void _openBlankNewCard() {
    ref.read(newBusinessCardSeedProvider.notifier).state = null;
    _navigateToNewCardEditor();
  }

  void _navigateToNewCardEditor() {
    Navigator.of(context)
        .push<bool>(
          MaterialPageRoute<bool>(
            builder: (context) => const BusinessCardDetailScreen(cardId: null),
          ),
        )
        .then((result) {
          if (result != false) {
            ref.invalidate(businessCardsListNotifierProvider);
          }
        });
  }

  Future<void> _onAddFromContactForNewCard() async {
    final has = await ref.read(contactsPermissionProvider.future);
    if (!has) {
      if (!mounted) return;
      await _showImportNeedsPermissionDialog();
      return;
    }
    await _openContactPickerForNewCard();
  }

  Future<void> _showImportNeedsPermissionDialog() async {
    final loc = AppLocalizations.of(context)!;
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text(loc.importFromContactsNeedPermissionTitle),
          content: Text(loc.importFromContactsNeedPermissionBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(loc.cancel),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                unawaited(_openAppSettings());
              },
              child: Text(loc.openSettings),
            ),
            FilledButton(
              onPressed: () async {
                ref.invalidate(contactsPermissionProvider);
                final ok = await ref.read(contactsPermissionProvider.future);
                if (!ctx.mounted) {
                  return;
                }
                Navigator.of(ctx).pop();
                if (ok && mounted) {
                  await _openContactPickerForNewCard();
                }
              },
              child: Text(loc.importFromContactsTryAgain),
            ),
          ],
        );
      },
    );
  }

  Future<void> _openContactPickerForNewCard() async {
    final contact = await Navigator.of(context).push<Contact?>(
      MaterialPageRoute<Contact?>(
        builder: (context) => const ContactPickerForNewCardScreen(),
      ),
    );
    if (contact == null || !mounted) {
      return;
    }
    _setSeedAndOpenNewCardEditor(contact);
  }

  void _setSeedAndOpenNewCardEditor(Contact contact) {
    final settings = ref.read(settingsNotifierProvider).valueOrNull;
    final draft = newBusinessCardFromDeviceContact(
      source: contact,
      defaultQrAppearance:
          settings?.defaultQrAppearance ?? QrAppearance.defaultAppearance(),
      defaultBackgroundColor: settings?.defaultBackgroundColor,
      defaultTextColor: settings?.defaultTextColor,
    );
    ref.read(newBusinessCardSeedProvider.notifier).state = draft;
    _navigateToNewCardEditor();
  }

  void _setSeedFromBusinessCardCopy(BusinessCard source) {
    final loc = AppLocalizations.of(context)!;
    final draft = newBusinessCardAsCopyOf(
      source,
      cardNameCopySuffix: loc.businessCardNameCopySuffix,
    );
    ref.read(newBusinessCardSeedProvider.notifier).state = draft;
    _navigateToNewCardEditor();
  }

  Future<void> _openBusinessCardPickerForCopy() async {
    final card = await Navigator.of(context).push<BusinessCard?>(
      MaterialPageRoute<BusinessCard?>(
        builder: (context) => const BusinessCardPickerForCopyScreen(),
      ),
    );
    if (card == null || !mounted) {
      return;
    }
    _setSeedFromBusinessCardCopy(card);
  }

  void _onBusinessCardLongPress(BusinessCard card) {
    final loc = AppLocalizations.of(context)!;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final scheme = Theme.of(sheetContext).colorScheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: _sheetIconBadge(
                    scheme.primaryContainer.withValues(alpha: 0.65),
                    scheme.primary,
                    Icons.copy_outlined,
                  ),
                  title: Text(
                    loc.copyBusinessCardFromThisAction,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _setSeedFromBusinessCardCopy(card);
                  },
                ),
                ListTile(
                  leading: _sheetIconBadge(
                    scheme.errorContainer.withValues(alpha: 0.7),
                    scheme.error,
                    Icons.delete_outline,
                  ),
                  title: Text(
                    loc.deleteCard,
                    style: TextStyle(
                      color: scheme.error,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    unawaited(_confirmAndDeleteBusinessCardFromList(card));
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _confirmAndDeleteBusinessCardFromList(BusinessCard card) async {
    final loc = AppLocalizations.of(context)!;
    final name = card.displayFullName.isNotEmpty
        ? card.displayFullName
        : card.cardName;
    final confirmed = await showConfirmDeleteBusinessCardDialog(
      context,
      loc,
      name,
    );
    if (!mounted || confirmed != true) {
      return;
    }
    await ref.read(businessCardRepositoryProvider).delete(card.id);
    ref.invalidate(businessCardsListNotifierProvider);
  }

  void _onContactLongPress(Contact contact) {
    final loc = AppLocalizations.of(context)!;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final scheme = Theme.of(sheetContext).colorScheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              leading: _sheetIconBadge(
                scheme.primaryContainer.withValues(alpha: 0.65),
                scheme.primary,
                Icons.badge_outlined,
              ),
              title: Text(
                loc.createCardFromContactAction,
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _setSeedAndOpenNewCardEditor(contact);
              },
            ),
          ),
        );
      },
    );
  }

  void _onBusinessCardTap(String cardId) {
    _searchFocusNode.unfocus();
    Navigator.of(context)
        .push<bool>(
          MaterialPageRoute<bool>(
            builder: (context) => BusinessCardDetailScreen(cardId: cardId),
          ),
        )
        .then((result) {
          if (result != false) {
            ref.invalidate(businessCardsListNotifierProvider);
          }
        });
  }

  Future<void> _onRefresh() async {
    ref.invalidate(rawContactsProvider);
    await ref.read(rawContactsProvider.future);
  }

  Widget _buildEmptyState(
    BuildContext context,
    bool permissionDenied,
    bool noSearch, [
    String? cardsLoadError,
  ]) {
    final loc = AppLocalizations.of(context)!;
    if (!noSearch) {
      return Center(
        child: Text(
          loc.noMatchingContacts,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
      );
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              permissionDenied ? Icons.contacts_outlined : Icons.badge_outlined,
              size: 64,
              color: Theme.of(context).colorScheme.outline,
            ),
            const SizedBox(height: 16),
            Text(
              cardsLoadError != null
                  ? loc.couldNotLoadBusinessCards(cardsLoadError)
                  : permissionDenied
                  ? loc.contactPermissionRequired
                  : loc.noCardsYet,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            if (permissionDenied) ...[
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _openAppSettings,
                icon: const Icon(Icons.settings),
                label: Text(loc.openSettings),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAddCardPlaceholder(BuildContext context, [String? loadError]) {
    final loc = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final isError = loadError != null;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Material(
        color: colorScheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.45),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: isError ? null : _showNewBusinessCardOptions,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: isError
                        ? colorScheme.errorContainer.withValues(alpha: 0.7)
                        : colorScheme.primaryContainer.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    isError ? Icons.error_outline : Icons.badge_outlined,
                    size: 28,
                    color: isError ? colorScheme.error : colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  loadError ?? loc.noCardsYet,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                if (!isError) ...[
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _showNewBusinessCardOptions,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: Text(loc.addBusinessCard),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  static AlphabetListViewOptions _alphabetListOptions(BuildContext context) =>
      AlphabetListViewOptions(
        listOptions: ListOptions(
          physics: const AlwaysScrollableScrollPhysics(),
          listHeaderBuilder: (ctx, symbol) {
            final colorScheme = Theme.of(ctx).colorScheme;
            return Container(
              height: 36,
              color: colorScheme.surface,
              padding: const EdgeInsets.fromLTRB(20, 8, 16, 4),
              alignment: Alignment.centerLeft,
              child: symbol == '★'
                  ? Semantics(
                      label: '★',
                      child: Icon(
                        Icons.star_rounded,
                        size: 17,
                        color: colorScheme.primary,
                      ),
                    )
                  : Text(
                      symbol,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        letterSpacing: 0.4,
                        color: colorScheme.primary,
                      ),
                    ),
            );
          },
        ),
        scrollbarOptions: ScrollbarOptions(
          width: 26,
          padding: const EdgeInsets.symmetric(vertical: 4),
          symbols: const [
            '★',
            'A',
            'B',
            'C',
            'D',
            'E',
            'F',
            'G',
            'H',
            'I',
            'J',
            'K',
            'L',
            'M',
            'N',
            'O',
            'P',
            'Q',
            'R',
            'S',
            'T',
            'U',
            'V',
            'W',
            'X',
            'Y',
            'Z',
            '#',
          ],
          symbolBuilder: (ctx, symbol, state) {
            final colorScheme = Theme.of(ctx).colorScheme;
            final isActive = state == AlphabetScrollbarItemState.active;
            final isDeactivated =
                state == AlphabetScrollbarItemState.deactivated;
            final color = isActive
                ? colorScheme.onPrimary
                : isDeactivated
                ? colorScheme.outlineVariant.withValues(alpha: 0.6)
                : colorScheme.onSurfaceVariant;
            return Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                width: 20,
                height: 20,
                alignment: Alignment.center,
                decoration: isActive
                    ? BoxDecoration(
                        color: colorScheme.primary,
                        shape: BoxShape.circle,
                      )
                    : null,
                child: Text(
                  symbol,
                  style: TextStyle(
                    fontSize: symbol == '★' ? 11 : 10.5,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
                    color: color,
                    height: 1,
                  ),
                ),
              ),
            );
          },
        ),
        overlayOptions: OverlayOptions(
          showOverlay: true,
          alignment: Alignment.center,
          overlayBuilder: (ctx, symbol) {
            final colorScheme = Theme.of(ctx).colorScheme;
            return Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colorScheme.primary,
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: colorScheme.primary.withValues(alpha: 0.3),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: symbol == '★'
                  ? Icon(
                      Icons.star_rounded,
                      size: 28,
                      color: colorScheme.onPrimary,
                    )
                  : Text(
                      symbol,
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onPrimary,
                      ),
                    ),
            );
          },
        ),
      );

  Widget _buildContactGroup(
    BuildContext context,
    List<Contact> contacts,
    Map<String, SearchHit?> searchHits,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
      child: Material(
        color: colorScheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.4),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (int i = 0; i < contacts.length; i++) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  thickness: 1,
                  indent: 68,
                  endIndent: 16,
                  color: colorScheme.outlineVariant.withValues(alpha: 0.35),
                ),
              ContactListTile(
                contact: contacts[i],
                onTap: () => _onContactTap(contacts[i]),
                onLongPress: () => _onContactLongPress(contacts[i]),
                onQuickShareTap: () => _onContactQuickShareTap(contacts[i]),
                searchHit: contacts[i].id != null
                    ? searchHits[contacts[i].id]
                    : null,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    AppLocalizations loc,
    AsyncValue<ContactsListState> contactsValue,
    AsyncValue<List<(BusinessCard, SearchHit?)>> cardsValue,
  ) {
    final searchQuery = ref.watch(contactsSearchQueryProvider).trim();
    final businessCardsWithHits = cardsValue.valueOrNull ?? [];
    final businessCards = businessCardsWithHits.map((e) => e.$1).toList();
    final cardsLoadError = cardsValue.hasError ? cardsValue.error : null;

    // Contacts error: show full-screen error (preserve existing behavior)
    if (contactsValue.hasError) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              size: 48,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: 16),
            Text(
              loc.errorGeneric(contactsValue.error.toString()),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    // Build cards group (independent of contacts loading state)
    final showCardsPlaceholder = businessCards.isEmpty && searchQuery.isEmpty;
    final businessCardsGroup = AlphabetListViewItemGroup(
      tag: '★',
      children: [
        if (showCardsPlaceholder)
          _buildAddCardPlaceholder(context, cardsLoadError?.toString())
        else if (businessCards.isNotEmpty) ...[
          ...businessCardsWithHits.map(
            (e) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: BusinessCardTile(
                card: e.$1,
                onTap: () => _onBusinessCardTap(e.$1.id),
                searchHit: e.$2,
                onLongPress: () => _onBusinessCardLongPress(e.$1),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
            child: FilledButton.tonalIcon(
              onPressed: _showNewBusinessCardOptions,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(loc.addBusinessCard),
              style: FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, 44),
              ),
            ),
          ),
        ],
      ],
    );

    // Build contacts groups (empty when loading, data when ready)
    final contactsState = contactsValue.valueOrNull;
    final contactGroups = contactsState != null
        ? contactsState.sections.entries
              .map(
                (e) => AlphabetListViewItemGroup(
                  tag: e.key,
                  children: [
                    _buildContactGroup(
                      context,
                      e.value,
                      contactsState.searchHits,
                    ),
                  ],
                ),
              )
              .toList()
        : <AlphabetListViewItemGroup>[];

    final allGroups = [businessCardsGroup, ...contactGroups];

    // Empty state: both empty and cards error
    if (contactGroups.isEmpty &&
        businessCards.isEmpty &&
        cardsLoadError != null) {
      return _buildEmptyState(
        context,
        contactsState?.permissionDenied ?? false,
        _searchController.text.trim().isEmpty,
        cardsLoadError.toString(),
      );
    }

    return Column(
      children: [
        Expanded(
          child: AlphabetListView(
            items: allGroups,
            options: _alphabetListOptions(context),
          ),
        ),
        if (contactsState?.permissionDenied ?? false)
          _buildPermissionBanner(context),
        if (contactsValue.isLoading) const LinearProgressIndicator(),
      ],
    );
  }

  Widget _buildPermissionBanner(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(
                Icons.contacts_outlined,
                color: Theme.of(context).colorScheme.outline,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  loc.contactPermissionRequired,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              TextButton(
                onPressed: _openAppSettings,
                child: Text(loc.settings),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final asyncState = ref.watch(contactsListStateProvider);
    final asyncBusinessCards = ref.watch(filteredBusinessCardsProvider);

    return PopScope(
      canPop: !_searchFocusNode.hasFocus,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _searchFocusNode.hasFocus) {
          _onClearSearch();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(loc.appTitle),
          actions: [
            IconButton(
              icon: const Icon(Icons.add_rounded),
              onPressed: _showNewBusinessCardOptions,
              tooltip: loc.newBusinessCardTooltip,
            ),
            IconButton(
              icon: const Icon(Icons.settings_outlined),
              onPressed: _onSettingsTap,
              tooltip: loc.settings,
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(56),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
              child: ListenableBuilder(
                listenable: _searchController,
                builder: (context, _) {
                  return SearchBar(
                    controller: _searchController,
                    focusNode: _searchFocusNode,
                    hintText: loc.searchHint,
                    leading: const Icon(Icons.search_rounded),
                    trailing: _searchController.text.isEmpty
                        ? null
                        : [
                            IconButton(
                              onPressed: _onClearSearch,
                              icon: const Icon(Icons.close_rounded),
                              tooltip: loc.clearSearchTooltip,
                            ),
                          ],
                  );
                },
              ),
            ),
          ),
        ),
        body: SafeArea(
          top: false,
          child: RefreshIndicator.adaptive(
            onRefresh: _onRefresh,
            child: _buildBody(context, loc, asyncState, asyncBusinessCards),
          ),
        ),
      ),
    );
  }
}
