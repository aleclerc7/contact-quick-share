// SPDX-FileCopyrightText: © 2026 Alexandre Leclerc
//
// SPDX-License-Identifier: MPL-2.0

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../models/app_settings.dart';
import '../providers/settings_notifier.dart';
import '../../contacts/models/contact_field_selection.dart';

/// Settings screen for default share fields (name, phones, emails, etc.).
class DefaultShareFieldsScreen extends ConsumerWidget {
  const DefaultShareFieldsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loc = AppLocalizations.of(context)!;
    final asyncSettings = ref.watch(settingsNotifierProvider);

    return Scaffold(
      appBar: AppBar(title: Text(loc.defaultShareFields)),
      body: asyncSettings.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(loc.errorGeneric(e.toString()))),
        data: (settings) {
          final selection =
              settings.defaultShareFields ??
              ContactFieldSelection.defaultSelection();
          final colorScheme = Theme.of(context).colorScheme;
          final toggles = <Widget>[
            SwitchListTile(
              title: Text(loc.fieldName),
              value: selection.name,
              onChanged: (v) =>
                  _update(ref, settings, selection.copyWith(name: v)),
            ),
            SwitchListTile(
              title: Text(loc.nickname),
              value: selection.nickname,
              onChanged: (v) =>
                  _update(ref, settings, selection.copyWith(nickname: v)),
            ),
            SwitchListTile(
              title: Text(loc.fieldPhones),
              value: selection.phones,
              onChanged: (v) =>
                  _update(ref, settings, selection.copyWith(phones: v)),
            ),
            SwitchListTile(
              title: Text(loc.fieldEmails),
              value: selection.emails,
              onChanged: (v) =>
                  _update(ref, settings, selection.copyWith(emails: v)),
            ),
            SwitchListTile(
              title: Text(loc.fieldOrganization),
              value: selection.organizations,
              onChanged: (v) =>
                  _update(ref, settings, selection.copyWith(organizations: v)),
            ),
            SwitchListTile(
              title: Text(loc.fieldAddresses),
              value: selection.addresses,
              onChanged: (v) =>
                  _update(ref, settings, selection.copyWith(addresses: v)),
            ),
            SwitchListTile(
              title: Text(loc.fieldWebsites),
              value: selection.websites,
              onChanged: (v) =>
                  _update(ref, settings, selection.copyWith(websites: v)),
            ),
            SwitchListTile(
              title: Text(loc.fieldSocialMedia),
              value: selection.socialMedias,
              onChanged: (v) =>
                  _update(ref, settings, selection.copyWith(socialMedias: v)),
            ),
            SwitchListTile(
              title: Text(loc.fieldNotes),
              value: selection.notes,
              onChanged: (v) =>
                  _update(ref, settings, selection.copyWith(notes: v)),
            ),
          ];

          return SafeArea(
            top: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 20,
                        color: colorScheme.primary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          loc.defaultShareFieldsIntro,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Material(
                  color: colorScheme.surfaceContainerLow,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: colorScheme.outlineVariant.withValues(alpha: 0.45),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < toggles.length; i++) ...[
                        if (i > 0)
                          Divider(
                            height: 1,
                            thickness: 1,
                            indent: 16,
                            endIndent: 16,
                            color: colorScheme.outlineVariant.withValues(
                              alpha: 0.35,
                            ),
                          ),
                        toggles[i],
                      ],
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _update(
    WidgetRef ref,
    AppSettings settings,
    ContactFieldSelection selection,
  ) {
    ref
        .read(settingsNotifierProvider.notifier)
        .updateSettings(settings.copyWith(defaultShareFields: selection));
  }
}
