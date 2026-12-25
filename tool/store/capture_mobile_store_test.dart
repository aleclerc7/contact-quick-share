// SPDX-FileCopyrightText: © 2026 Alexandre Leclerc
//
// SPDX-License-Identifier: MPL-2.0

import 'dart:io';
import 'dart:ui' as ui;

import 'package:contact_quick_share/core/db/database_manager.dart';
import 'package:contact_quick_share/core/di/app_providers.dart';
import 'package:contact_quick_share/core/theme/app_theme.dart';
import 'package:contact_quick_share/features/business_cards/models/business_card.dart';
import 'package:contact_quick_share/features/business_cards/repositories/business_card_repository.dart';
import 'package:contact_quick_share/features/business_cards/screens/business_card_detail_screen.dart';
import 'package:contact_quick_share/features/contacts/models/contact_field_selection.dart';
import 'package:contact_quick_share/features/contacts/providers/device_contact_repository_provider.dart';
import 'package:contact_quick_share/features/contacts/repositories/device_contact_repository.dart';
import 'package:contact_quick_share/features/contacts/screens/contact_field_selection_screen.dart';
import 'package:contact_quick_share/features/contacts/screens/contacts_screen.dart';
import 'package:contact_quick_share/features/qr_code/models/qr_appearance.dart';
import 'package:contact_quick_share/features/settings/models/app_settings.dart';
import 'package:contact_quick_share/features/settings/providers/settings_notifier.dart';
import 'package:contact_quick_share/features/settings/repositories/settings_repository.dart';
import 'package:contact_quick_share/features/settings/screens/default_appearance_screen.dart';
import 'package:contact_quick_share/features/settings/screens/settings_screen.dart';
import 'package:contact_quick_share/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_contacts/flutter_contacts.dart' as fc;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:pretty_qr_code/pretty_qr_code.dart';

class _TargetProfile {
  const _TargetProfile({
    required this.id,
    required this.logicalSize,
    required this.dpr,
    required this.topPadding,
    required this.bottomPadding,
    required this.isTablet,
  });

  final String id;
  final Size logicalSize;
  final double dpr;
  final double topPadding;
  final double bottomPadding;
  final bool isTablet;

  Size get physicalSize =>
      Size(logicalSize.width * dpr, logicalSize.height * dpr);
}

const _allTargets = <_TargetProfile>[
  _TargetProfile(
    id: 'phone',
    logicalSize: Size(412, 892),
    dpr: 3.0,
    topPadding: 34,
    bottomPadding: 18,
    isTablet: false,
  ),
  _TargetProfile(
    id: 'tablet7',
    logicalSize: Size(960, 600),
    dpr: 2.0,
    topPadding: 22,
    bottomPadding: 12,
    isTablet: true,
  ),
  _TargetProfile(
    id: 'tablet10',
    logicalSize: Size(1280, 720),
    dpr: 2.0,
    topPadding: 22,
    bottomPadding: 12,
    isTablet: true,
  ),
  _TargetProfile(
    id: 'ipad',
    logicalSize: Size(1194, 895),
    dpr: 2.0,
    topPadding: 24,
    bottomPadding: 16,
    isTablet: true,
  ),
];

class _LocaleProfile {
  const _LocaleProfile({
    required this.code,
    required this.storeLocale,
    required this.materialLocale,
    required this.workCardLabel,
    required this.darkCardLabel,
    required this.personalCardLabel,
    required this.ownerFirst,
    required this.ownerLast,
    required this.ownerOrg,
    required this.ownerTitle,
    required this.ownerPhone,
    required this.ownerEmail,
    required this.ownerWebsite,
    required this.personalEmail,
    required this.personalPhone,
    required this.featuredFirst,
    required this.featuredLast,
    required this.featuredOrg,
    required this.featuredTitle,
    required this.featuredPhone,
    required this.featuredEmail,
    required this.featuredWebsite,
    required this.contactNames,
  });

  final String code;
  final String storeLocale;
  final Locale materialLocale;
  final String workCardLabel;
  final String darkCardLabel;
  final String personalCardLabel;
  final String ownerFirst;
  final String ownerLast;
  final String ownerOrg;
  final String ownerTitle;
  final String ownerPhone;
  final String ownerEmail;
  final String ownerWebsite;
  final String personalEmail;
  final String personalPhone;
  final String featuredFirst;
  final String featuredLast;
  final String featuredOrg;
  final String featuredTitle;
  final String featuredPhone;
  final String featuredEmail;
  final String featuredWebsite;
  final List<(String first, String last)> contactNames;

  String get ownerFullName => '$ownerFirst $ownerLast';
  String get featuredFullName => '$featuredFirst $featuredLast';
}

