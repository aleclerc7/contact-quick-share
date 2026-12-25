// SPDX-FileCopyrightText: © 2026 Alexandre Leclerc
//
// SPDX-License-Identifier: MPL-2.0

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';

import '../../../core/utils/appearance_image_normalizer.dart';
import '../../../core/widgets/form_section_title.dart';
import '../../../l10n/app_localizations.dart';
import '../../settings/services/default_appearance_resolver.dart';
import '../config/color_picker_config.dart';
import '../models/appearance_config.dart';
import '../models/qr_appearance.dart';
import 'qr_appearance_preview.dart';

class _ColorPreset {
  const _ColorPreset({
    required this.backgroundColor,
    required this.textColor,
    required this.qrPrimaryColor,
    this.isAuto = false,
  });

  final int? backgroundColor;
  final int? textColor;
  final int? qrPrimaryColor;
  final bool isAuto;
}

/// Reusable appearance editor: sticky live preview, quick presets, card colors,
/// photos (optional), and QR style controls.
/// Used by BusinessCardAppearanceTab and Settings > Default QR Code Style.
/// When [resolver] is provided (business card), the "no color" swatch shows the
/// effective default behind the diagonal line. When null (settings screen), uses theme.
class AppearanceEditorWidget extends StatelessWidget {
  const AppearanceEditorWidget({
    super.key,
    required this.config,
    required this.onChanged,
    this.resolver,
    this.showPhotoSection = true,
    this.previewDisplayName = 'Your Name',
    this.previewSubtitle = 'Your info',
    this.sampleVCardData,
  });

  final AppearanceConfig config;
  final void Function(AppearanceConfig) onChanged;
  final DefaultAppearanceResolver? resolver;
  final bool showPhotoSection;
  final String previewDisplayName;
  final String previewSubtitle;
  final String? sampleVCardData;

  static const _previewBorder = 12.0;

  static const _defaultSampleVCard =
      'BEGIN:VCARD\nVERSION:3.0\nFN:Your Name\nORG:Your Company\nTITLE:Your Title\nEND:VCARD';

  static const _presets = <_ColorPreset>[
    _ColorPreset(
      backgroundColor: null,
      textColor: null,
      qrPrimaryColor: null,
      isAuto: true,
    ),
    _ColorPreset(
      backgroundColor: 0xFF1453B8,
      textColor: 0xFFFFFFFF,
      qrPrimaryColor: 0xFFFFFFFF,
    ),
    _ColorPreset(
      backgroundColor: 0xFF101726,
      textColor: 0xFFF2F6FC,
      qrPrimaryColor: 0xFFF2F6FC,
    ),
    _ColorPreset(
      backgroundColor: 0xFFEDF8F3,
      textColor: 0xFF0D4E3D,
      qrPrimaryColor: 0xFF0D5C48,
    ),
    _ColorPreset(
      backgroundColor: 0xFFFBF5EE,
      textColor: 0xFF3E2723,
      qrPrimaryColor: 0xFF5D4037,
    ),
    _ColorPreset(
      backgroundColor: 0xFF2B193D,
      textColor: 0xFFF5EEFF,
      qrPrimaryColor: 0xFFF5EEFF,
    ),
    _ColorPreset(
      backgroundColor: 0xFFFFFFFF,
      textColor: 0xFF111827,
      qrPrimaryColor: 0xFF111827,
    ),
  ];

  /// Returns a minimal vCard that always fits QR Version 1 (~17 bytes with H correction).
  /// Use for preview-only contexts (appearance editor) so the QR always renders.
  static String minimalPreviewVCard(String name) {
    final safeName = name.trim().isEmpty ? 'Your Name' : name;
    return 'BEGIN:VCARD\nVERSION:3.0\nFN:$safeName\nEND:VCARD';
  }

