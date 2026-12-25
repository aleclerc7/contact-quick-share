// SPDX-FileCopyrightText: © 2026 Alexandre Leclerc
//
// SPDX-License-Identifier: MPL-2.0

import 'package:contact_quick_share/core/db/database_manager.dart';
import 'package:contact_quick_share/core/di/app_providers.dart';
import 'package:contact_quick_share/core/theme/app_theme.dart';
import 'package:contact_quick_share/features/business_cards/models/business_card.dart';
import 'package:contact_quick_share/features/business_cards/repositories/business_card_repository.dart';
import 'package:contact_quick_share/features/business_cards/screens/business_card_detail_screen.dart';
import 'package:contact_quick_share/features/qr_code/models/qr_appearance.dart';
import 'package:contact_quick_share/features/qr_code/models/qr_display_payload.dart';
import 'package:contact_quick_share/features/qr_code/widgets/qr_display_view.dart';
import 'package:contact_quick_share/features/settings/models/app_settings.dart';
import 'package:contact_quick_share/features/settings/providers/settings_notifier.dart';
import 'package:contact_quick_share/features/settings/repositories/settings_repository.dart';
import 'package:contact_quick_share/features/settings/services/default_appearance_resolver.dart';
import 'package:contact_quick_share/l10n/app_localizations.dart';
import 'package:flutter_contacts/flutter_contacts.dart' as fc;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeBusinessCardRepository extends BusinessCardRepository {
  _FakeBusinessCardRepository(this._card) : super(DatabaseManager());

  BusinessCard _card;

  @override
  Future<List<BusinessCard>> getAll() async => [_card];

  @override
  Future<BusinessCard?> getById(String id) async =>
      id == _card.id ? _card : null;

  @override
  Future<void> update(BusinessCard card) async {
    _card = card;
  }
}

class _FakeSettingsRepository extends SettingsRepository {
  @override
  Future<AppSettings> load() async =>
      AppSettings(defaultQrAppearance: QrAppearance.defaultAppearance());

  @override
  Future<void> save(AppSettings settings) async {}
}

void main() {
  testWidgets(
    'QrDisplayView does not overflow on compact screen with large text scale',
    (tester) async {
      tester.view.physicalSize = const Size(360, 520);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final contact = fc.Contact(
        displayName: 'Alexandra Montgomery-Richardson',
        phones: [
          fc.Phone(
            number: '+1 (555) 234-8910',
            label: const fc.Label(fc.PhoneLabel.mobile),
          ),
          fc.Phone(
            number: '+1 (555) 987-6543',
            label: const fc.Label(fc.PhoneLabel.work),
          ),
        ],
        emails: [
          fc.Email(
            address: 'alexandra.montgomery@example-company.com',
            label: const fc.Label(fc.EmailLabel.work),
          ),
        ],
        organizations: [
          const fc.Organization(
            name: 'Northstar Creative Studio',
            jobTitle: 'Principal Product Designer',
          ),
        ],
        websites: [fc.Website(url: 'https://northstar.example')],
      );

      final payload = QrDisplayPayload(
        vCardContent:
            'BEGIN:VCARD\nVERSION:3.0\nFN:Alexandra Montgomery-Richardson\nEND:VCARD',
        qrAppearance: QrAppearance.defaultAppearance(),
        displayContact: contact,
      );

      final scheme = ColorScheme.fromSeed(seedColor: Colors.blue);
      final resolver = DefaultAppearanceResolver(
        settings: null,
        colorScheme: scheme,
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.build(scheme),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(360, 520),
                textScaler: TextScaler.linear(1.6),
              ),
              child: Scaffold(
                body: QrDisplayView(
                  payload: payload,
                  resolver: resolver,
                  expansionScopeId: 'compact_test',
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Scroll chevron into view if needed, expand additional details, and verify no overflow.
      final chevron = find.byIcon(Icons.keyboard_arrow_down_rounded);
      await tester.ensureVisible(chevron);
      await tester.pumpAndSettle();
      await tester.tap(chevron);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'BusinessCardDetailScreen exiting edit mode during resize does not throw',
    (tester) async {
      final now = DateTime.utc(2026, 12, 24).millisecondsSinceEpoch;
      final card = BusinessCard(
        id: 'card-1',
        cardName: 'Work',
        displayFullName: 'Claire Bennett',
        displayOrg: 'Northstar',
        displayTitle: 'Designer',
        displaySubtitle: '',
        primaryPhone: '+1 555 234 8910',
        primaryEmail: 'claire@northstar.example',
        contact: fc.Contact(
          displayName: 'Claire Bennett',
          name: const fc.Name(first: 'Claire', last: 'Bennett'),
          phones: [
            fc.Phone(
              number: '+1 555 234 8910',
              label: const fc.Label(fc.PhoneLabel.work),
            ),
          ],
        ),
        qrAppearance: QrAppearance.defaultAppearance(),
        createdAt: now,
        updatedAt: now,
      );

      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.view.resetViewInsets();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            businessCardRepositoryProvider.overrideWithValue(
              _FakeBusinessCardRepository(card),
            ),
            settingsRepositoryProvider.overrideWithValue(
              _FakeSettingsRepository(),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.build(ColorScheme.fromSeed(seedColor: Colors.blue)),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('en'),
            home: const BusinessCardDetailScreen(cardId: 'card-1'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open action menu and enter edit mode.
      await tester.tap(find.byIcon(Icons.more_horiz_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit card'));
      await tester.pumpAndSettle();

      // Simulate keyboard open, then exit edit mode while keyboard animates down.
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pump();

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pump(const Duration(milliseconds: 50));

      // Trigger viewport metric changes mid-AnimatedSwitcher crossfade.
      tester.view.viewInsets = const FakeViewPadding(bottom: 150);
      await tester.pump(const Duration(milliseconds: 50));
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    },
  );
}