const _allLocales = <_LocaleProfile>[
  _LocaleProfile(
    code: 'en',
    storeLocale: 'en-US',
    materialLocale: Locale('en'),
    workCardLabel: 'Business',
    darkCardLabel: 'Events & Night',
    personalCardLabel: 'Studio & Creative',
    ownerFirst: 'Claire',
    ownerLast: 'Bennett',
    ownerOrg: 'Northstar Studio',
    ownerTitle: 'Product Designer',
    ownerPhone: '+1 (555) 234-8910',
    ownerEmail: 'claire@northstar.example',
    ownerWebsite: 'https://northstar.example',
    personalEmail: 'hello@clairebennett.example',
    personalPhone: '+1 (555) 782-4410',
    featuredFirst: 'Alex',
    featuredLast: 'Rivera',
    featuredOrg: 'Harbor Labs',
    featuredTitle: 'Lead Engineer',
    featuredPhone: '+1 (555) 419-6023',
    featuredEmail: 'alex.rivera@harborlabs.example',
    featuredWebsite: 'https://harborlabs.example',
    contactNames: [
      ('Alex', 'Rivera'),
      ('Amelia', 'Brooks'),
      ('Benjamin', 'Carter'),
      ('Chloe', 'Dawson'),
      ('Daniel', 'Foster'),
      ('Elena', 'Morales'),
      ('Hannah', 'Patel'),
      ('Liam', 'O’Connor'),
      ('Maya', 'Lin'),
      ('Noah', 'Sullivan'),
    ],
  ),
  _LocaleProfile(
    code: 'fr',
    storeLocale: 'fr-FR',
    materialLocale: Locale('fr'),
    workCardLabel: 'Travail',
    darkCardLabel: 'Salon & Conférence',
    personalCardLabel: 'Studio Créatif',
    ownerFirst: 'Camille',
    ownerLast: 'Laurent',
    ownerOrg: 'Atelier Boréal',
    ownerTitle: 'Directrice produit',
    ownerPhone: '+33 6 12 48 90 35',
    ownerEmail: 'camille@atelier-boreal.example',
    ownerWebsite: 'https://atelier-boreal.example',
    personalEmail: 'bonjour@camillelaurent.example',
    personalPhone: '+33 6 45 71 22 08',
    featuredFirst: 'Antoine',
    featuredLast: 'Lefèvre',
    featuredOrg: 'Studio Horizon',
    featuredTitle: 'Ingénieur logiciel',
    featuredPhone: '+33 6 84 21 55 19',
    featuredEmail: 'antoine.lefevre@horizon.example',
    featuredWebsite: 'https://studio-horizon.example',
    contactNames: [
      ('Alice', 'Moreau'),
      ('Antoine', 'Lefèvre'),
      ('Baptiste', 'Girard'),
      ('Chloé', 'Bernard'),
      ('David', 'Chevalier'),
      ('Élise', 'Mercier'),
      ('Hugo', 'Rousseau'),
      ('Léa', 'Fontaine'),
      ('Marc', 'Dupont'),
      ('Sophie', 'Lambert'),
    ],
  ),
  _LocaleProfile(
    code: 'es',
    storeLocale: 'es-ES',
    materialLocale: Locale('es'),
    workCardLabel: 'Trabajo',
    darkCardLabel: 'Eventos y Red',
    personalCardLabel: 'Estudio Creativo',
    ownerFirst: 'Sofía',
    ownerLast: 'Navarro',
    ownerOrg: 'Estudio Norte',
    ownerTitle: 'Diseñadora de producto',
    ownerPhone: '+34 612 480 935',
    ownerEmail: 'sofia@estudionorte.example',
    ownerWebsite: 'https://estudionorte.example',
    personalEmail: 'hola@sofianavarro.example',
    personalPhone: '+34 645 712 208',
    featuredFirst: 'Alejandro',
    featuredLast: 'Mendoza',
    featuredOrg: 'Taller Brisa',
    featuredTitle: 'Ingeniero principal',
    featuredPhone: '+34 684 215 519',
    featuredEmail: 'alejandro@tallerbrisa.example',
    featuredWebsite: 'https://tallerbrisa.example',
    contactNames: [
      ('Alba', 'Serrano'),
      ('Alejandro', 'Mendoza'),
      ('Bruno', 'Castillo'),
      ('Carmen', 'Vega'),
      ('Diego', 'Herrera'),
      ('Elena', 'Domínguez'),
      ('Javier', 'Ruiz'),
      ('Lucía', 'Ortega'),
      ('Mateo', 'Reyes'),
      ('Paula', 'Vargas'),
    ],
  ),
  _LocaleProfile(
    code: 'pt',
    storeLocale: 'pt-BR',
    materialLocale: Locale('pt'),
    workCardLabel: 'Trabalho',
    darkCardLabel: 'Eventos e Rede',
    personalCardLabel: 'Estúdio Criativo',
    ownerFirst: 'Mariana',
    ownerLast: 'Costa',
    ownerOrg: 'Estúdio Aurora',
    ownerTitle: 'Designer de produto',
    ownerPhone: '+55 11 98412-3095',
    ownerEmail: 'mariana@estudioaurora.example',
    ownerWebsite: 'https://estudioaurora.example',
    personalEmail: 'ola@marianacosta.example',
    personalPhone: '+55 11 97125-4408',
    featuredFirst: 'André',
    featuredLast: 'Oliveira',
    featuredOrg: 'Porto Digital',
    featuredTitle: 'Engenheiro de software',
    featuredPhone: '+55 11 96340-8821',
    featuredEmail: 'andre.oliveira@portodigital.example',
    featuredWebsite: 'https://portodigital.example',
    contactNames: [
      ('Amanda', 'Ferreira'),
      ('André', 'Oliveira'),
      ('Bruno', 'Almeida'),
      ('Camila', 'Ribeiro'),
      ('Daniel', 'Martins'),
      ('Fernanda', 'Lima'),
      ('Gabriel', 'Souza'),
      ('Helena', 'Rocha'),
      ('Lucas', 'Pereira'),
      ('Sofia', 'Carvalho'),
    ],
  ),
  _LocaleProfile(
    code: 'de',
    storeLocale: 'de-DE',
    materialLocale: Locale('de'),
    workCardLabel: 'Arbeit',
    darkCardLabel: 'Messe & Events',
    personalCardLabel: 'Kreativstudio',
    ownerFirst: 'Lukas',
    ownerLast: 'Weber',
    ownerOrg: 'Nordlicht Studio',
    ownerTitle: 'Produktdesigner',
    ownerPhone: '+49 151 2348 9012',
    ownerEmail: 'lukas@nordlicht.example',
    ownerWebsite: 'https://nordlicht.example',
    personalEmail: 'hallo@lukasweber.example',
    personalPhone: '+49 170 5541 2088',
    featuredFirst: 'Anna',
    featuredLast: 'Schneider',
    featuredOrg: 'Alpenwerk Labs',
    featuredTitle: 'Software-Ingenieurin',
    featuredPhone: '+49 160 8824 5109',
    featuredEmail: 'anna.schneider@alpenwerk.example',
    featuredWebsite: 'https://alpenwerk.example',
    contactNames: [
      ('Anna', 'Schneider'),
      ('Ben', 'Hoffmann'),
      ('Clara', 'Fischer'),
      ('David', 'Wagner'),
      ('Emma', 'Becker'),
      ('Felix', 'Schulz'),
      ('Hannah', 'Richter'),
      ('Jonas', 'Klein'),
      ('Lena', 'Wolf'),
      ('Maximilian', 'Bauer'),
    ],
  ),
  _LocaleProfile(
    code: 'it',
    storeLocale: 'it-IT',
    materialLocale: Locale('it'),
    workCardLabel: 'Lavoro',
    darkCardLabel: 'Eventi e Fiere',
    personalCardLabel: 'Studio Creativo',
    ownerFirst: 'Giulia',
    ownerLast: 'Rossi',
    ownerOrg: 'Studio Stella',
    ownerTitle: 'Product Designer',
    ownerPhone: '+39 340 512 8903',
    ownerEmail: 'giulia@studiostella.example',
    ownerWebsite: 'https://studiostella.example',
    personalEmail: 'ciao@giuliarossi.example',
    personalPhone: '+39 348 721 4408',
    featuredFirst: 'Alessandro',
    featuredLast: 'Conti',
    featuredOrg: 'Officina Vela',
    featuredTitle: 'Ingegnere software',
    featuredPhone: '+39 339 641 2085',
    featuredEmail: 'alessandro@officinavela.example',
    featuredWebsite: 'https://officinavela.example',
    contactNames: [
      ('Alessandro', 'Conti'),
      ('Beatrice', 'Moretti'),
      ('Chiara', 'Romano'),
      ('Davide', 'Ferrari'),
      ('Elena', 'Esposito'),
      ('Federico', 'Ricci'),
      ('Lorenzo', 'Marino'),
      ('Martina', 'Greco'),
      ('Matteo', 'Bruno'),
      ('Sofia', 'Gallo'),
    ],
  ),
  _LocaleProfile(
    code: 'nl',
    storeLocale: 'nl-NL',
    materialLocale: Locale('nl'),
    workCardLabel: 'Werk',
    darkCardLabel: 'Netwerk & Events',
    personalCardLabel: 'Studio & Creatief',
    ownerFirst: 'Sophie',
    ownerLast: 'Bakker',
    ownerOrg: 'Noordster Studio',
    ownerTitle: 'Productontwerper',
    ownerPhone: '+31 6 1248 9035',
    ownerEmail: 'sophie@noordster.example',
    ownerWebsite: 'https://noordster.example',
    personalEmail: 'hallo@sophiebakker.example',
    personalPhone: '+31 6 4571 2208',
    featuredFirst: 'Bram',
    featuredLast: 'Visser',
    featuredOrg: 'Haven Labs',
    featuredTitle: 'Software-ingenieur',
    featuredPhone: '+31 6 8421 5519',
    featuredEmail: 'bram.visser@havenlabs.example',
    featuredWebsite: 'https://havenlabs.example',
    contactNames: [
      ('Anna', 'de Vries'),
      ('Bram', 'Visser'),
      ('Daan', 'Jansen'),
      ('Emma', 'Smit'),
      ('Finn', 'Meijer'),
      ('Julia', 'de Jong'),
      ('Lars', 'van Dijk'),
      ('Mila', 'Bos'),
      ('Noah', 'Mulder'),
      ('Sanne', 'Kramer'),
    ],
  ),
  _LocaleProfile(
    code: 'pl',
    storeLocale: 'pl-PL',
    materialLocale: Locale('pl'),
    workCardLabel: 'Praca',
    darkCardLabel: 'Konferencje',
    personalCardLabel: 'Studio Kreatywne',
    ownerFirst: 'Zofia',
    ownerLast: 'Nowak',
    ownerOrg: 'Studio Północ',
    ownerTitle: 'Projektantka produktu',
    ownerPhone: '+48 512 480 935',
    ownerEmail: 'zofia@studiopolnoc.example',
    ownerWebsite: 'https://studiopolnoc.example',
    personalEmail: 'czesc@zofianowak.example',
    personalPhone: '+48 604 712 208',
    featuredFirst: 'Adam',
    featuredLast: 'Kowalski',
    featuredOrg: 'Port Technologii',
    featuredTitle: 'Inżynier oprogramowania',
    featuredPhone: '+48 508 215 519',
    featuredEmail: 'adam.kowalski@porttech.example',
    featuredWebsite: 'https://porttech.example',
    contactNames: [
      ('Adam', 'Kowalski'),
      ('Alicja', 'Wiśniewska'),
      ('Bartosz', 'Wójcik'),
      ('Filip', 'Kamiński'),
      ('Hanna', 'Lewandowska'),
      ('Jakub', 'Zieliński'),
      ('Karolina', 'Szymańska'),
      ('Maja', 'Woźniak'),
      ('Mikołaj', 'Dąbrowski'),
      ('Natalia', 'Kozłowska'),
    ],
  ),
];

