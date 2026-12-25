// SPDX-FileCopyrightText: © 2026 Alexandre Leclerc
//
// SPDX-License-Identifier: MPL-2.0

import 'package:material_ui/material_ui.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/contact_avatar.dart';
import '../../../l10n/app_localizations.dart';
import '../providers/contacts_list_notifier.dart';
import '../providers/device_contact_repository_provider.dart';
import '../providers/contacts_permission_provider.dart';

/// Full-screen list to pick a device [Contact] for a new business card.
/// Pops with the selected [Contact] or `null` if the user cancels.
class ContactPickerForNewCardScreen extends ConsumerStatefulWidget {
  const ContactPickerForNewCardScreen({super.key});

  @override
  ConsumerState<ContactPickerForNewCardScreen> createState() =>
      _ContactPickerForNewCardScreenState();
}

class _ContactPickerForNewCardScreenState
    extends ConsumerState<ContactPickerForNewCardScreen> {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openAppSettings() async {
    await FlutterContacts.permissions.openSettings();
  }

  Widget _buildSearchBar(AppLocalizations loc) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: SearchBar(
        controller: _searchController,
        hintText: loc.searchHint,
        leading: const Icon(Icons.search_rounded),
        trailing: _searchController.text.isEmpty
            ? null
            : [
                IconButton(
                  onPressed: _searchController.clear,
                  icon: const Icon(Icons.close_rounded),
                  tooltip: loc.clearSearchTooltip,
                ),
              ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final searchQuery = _searchController.text.trim();
    final permission = ref.watch(contactsPermissionProvider);
    final asyncContacts = ref.watch(rawContactsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(loc.contactPickerForNewCardTitle)),
      body: SafeArea(
        top: false,
        child: permission.when(
          data: (has) {
            if (!has) {
              return _PermissionNeededBody(
                loc: loc,
                onOpenSettings: _openAppSettings,
              );
            }
            return asyncContacts.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    loc.errorGeneric(e.toString()),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              data: (contacts) {
                final repo = ref.read(deviceContactRepositoryProvider);
                final filtered = repo.filterByQuery(
                  contacts,
                  searchQuery.isEmpty ? null : searchQuery,
                );
                return Column(
                  children: [
                    _buildSearchBar(loc),
                    Expanded(
                      child: filtered.isEmpty
                          ? Center(
                              child: Text(
                                searchQuery.isEmpty
                                    ? loc.noContactsOnDevice
                                    : loc.noMatchingContacts,
                                style: Theme.of(context).textTheme.bodyLarge
                                    ?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                              ),
                            )
                          : ListView(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                              children: [
                                Material(
                                  color: colorScheme.surfaceContainerLow,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    side: BorderSide(
                                      color: colorScheme.outlineVariant
                                          .withValues(alpha: 0.45),
                                    ),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      for (
                                        var i = 0;
                                        i < filtered.length;
                                        i++
                                      ) ...[
                                        if (i > 0)
                                          Divider(
                                            height: 1,
                                            thickness: 1,
                                            indent: 68,
                                            endIndent: 16,
                                            color: colorScheme.outlineVariant
                                                .withValues(alpha: 0.35),
                                          ),
                                        Builder(
                                          builder: (context) {
                                            final c = filtered[i];
                                            final rawName =
                                                (c.displayName ?? '').trim();
                                            return ListTile(
                                              contentPadding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 14,
                                                    vertical: 2,
                                                  ),
                                              leading: ContactAvatar(
                                                displayName: rawName,
                                                thumbnail: c.photo?.thumbnail,
                                                radius: 20,
                                              ),
                                              title: Text(
                                                rawName.isNotEmpty
                                                    ? rawName
                                                    : loc.noName,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w500,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              onTap: () =>
                                                  Navigator.of(context).pop(c),
                                            );
                                          },
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ],
                );
              },
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                loc.errorGeneric(e.toString()),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PermissionNeededBody extends StatelessWidget {
  const _PermissionNeededBody({
    required this.loc,
    required this.onOpenSettings,
  });

  final AppLocalizations loc;
  final Future<void> Function() onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(
                Icons.contacts_outlined,
                size: 32,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              loc.importFromContactsNeedPermissionBody,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: () => onOpenSettings(),
              icon: const Icon(Icons.settings_outlined),
              label: Text(loc.openSettings),
            ),
          ],
        ),
      ),
    );
  }
}