  Widget _buildGroupedCard(BuildContext context, List<Widget> children) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: colorScheme.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(mainAxisSize: MainAxisSize.min, children: children),
    );
  }

  Widget _buildDivider(BuildContext context) {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 16,
      endIndent: 16,
      color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.35),
    );
  }

  Widget _buildPreviewCard(
    BuildContext context, {
    required bool compactHorizontal,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final themeDefaultCardBg = colorScheme.surfaceContainerLow;
    final themeOnSurface = colorScheme.onSurface;
    final bgColor = resolver != null
        ? resolver!.resolveBackgroundColor(config.backgroundColor)
        : (config.backgroundColor != null
              ? Color(config.backgroundColor!)
              : themeDefaultCardBg);
    final textColor = resolver != null
        ? resolver!.resolveTextColor(config.textColor)
        : (config.textColor != null
              ? Color(config.textColor!)
              : themeOnSurface);
    final sampleData = sampleVCardData ?? _defaultSampleVCard;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final qrWidget = QrAppearancePreviewWidget(
      appearance: config.qrAppearance,
      sampleData: sampleData,
      centerImage: config.qrLogo,
      size: compactHorizontal ? 132 : 152,
      backgroundColor: bgColor,
      border: 6,
      primaryColorOverride: resolver?.resolveQrPrimaryColor(
        config.qrAppearance.primaryColor,
      ),
    );

    final textBlock = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          previewDisplayName,
          style: TextStyle(
            fontSize: compactHorizontal ? 16 : 17,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
            color: textColor,
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        if (previewSubtitle.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            previewSubtitle,
            style: TextStyle(
              fontSize: 13,
              color: textColor.withValues(alpha: 0.8),
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ],
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: textColor.withValues(alpha: 0.14),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: bgColor.withValues(alpha: isDark ? 0.35 : 0.16),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(_previewBorder),
        child: compactHorizontal
            ? Row(
                children: [
                  qrWidget,
                  const SizedBox(width: 14),
                  Expanded(child: textBlock),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  qrWidget,
                  const SizedBox(height: 12),
                  SizedBox(width: double.infinity, child: textBlock),
                ],
              ),
      ),
    );
  }

  Widget _buildPresetsStrip(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final themeDefaultCardBg = colorScheme.surfaceContainerLow;
    final themeOnSurface = colorScheme.onSurface;
    final autoBg = resolver?.defaultBackgroundColor ?? themeDefaultCardBg;
    final autoAccent = resolver?.defaultQrPrimaryColor ?? themeOnSurface;

    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
        itemCount: _presets.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final preset = _presets[index];
          final isSelected =
              config.backgroundColor == preset.backgroundColor &&
              config.textColor == preset.textColor &&
              config.qrAppearance.primaryColor == preset.qrPrimaryColor;
          final bg = preset.isAuto ? autoBg : Color(preset.backgroundColor!);
          final accent = preset.isAuto
              ? autoAccent
              : Color(preset.qrPrimaryColor!);

          return GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              onChanged(
                config.copyWith(
                  backgroundColor: preset.backgroundColor,
                  textColor: preset.textColor,
                  qrAppearance: config.qrAppearance.copyWith(
                    primaryColor: preset.qrPrimaryColor,
                    gradient: null,
                  ),
                ),
              );
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 44,
              height: 44,
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected ? colorScheme.primary : Colors.transparent,
                  width: 2.2,
                ),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: bg,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: colorScheme.outlineVariant.withValues(alpha: 0.7),
                    width: 1,
                  ),
                ),
                child: Center(
                  child: preset.isAuto
                      ? Icon(
                          Icons.auto_awesome_rounded,
                          size: 16,
                          color: accent,
                        )
                      : Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            color: accent,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: bg.withValues(alpha: 0.4),
                              width: 1,
                            ),
                          ),
                        ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCardSection(BuildContext context, AppLocalizations loc) {
    final colorScheme = Theme.of(context).colorScheme;
    final themeDefaultCardBg = colorScheme.surfaceContainerLow;
    final themeOnSurface = colorScheme.onSurface;
    final effectiveBgDefault =
        resolver?.defaultBackgroundColor ?? themeDefaultCardBg;
    final effectiveTextDefault = resolver?.defaultTextColor ?? themeOnSurface;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: FormSectionTitle(title: loc.card),
        ),
        _buildPresetsStrip(context),
        const SizedBox(height: 10),
        _buildGroupedCard(context, [
          _buildInlineColorPicker(
            context,
            loc,
            loc.backgroundColor,
            config.backgroundColor,
            effectiveBgDefault,
            (value) => onChanged(config.copyWith(backgroundColor: value)),
          ),
          _buildDivider(context),
          _buildInlineColorPicker(
            context,
            loc,
            loc.textColor,
            config.textColor,
            effectiveTextDefault,
            (value) => onChanged(config.copyWith(textColor: value)),
          ),
          if (showPhotoSection) ...[
            _buildDivider(context),
            Padding(
              padding: const EdgeInsets.all(16),
              child: _buildImagePicker(
                context,
                loc,
                config.cardPhoto,
                loc.imageOrLogo,
                AppearanceImageKind.cardPhoto,
                (bytes) => onChanged(config.copyWith(cardPhoto: bytes)),
              ),
            ),
          ],
        ]),
      ],
    );
  }

  Widget _buildQrSection(BuildContext context, AppLocalizations loc) {
    final themeOnSurface = Theme.of(context).colorScheme.onSurface;
    final effectiveQrDefault = resolver != null
        ? resolver!.resolveQrPrimaryColor(config.qrAppearance.primaryColor)
        : (config.qrAppearance.primaryColor != null
              ? Color(config.qrAppearance.primaryColor!)
              : themeOnSurface);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: FormSectionTitle(title: loc.qrCodeStyle),
        ),
        _buildGroupedCard(context, [
          _buildInlineColorPicker(
            context,
            loc,
            loc.color,
            config.qrAppearance.primaryColor,
            effectiveQrDefault,
            (value) => onChanged(
              config.copyWith(
                qrAppearance: config.qrAppearance.copyWith(
                  primaryColor: value,
                  gradient: null,
                ),
              ),
            ),
            allowNone: true,
          ),
          _buildDivider(context),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  loc.style,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<QrShapeType>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                        value: QrShapeType.smooth,
                        label: Text(
                          loc.qrShapeSmooth,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      ButtonSegment(
                        value: QrShapeType.squares,
                        label: Text(
                          loc.qrShapeSquares,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      ButtonSegment(
                        value: QrShapeType.dots,
                        label: Text(
                          loc.qrShapeDots,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                    selected: {config.qrAppearance.dataModuleShape},
                    onSelectionChanged: (selected) {
                      final s = selected.first;
                      HapticFeedback.selectionClick();
                      onChanged(
                        config.copyWith(
                          qrAppearance: config.qrAppearance.copyWith(
                            dataModuleShape: s,
                            eyeShape: s,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          if (config.qrAppearance.dataModuleShape != QrShapeType.dots) ...[
            _buildDivider(context),
            SwitchListTile(
              title: Text(loc.roundedCorners),
              subtitle: Text(loc.roundedCornersSubtitle),
              value: config.qrAppearance.dataModuleShape == QrShapeType.smooth
                  ? config.qrAppearance.dataModuleRoundFactor > 0
                  : config.qrAppearance.eyeShapeRounding > 0,
              onChanged: (v) {
                final qr = config.qrAppearance;
                final updated = qr.dataModuleShape == QrShapeType.smooth
                    ? qr.copyWith(dataModuleRoundFactor: v ? 1.0 : 0)
                    : qr.copyWith(eyeShapeRounding: v ? 0.5 : 0);
                onChanged(config.copyWith(qrAppearance: updated));
              },
            ),
          ],
          _buildDivider(context),
          SwitchListTile(
            title: Text(loc.background),
            subtitle: Text(loc.backgroundSubtitle),
            value: config.qrAppearance.backgroundColor != null,
            onChanged: (v) {
              onChanged(
                config.copyWith(
                  qrAppearance: config.qrAppearance.copyWith(
                    backgroundColor: v
                        ? (effectiveQrDefault.toARGB32() & 0x00FFFFFF |
                              0x10000000)
                        : null,
                  ),
                ),
              );
            },
          ),
          _buildDivider(context),
          SwitchListTile(
            title: Text(loc.quietZone),
            subtitle: Text(loc.quietZoneSubtitle),
            value: config.qrAppearance.quietZoneModules > 0,
            onChanged: (v) {
              onChanged(
                config.copyWith(
                  qrAppearance: config.qrAppearance.copyWith(
                    quietZoneModules: v ? 4.0 : 0,
                  ),
                ),
              );
            },
          ),
          if (showPhotoSection) ...[
            _buildDivider(context),
            Padding(
              padding: const EdgeInsets.all(16),
              child: _buildImagePicker(
                context,
                loc,
                config.qrLogo,
                loc.qrCenterImage,
                AppearanceImageKind.qrLogo,
                (bytes) => onChanged(
                  config.copyWith(
                    qrLogo: bytes,
                    qrAppearance: config.qrAppearance.copyWith(
                      centerLogoEnabled: bytes != null,
                    ),
                  ),
                ),
              ),
            ),
          ],
          if (config.qrLogo != null && showPhotoSection) ...[
            _buildDivider(context),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    loc.logoPosition,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<PrettyQrDecorationImagePosition>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(
                          value: PrettyQrDecorationImagePosition.embedded,
                          label: Text(
                            loc.embedded,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        ButtonSegment(
                          value: PrettyQrDecorationImagePosition.foreground,
                          label: Text(
                            loc.foreground,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        ButtonSegment(
                          value: PrettyQrDecorationImagePosition.background,
                          label: Text(
                            loc.background,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                      selected: {config.qrAppearance.imagePosition},
                      onSelectionChanged: (selected) {
                        HapticFeedback.selectionClick();
                        onChanged(
                          config.copyWith(
                            qrAppearance: config.qrAppearance.copyWith(
                              imagePosition: selected.first,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ]),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildControlsList(BuildContext context, AppLocalizations loc) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildCardSection(context, loc),
        const SizedBox(height: 24),
        _buildQrSection(context, loc),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final size = MediaQuery.of(context).size;
    final isLandscape = size.width > size.height;
    final colorScheme = Theme.of(context).colorScheme;

    if (isLandscape) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: size.width * 0.42,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: FormSectionTitle(title: loc.preview),
                  ),
                  _buildPreviewCard(context, compactHorizontal: false),
                ],
              ),
            ),
          ),
          VerticalDivider(
            width: 1,
            thickness: 1,
            color: colorScheme.outlineVariant.withValues(alpha: 0.4),
          ),
          Expanded(child: _buildControlsList(context, loc)),
        ],
      );
    }

    return Column(
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: colorScheme.surface,
            border: Border(
              bottom: BorderSide(
                color: colorScheme.outlineVariant.withValues(alpha: 0.45),
              ),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: _buildPreviewCard(context, compactHorizontal: true),
          ),
        ),
        Expanded(child: _buildControlsList(context, loc)),
      ],
    );
  }

  Widget _buildColorSwatch(
    BuildContext context, {
    required Color displayColor,
    required bool isNone,
  }) {
    return SizedBox(
      width: 32,
      height: 32,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: displayColor,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: Theme.of(
                  context,
                ).colorScheme.outline.withValues(alpha: 0.7),
              ),
            ),
          ),
          if (isNone)
            Positioned.fill(
              child: CustomPaint(
                painter: _DiagonalLinePainter(
                  color: Colors.red.shade400,
                  strokeWidth: 2,
                ),
                size: const Size(32, 32),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildInlineColorPicker(
    BuildContext context,
    AppLocalizations loc,
    String label,
    int? currentValue,
    Color effectiveDefault,
    void Function(int?) onChanged, {
    bool allowNone = true,
  }) {
    final displayColor = currentValue != null
        ? Color(currentValue)
        : effectiveDefault;

    Future<void> openPicker() async {
      final picked = await showAppColorPickerDialogWithConfirmation(
        context,
        displayColor,
      );
      if (picked != null) onChanged(picked.toARGB32());
    }

    return InkWell(
      onTap: openPicker,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: Theme.of(
                  context,
                ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
              ),
            ),
            if (allowNone && currentValue != null) ...[
              TextButton(
                onPressed: () => onChanged(null),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                child: Text(loc.none),
              ),
              const SizedBox(width: 6),
            ],
            _buildColorSwatch(
              context,
              displayColor: displayColor,
              isNone: currentValue == null && allowNone,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImagePicker(
    BuildContext context,
    AppLocalizations loc,
    Uint8List? currentBytes,
    String label,
    AppearanceImageKind imageKind,
    void Function(Uint8List?) onPicked,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        _ImagePickerButton(
          currentBytes: currentBytes,
          imageKind: imageKind,
          messageInputTooLarge: loc.appearanceImageInputTooLarge,
          messageDecodeFailed: loc.appearanceImageCouldNotProcess,
          onPicked: onPicked,
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: Theme.of(
                  context,
                ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
              ),
              if (currentBytes != null) ...[
                const SizedBox(height: 6),
                TextButton.icon(
                  onPressed: () => onPicked(null),
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 16,
                    color: colorScheme.error,
                  ),
                  label: Text(
                    loc.remove,
                    style: TextStyle(color: colorScheme.error),
                  ),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ImagePickerButton extends StatefulWidget {
  const _ImagePickerButton({
    required this.currentBytes,
    required this.imageKind,
    required this.messageInputTooLarge,
    required this.messageDecodeFailed,
    required this.onPicked,
  });

  final Uint8List? currentBytes;
  final AppearanceImageKind imageKind;
  final String messageInputTooLarge;
  final String messageDecodeFailed;
  final void Function(Uint8List?) onPicked;

  @override
  State<_ImagePickerButton> createState() => _ImagePickerButtonState();
}

class _ImagePickerButtonState extends State<_ImagePickerButton> {
  bool _isPicking = false;

  Future<void> _pickImage() async {
    if (_isPicking) return;
    setState(() => _isPicking = true);
    try {
      final picker = ImagePicker();
      final maxEdge = AppearanceImageNormalizer.maxEdgeFor(
        widget.imageKind,
      ).toDouble();
      final xFile = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: maxEdge,
        maxHeight: maxEdge,
        imageQuality: 90,
      );
      if (xFile != null) {
        final bytes = await xFile.readAsBytes();
        final result = AppearanceImageNormalizer.normalize(
          bytes,
          widget.imageKind,
        );
        if (!mounted) return;
        if (result.isSuccess) {
          widget.onPicked(result.bytes);
        } else {
          final msg =
              result.error == AppearanceImageNormalizeError.inputTooLarge
              ? widget.messageInputTooLarge
              : widget.messageDecodeFailed;
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(msg)));
        }
      }
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final hasImage = widget.currentBytes != null;
    final radius = BorderRadius.circular(16);

    return AbsorbPointer(
      absorbing: _isPicking,
      child: GestureDetector(
        onTap: _pickImage,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest,
                borderRadius: radius,
                border: Border.all(
                  color: colorScheme.outlineVariant.withValues(alpha: 0.6),
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: hasImage
                  ? Image.memory(widget.currentBytes!, fit: BoxFit.cover)
                  : Icon(
                      Icons.add_photo_alternate_outlined,
                      size: 30,
                      color: colorScheme.primary,
                    ),
            ),
            if (hasImage && !_isPicking)
              Positioned(
                right: -4,
                bottom: -4,
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: colorScheme.primary,
                    shape: BoxShape.circle,
                    border: Border.all(color: colorScheme.surface, width: 2),
                  ),
                  child: Icon(
                    Icons.edit_rounded,
                    size: 13,
                    color: colorScheme.onPrimary,
                  ),
                ),
              ),
            if (_isPicking)
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    color: colorScheme.surface.withValues(alpha: 0.72),
                    borderRadius: radius,
                  ),
                  child: const Center(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Paints a diagonal line from top-left to bottom-right to indicate "no color".
class _DiagonalLinePainter extends CustomPainter {
  _DiagonalLinePainter({required this.color, required this.strokeWidth});

  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset.zero, Offset(size.width, size.height), paint);
  }

  @override
  bool shouldRepaint(covariant _DiagonalLinePainter oldDelegate) =>
      color != oldDelegate.color || strokeWidth != oldDelegate.strokeWidth;
}