class _MemoryBusinessCardRepository extends BusinessCardRepository {
  _MemoryBusinessCardRepository(this._cards) : super(DatabaseManager());

  final List<BusinessCard> _cards;

  @override
  Future<List<BusinessCard>> getAll() async => List<BusinessCard>.of(_cards);

  @override
  Future<BusinessCard?> getById(String id) async {
    for (final c in _cards) {
      if (c.id == id) return c;
    }
    return null;
  }

  @override
  Future<void> insert(BusinessCard card) async {
    _cards.insert(0, card);
  }

  @override
  Future<void> update(BusinessCard card) async {
    final idx = _cards.indexWhere((c) => c.id == card.id);
    if (idx >= 0) {
      _cards[idx] = card;
    }
  }

  @override
  Future<void> delete(String id) async {
    _cards.removeWhere((c) => c.id == id);
  }
}

class _MemoryDeviceContactRepository extends DeviceContactRepository {
  _MemoryDeviceContactRepository(this._contacts);

  final List<fc.Contact> _contacts;

  @override
  Future<bool> hasPermission() async => true;

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<List<fc.Contact>> getAll() async => List<fc.Contact>.of(_contacts);

  @override
  Future<fc.Contact?> getById(String id) async {
    for (final c in _contacts) {
      if (c.id == id) return c;
    }
    return null;
  }
}

class _MemorySettingsRepository extends SettingsRepository {
  _MemorySettingsRepository(this._settings);

  AppSettings _settings;

  @override
  Future<AppSettings> load() async => _settings;

  @override
  Future<void> save(AppSettings settings) async {
    _settings = settings;
  }
}

bool _fontsLoaded = false;

String _findMaterialFontsDir() {
  final candidates = <String>[];
  final envRoot = Platform.environment['FLUTTER_ROOT'];
  if (envRoot != null && envRoot.isNotEmpty) {
    candidates.add(p.join(envRoot, 'bin', 'cache', 'artifacts', 'material_fonts'));
  }
  var dir = Directory(p.dirname(Platform.resolvedExecutable));
  for (var i = 0; i < 8; i++) {
    candidates.add(p.join(dir.path, 'bin', 'cache', 'artifacts', 'material_fonts'));
    candidates.add(p.join(dir.path, 'cache', 'artifacts', 'material_fonts'));
    candidates.add(p.join(dir.path, 'artifacts', 'material_fonts'));
    final parent = dir.parent;
    if (parent.path == dir.path) break;
    dir = parent;
  }
  final home = Platform.environment['HOME'];
  if (home != null && home.isNotEmpty) {
    candidates.add(
      p.join(
        home,
        '.local',
        'share',
        'sdk',
        'flutter',
        'bin',
        'cache',
        'artifacts',
        'material_fonts',
      ),
    );
  }
  for (final candidate in candidates) {
    if (File(p.join(candidate, 'MaterialIcons-Regular.otf')).existsSync()) {
      return candidate;
    }
  }
  throw StateError(
    'Could not find Flutter MaterialIcons-Regular.otf in: ${candidates.join(', ')}',
  );
}

Future<void> _loadAppFonts() async {
  if (_fontsLoaded) return;

  Future<void> loadFamily(String family, List<String> paths) async {
    final loader = FontLoader(family);
    for (final filePath in paths) {
      final file = File(filePath);
      if (!file.existsSync()) continue;
      final bytes = await file.readAsBytes();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }

  final materialDir = _findMaterialFontsDir();
  await loadFamily('MaterialIcons', [
    p.join(materialDir, 'MaterialIcons-Regular.otf'),
  ]);
  await loadFamily('Roboto', [
    p.join(materialDir, 'Roboto-Regular.ttf'),
    p.join(materialDir, 'Roboto-Medium.ttf'),
    p.join(materialDir, 'Roboto-Bold.ttf'),
    p.join(materialDir, 'Roboto-Italic.ttf'),
  ]);

  // Load a symbol-capable sans fallback so the "★" star header in AlphabetListView
  // renders crisply (Roboto omits U+2605).
  final symbolCandidates = <String>[
    '/usr/share/fonts/truetype/inter-zorin-os/Inter-Bold.ttf',
    '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',
    '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
    if (Platform.environment['HOME'] != null)
      p.join(
        Platform.environment['HOME']!,
        '.local',
        'share',
        'fonts',
        'DejaVuSans-Bold.ttf',
      ),
  ];
  final symbolPaths = symbolCandidates
      .where((fp) => File(fp).existsSync())
      .take(1)
      .toList();
  if (symbolPaths.isNotEmpty) {
    await loadFamily('SymbolFallback', symbolPaths);
  }

  _fontsLoaded = true;
}

/// Renders a crisp, anti-aliased vector studio emblem PNG for the branded card photo.
Future<Uint8List> _renderStudioAvatarPng() async {
  const size = 256.0;
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder, const Rect.fromLTWH(0, 0, size, size));

  // Rich emerald-to-teal diagonal gradient background
  final bgPaint = ui.Paint()
    ..shader = ui.Gradient.linear(
      const Offset(0, 0),
      const Offset(size, size),
      const [Color(0xFF0E6E58), Color(0xFF144E6B)],
    );
  canvas.drawRect(const Rect.fromLTWH(0, 0, size, size), bgPaint);

  // Subtle warm gold highlight glow in top-right
  final glowPaint = ui.Paint()
    ..shader = ui.Gradient.radial(
      const Offset(size * 0.82, size * 0.18),
      size * 0.55,
      const [Color(0x55F5B027), Color(0x00F5B027)],
    );
  canvas.drawRect(const Rect.fromLTWH(0, 0, size, size), glowPaint);

  // Geometric layered diamond / compass studio mark in crisp white & warm gold
  final center = const Offset(size / 2, size / 2);
  final outerRing = ui.Paint()
    ..color = const Color(0x38FFFFFF)
    ..style = ui.PaintingStyle.stroke
    ..strokeWidth = 6;
  canvas.drawCircle(center, 82, outerRing);

  final prism = ui.Path()
    ..moveTo(size * 0.50, size * 0.20)
    ..lineTo(size * 0.78, size * 0.50)
    ..lineTo(size * 0.50, size * 0.80)
    ..lineTo(size * 0.22, size * 0.50)
    ..close();
  canvas.drawPath(
    prism,
    ui.Paint()
      ..color = const Color(0xFFFFFFFF)
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeJoin = ui.StrokeJoin.round,
  );

  // Inner golden accent spark
  final spark = ui.Path()
    ..moveTo(size * 0.50, size * 0.34)
    ..lineTo(size * 0.62, size * 0.50)
    ..lineTo(size * 0.50, size * 0.66)
    ..lineTo(size * 0.38, size * 0.50)
    ..close();
  canvas.drawPath(spark, ui.Paint()..color = const Color(0xFFF5B027));

  final picture = recorder.endRecording();
  final image = await picture.toImage(size.toInt(), size.toInt());
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  return byteData!.buffer.asUint8List();
}

/// Renders a crisp centered QR emblem badge PNG (white rounded tile + teal/gold mark).
Future<Uint8List> _renderQrCenterLogoPng() async {
  const size = 256.0;
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder, const Rect.fromLTWH(0, 0, size, size));

  // Rounded white badge tile with soft emerald border so embedded QR logo stays crisp
  final rrect = RRect.fromRectAndRadius(
    const Rect.fromLTWH(10, 10, size - 20, size - 20),
    const Radius.circular(56),
  );
  canvas.drawRRect(rrect, ui.Paint()..color = const Color(0xFFFFFFFF));
  canvas.drawRRect(
    rrect,
    ui.Paint()
      ..color = const Color(0xFF0D5C48)
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 12,
  );

  // Inner filled teal diamond + warm amber core
  final outer = ui.Path()
    ..moveTo(size * 0.50, size * 0.22)
    ..lineTo(size * 0.78, size * 0.50)
    ..lineTo(size * 0.50, size * 0.78)
    ..lineTo(size * 0.22, size * 0.50)
    ..close();
  canvas.drawPath(outer, ui.Paint()..color = const Color(0xFF0D5C48));

  final inner = ui.Path()
    ..moveTo(size * 0.50, size * 0.36)
    ..lineTo(size * 0.64, size * 0.50)
    ..lineTo(size * 0.50, size * 0.64)
    ..lineTo(size * 0.36, size * 0.50)
    ..close();
  canvas.drawPath(inner, ui.Paint()..color = const Color(0xFFF5B027));

  final picture = recorder.endRecording();
  final image = await picture.toImage(size.toInt(), size.toInt());
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  return byteData!.buffer.asUint8List();
}

List<BusinessCard> _buildSeedCards(
  _LocaleProfile locale, {
  required Uint8List studioAvatar,
  required Uint8List qrLogo,
}) {
  final now = DateTime.utc(2026, 12, 24, 9, 41).millisecondsSinceEpoch;

  final workContact = fc.Contact(
    id: 'card-contact-work-${locale.code}',
    displayName: locale.ownerFullName,
    name: fc.Name(first: locale.ownerFirst, last: locale.ownerLast),
    phones: [
      fc.Phone(
        number: locale.ownerPhone,
        label: const fc.Label(fc.PhoneLabel.work),
      ),
    ],
    emails: [
      fc.Email(
        address: locale.ownerEmail,
        label: const fc.Label(fc.EmailLabel.work),
      ),
    ],
    organizations: [
      fc.Organization(name: locale.ownerOrg, jobTitle: locale.ownerTitle),
    ],
    websites: [fc.Website(url: locale.ownerWebsite)],
  );

  final darkContact = fc.Contact(
    id: 'card-contact-dark-${locale.code}',
    displayName: locale.ownerFullName,
    name: fc.Name(first: locale.ownerFirst, last: locale.ownerLast),
    phones: [
      fc.Phone(
        number: locale.ownerPhone,
        label: const fc.Label(fc.PhoneLabel.mobile),
      ),
    ],
    emails: [
      fc.Email(
        address: locale.ownerEmail,
        label: const fc.Label(fc.EmailLabel.work),
      ),
    ],
    organizations: [
      fc.Organization(name: locale.ownerOrg, jobTitle: locale.ownerTitle),
    ],
  );

  final brandedContact = fc.Contact(
    id: 'card-contact-branded-${locale.code}',
    displayName: locale.ownerFullName,
    name: fc.Name(first: locale.ownerFirst, last: locale.ownerLast),
    phones: [
      fc.Phone(
        number: locale.personalPhone,
        label: const fc.Label(fc.PhoneLabel.mobile),
      ),
    ],
    emails: [
      fc.Email(
        address: locale.personalEmail,
        label: const fc.Label(fc.EmailLabel.home),
      ),
    ],
    organizations: [
      fc.Organization(name: locale.ownerOrg, jobTitle: locale.ownerTitle),
    ],
    websites: [fc.Website(url: locale.ownerWebsite)],
  );

  return [
    BusinessCard(
      id: 'card-work-${locale.code}',
      cardName: locale.workCardLabel,
      displayFullName: locale.ownerFullName,
      displayOrg: locale.ownerOrg,
      displayTitle: locale.ownerTitle,
      displaySubtitle: '',
      primaryPhone: locale.ownerPhone,
      primaryEmail: locale.ownerEmail,
      backgroundColor: 0xFF1453B8,
      textColor: 0xFFFFFFFF,
      contact: workContact,
      qrAppearance: const QrAppearance(
        primaryColor: 0xFFFFFFFF,
        eyeShape: QrShapeType.smooth,
        dataModuleShape: QrShapeType.smooth,
        dataModuleRoundFactor: 0.85,
      ),
      createdAt: now - 3000,
      updatedAt: now,
    ),
    BusinessCard(
      id: 'card-dark-${locale.code}',
      cardName: locale.darkCardLabel,
      displayFullName: locale.ownerFullName,
      displayOrg: locale.ownerOrg,
      displayTitle: locale.ownerTitle,
      displaySubtitle: '',
      primaryPhone: locale.ownerPhone,
      primaryEmail: locale.ownerEmail,
      backgroundColor: 0xFF101726,
      textColor: 0xFFF2F6FC,
      contact: darkContact,
      qrAppearance: const QrAppearance(
        primaryColor: 0xFFF2F6FC,
        eyeShape: QrShapeType.smooth,
        dataModuleShape: QrShapeType.smooth,
        dataModuleRoundFactor: 0.9,
      ),
      createdAt: now - 2000,
      updatedAt: now - 1000,
    ),
    BusinessCard(
      id: 'card-branded-${locale.code}',
      cardName: locale.personalCardLabel,
      displayFullName: locale.ownerFullName,
      displayOrg: locale.ownerOrg,
      displayTitle: locale.ownerTitle,
      displaySubtitle: '',
      primaryPhone: locale.personalPhone,
      primaryEmail: locale.personalEmail,
      backgroundColor: 0xFFEDF8F3,
      textColor: 0xFF0D4E3D,
      cardPhoto: studioAvatar,
      qrLogo: qrLogo,
      contact: brandedContact,
      qrAppearance: const QrAppearance(
        primaryColor: 0xFF0D5C48,
        eyeShape: QrShapeType.smooth,
        dataModuleShape: QrShapeType.smooth,
        dataModuleRoundFactor: 1.0,
        centerLogoEnabled: true,
        imagePosition: PrettyQrDecorationImagePosition.embedded,
      ),
      createdAt: now - 1000,
      updatedAt: now - 2000,
    ),
  ];
}

List<fc.Contact> _buildSeedContacts(_LocaleProfile locale) {
  final contacts = <fc.Contact>[];
  for (var i = 0; i < locale.contactNames.length; i++) {
    final (first, last) = locale.contactNames[i];
    final isFeatured =
        first == locale.featuredFirst && last == locale.featuredLast;
    if (isFeatured) {
      contacts.add(
        fc.Contact(
          id: 'contact-featured-${locale.code}',
          displayName: locale.featuredFullName,
          name: fc.Name(first: first, last: last),
          phones: [
            fc.Phone(
              number: locale.featuredPhone,
              label: const fc.Label(fc.PhoneLabel.mobile),
            ),
          ],
          emails: [
            fc.Email(
              address: locale.featuredEmail,
              label: const fc.Label(fc.EmailLabel.work),
            ),
          ],
          organizations: [
            fc.Organization(
              name: locale.featuredOrg,
              jobTitle: locale.featuredTitle,
            ),
          ],
          websites: [fc.Website(url: locale.featuredWebsite)],
        ),
      );
    } else {
      contacts.add(
        fc.Contact(
          id: 'contact-${locale.code}-$i',
          displayName: '$first $last',
          name: fc.Name(first: first, last: last),
          phones: [
            fc.Phone(
              number: '+1 (555) 10${i + 1}-40${20 + i}',
              label: const fc.Label(fc.PhoneLabel.mobile),
            ),
          ],
        ),
      );
    }
  }
  return contacts;
}

Future<void> _saveBoundaryPng(
  WidgetTester tester, {
  required GlobalKey boundaryKey,
  required double pixelRatio,
  required String outPath,
}) async {
  await tester.runAsync(() async {
    final renderObj = boundaryKey.currentContext?.findRenderObject();
    if (renderObj is! RenderRepaintBoundary) {
      throw StateError('Capture boundary is not ready for $outPath');
    }
    final image = await renderObj.toImage(pixelRatio: pixelRatio);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (byteData == null) {
      throw StateError('Failed to encode PNG for $outPath');
    }
    final bytes = byteData.buffer.asUint8List();
    if (bytes.isEmpty) {
      throw StateError('Empty PNG bytes for $outPath');
    }
    final file = File(outPath);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes, flush: true);
  });
}

List<String> _parseEnvList(String? raw, List<String> fallback) {
  if (raw == null || raw.trim().isEmpty) return fallback;
  return raw
      .split(RegExp(r'[\s,]+'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList(growable: false);
}

ThemeData _buildTheme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF1463E6),
    brightness: brightness,
  );
  return AppTheme.build(
    scheme,
    fontFamily: 'Roboto',
    fontFamilyFallback: const ['SymbolFallback'],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('capture localized mobile and tablet store screenshots', (
    tester,
  ) async {
    final outRoot =
        Platform.environment['STORE_CAPTURE_OUT']?.trim().isNotEmpty == true
            ? Platform.environment['STORE_CAPTURE_OUT']!.trim()
            : p.join('design', 'store', '.build', 'raw');

    final wantedLangs = _parseEnvList(
      Platform.environment['STORE_CAPTURE_LANGS'],
      const ['en', 'fr', 'es', 'pt', 'de', 'it', 'nl', 'pl'],
    );
    final wantedTargets = _parseEnvList(
      Platform.environment['STORE_CAPTURE_TARGETS'],
      const ['phone', 'tablet7', 'tablet10', 'ipad'],
    );

    final locales = _allLocales
        .where((l) => wantedLangs.contains(l.code))
        .toList(growable: false);
    final targets = _allTargets
        .where((t) => wantedTargets.contains(t.id))
        .toList(growable: false);

    if (locales.isEmpty || targets.isEmpty) {
      throw ArgumentError(
        'Nothing to capture: langs=$wantedLangs targets=$wantedTargets',
      );
    }

    late Uint8List studioAvatar;
    late Uint8List qrLogo;
    await tester.runAsync(() async {
      await _loadAppFonts();
      studioAvatar = await _renderStudioAvatarPng();
      qrLogo = await _renderQrCenterLogoPng();
    });

    for (final locale in locales) {
      final cards = _buildSeedCards(
        locale,
        studioAvatar: studioAvatar,
        qrLogo: qrLogo,
      );
      final contacts = _buildSeedContacts(locale);
      final featuredContact = contacts.firstWhere(
        (c) => c.id == 'contact-featured-${locale.code}',
      );

      for (final target in targets) {
        tester.view.physicalSize = target.physicalSize;
        tester.view.devicePixelRatio = target.dpr;
        tester.view.padding = FakeViewPadding(
          top: target.topPadding * target.dpr,
          bottom: target.bottomPadding * target.dpr,
        );
        tester.view.viewPadding = FakeViewPadding(
          top: target.topPadding * target.dpr,
          bottom: target.bottomPadding * target.dpr,
        );
        final previousDisableShadows = debugDisableShadows;
        debugDisableShadows = false;

        final initialSettings = AppSettings(
          defaultBackgroundColor: 0xFFEDF5FF,
          defaultTextColor: 0xFF0F172A,
          defaultQrAppearance: const QrAppearance(
            primaryColor: 0xFF1463E6,
            eyeShape: QrShapeType.smooth,
            dataModuleShape: QrShapeType.smooth,
            dataModuleRoundFactor: 0.9,
          ),
          themeMode: ThemeMode.light,
          themeSeedColor: 0xFF1463E6,
          autoOpenCardId: cards.first.id,
          defaultShareFields: ContactFieldSelection.defaultSelection(),
          locale: locale.materialLocale,
        );

        final boundaryKey = GlobalKey();
        final navigatorKey = GlobalKey<NavigatorState>();
        final container = ProviderContainer(
          overrides: [
            businessCardRepositoryProvider.overrideWithValue(
              _MemoryBusinessCardRepository(cards),
            ),
            deviceContactRepositoryProvider.overrideWithValue(
              _MemoryDeviceContactRepository(contacts),
            ),
            settingsRepositoryProvider.overrideWithValue(
              _MemorySettingsRepository(initialSettings),
            ),
          ],
        );

        await container.read(settingsNotifierProvider.future);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: Consumer(
              builder: (context, ref, _) {
                final settings = ref.watch(settingsNotifierProvider).valueOrNull;
                final themeMode = settings?.themeMode ?? ThemeMode.light;
                final appLocale = settings?.locale ?? locale.materialLocale;
                return RepaintBoundary(
                  key: boundaryKey,
                  child: MaterialApp(
                    navigatorKey: navigatorKey,
                    debugShowCheckedModeBanner: false,
                    locale: appLocale,
                    localizationsDelegates:
                        AppLocalizations.localizationsDelegates,
                    supportedLocales: AppLocalizations.supportedLocales,
                    theme: _buildTheme(Brightness.light),
                    darkTheme: _buildTheme(Brightness.dark),
                    themeMode: themeMode,
                    home: const ContactsScreen(),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Precache generated in-memory PNGs so MemoryImage paints immediately.
        await tester.runAsync(() async {
          final ctx = navigatorKey.currentContext;
          if (ctx != null && ctx.mounted) {
            await precacheImage(MemoryImage(studioAvatar), ctx);
          }
          final ctx2 = navigatorKey.currentContext;
          if (ctx2 != null && ctx2.mounted) {
            await precacheImage(MemoryImage(qrLogo), ctx2);
          }
        });
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final outDir = p.join(outRoot, locale.storeLocale, target.id);

        // 1. Home screen (Light) — Business cards + A-Z contacts
        await _saveBoundaryPng(
          tester,
          boundaryKey: boundaryKey,
          pixelRatio: target.dpr,
          outPath: p.join(outDir, '01-home.png'),
        );

        // 2. Full-screen dark mode QR code
        await container
            .read(settingsNotifierProvider.notifier)
            .updateSettings(initialSettings.copyWith(themeMode: ThemeMode.dark));
        navigatorKey.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) => BusinessCardDetailScreen(cardId: cards[1].id),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await _saveBoundaryPng(
          tester,
          boundaryKey: boundaryKey,
          pixelRatio: target.dpr,
          outPath: p.join(outDir, '02-qr-dark.png'),
        );
        navigatorKey.currentState!.pop();
        await container
            .read(settingsNotifierProvider.notifier)
            .updateSettings(initialSettings.copyWith(themeMode: ThemeMode.light));
        await tester.pumpAndSettle();

        // 3. Branded personalized QR code with custom colors, display photo & center logo
        navigatorKey.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) => BusinessCardDetailScreen(cardId: cards[2].id),
          ),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await _saveBoundaryPng(
          tester,
          boundaryKey: boundaryKey,
          pixelRatio: target.dpr,
          outPath: p.join(outDir, '03-qr-branded.png'),
        );
        navigatorKey.currentState!.pop();
        await tester.pumpAndSettle();

        // 4. Selective field sharing (ContactFieldSelectionScreen)
        navigatorKey.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) =>
                ContactFieldSelectionScreen(contact: featuredContact),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await _saveBoundaryPng(
          tester,
          boundaryKey: boundaryKey,
          pixelRatio: target.dpr,
          outPath: p.join(outDir, '04-selective-share.png'),
        );
        navigatorKey.currentState!.pop();
        await tester.pumpAndSettle();

        // 5. QR customization & Material 3 color wheel picker
        navigatorKey.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) => const DefaultAppearanceScreen(),
          ),
        );
        await tester.pumpAndSettle();
        final loc = AppLocalizations.of(navigatorKey.currentContext!)!;
        // Open the QR color picker dialog via the QR color swatch (third 32x32 swatch
        // or the first swatch — open Background color swatch with vivid brand blue).
        final swatches = find.byWidgetPredicate((w) {
          if (w is! Container) return false;
          final constraints = w.constraints;
          if (constraints == null) return false;
          return constraints.minWidth == 32 &&
              constraints.maxWidth == 32 &&
              constraints.minHeight == 32 &&
              constraints.maxHeight == 32;
        });
        expect(swatches, findsWidgets);
        // Tap the QR Color swatch (vivid brand blue) so the Color Picker opens on
        // a rich blue hue with crisp Material 3 tonal shades.
        final targetSwatch = swatches.last;
        await tester.ensureVisible(targetSwatch);
        await tester.pumpAndSettle();
        await tester.tap(swatches.last);
        await tester.pumpAndSettle();
        // Switch picker dialog to the Wheel tab so color wheel + shades + M3 tonal palette show.
        final wheelTab = find.text(loc.colorPickerWheel);
        if (wheelTab.evaluate().isNotEmpty) {
          await tester.tap(wheelTab.first);
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
        await _saveBoundaryPng(
          tester,
          boundaryKey: boundaryKey,
          pixelRatio: target.dpr,
          outPath: p.join(outDir, '05-customize.png'),
        );
        // Dismiss dialog then pop DefaultAppearanceScreen
        navigatorKey.currentState!.pop();
        await tester.pumpAndSettle();
        navigatorKey.currentState!.pop();
        await tester.pumpAndSettle();

        // 6. Settings screen
        navigatorKey.currentState!.push(
          MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await _saveBoundaryPng(
          tester,
          boundaryKey: boundaryKey,
          pixelRatio: target.dpr,
          outPath: p.join(outDir, '06-settings.png'),
        );
        navigatorKey.currentState!.pop();
        await tester.pumpAndSettle();

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        container.dispose();
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.view.resetPadding();
        tester.view.resetViewPadding();
        debugDisableShadows = previousDisableShadows;
      }
    }
  });
}
