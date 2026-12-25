// SPDX-FileCopyrightText: © 2026 Alexandre Leclerc
//
// SPDX-License-Identifier: MPL-2.0

import 'package:material_ui/material_ui.dart';

import 'package:flutter_contacts/flutter_contacts.dart';

import '../../../core/widgets/form_section_title.dart';
import '../../../l10n/app_localizations.dart';
import '../models/contact_field_selection.dart';

/// Reusable widget: toggles for each shareable value on the contact.
/// Used in ContactFieldSelectionScreen and as edit content in QrDisplayScreen.
class ContactFieldSelectionWidget extends StatefulWidget {
  const ContactFieldSelectionWidget({
    super.key,
    required this.contact,
    required this.initialSelection,
    required this.onSelectionChanged,
    this.primaryButtonLabel = 'Done',
    this.onPrimary,
  });

  final Contact contact;
  final ContactFieldSelection initialSelection;
  final void Function(ContactFieldSelection) onSelectionChanged;
  final String primaryButtonLabel;
  final VoidCallback? onPrimary;

  @override
  State<ContactFieldSelectionWidget> createState() =>
      _ContactFieldSelectionWidgetState();
}

class _ContactFieldSelectionWidgetState
    extends State<ContactFieldSelectionWidget> {
  late ContactFieldSelection _selection;

  @override
  void initState() {
    super.initState();
    _selection = widget.initialSelection;
  }

  @override
  void didUpdateWidget(ContactFieldSelectionWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSelection != oldWidget.initialSelection) {
      _selection = widget.initialSelection;
    }
  }

  void _setName(bool value) {
    setState(() {
      _selection = _selection.copyWith(name: value);
      widget.onSelectionChanged(_selection);
    });
  }

  void _setNickname(bool value) {
    setState(() {
      _selection = _selection.copyWith(nickname: value);
      widget.onSelectionChanged(_selection);
    });
  }

  void _setPhone(int index, bool value) {
    final next = List<bool>.from(_selection.phoneItems);
    if (index < 0 || index >= next.length) return;
    next[index] = value;
    setState(() {
      _selection = _selection.copyWith(phoneItems: next);
      widget.onSelectionChanged(_selection);
    });
  }

  void _setEmail(int index, bool value) {
    final next = List<bool>.from(_selection.emailItems);
    if (index < 0 || index >= next.length) return;
    next[index] = value;
    setState(() {
      _selection = _selection.copyWith(emailItems: next);
      widget.onSelectionChanged(_selection);
    });
  }

  void _setOrganization(int index, bool value) {
    final next = List<bool>.from(_selection.organizationItems);
    if (index < 0 || index >= next.length) return;
    next[index] = value;
    setState(() {
      _selection = _selection.copyWith(organizationItems: next);
      widget.onSelectionChanged(_selection);
    });
  }

  void _setAddress(int index, bool value) {
    final next = List<bool>.from(_selection.addressItems);
    if (index < 0 || index >= next.length) return;
    next[index] = value;
    setState(() {
      _selection = _selection.copyWith(addressItems: next);
      widget.onSelectionChanged(_selection);
    });
  }

  void _setWebsite(int index, bool value) {
    final next = List<bool>.from(_selection.websiteItems);
    if (index < 0 || index >= next.length) return;
    next[index] = value;
    setState(() {
      _selection = _selection.copyWith(websiteItems: next);
      widget.onSelectionChanged(_selection);
    });
  }

  void _setSocialMedia(int index, bool value) {
    final next = List<bool>.from(_selection.socialMediaItems);
    if (index < 0 || index >= next.length) return;
    next[index] = value;
    setState(() {
      _selection = _selection.copyWith(socialMediaItems: next);
      widget.onSelectionChanged(_selection);
    });
  }

  void _setNote(int index, bool value) {
    final next = List<bool>.from(_selection.noteItems);
    if (index < 0 || index >= next.length) return;
    next[index] = value;
    setState(() {
      _selection = _selection.copyWith(noteItems: next);
      widget.onSelectionChanged(_selection);
    });
  }

  String _organizationSubtitle(Organization o) {
    return [
      o.name ?? '',
      o.jobTitle ?? '',
    ].where((s) => s.trim().isNotEmpty).join(' • ');
  }

  String _addressSubtitle(Address a) {
    final f = (a.formatted ?? '').trim();
    if (f.isNotEmpty) return f;
    return [
      a.street,
      a.city,
      a.state,
      a.postalCode,
      a.country,
    ].where((s) => (s ?? '').trim().isNotEmpty).join(', ');
  }

  String? _phoneLabelSubtitle(Phone p, AppLocalizations loc) {
    final custom = p.label.customLabel?.trim();
    if (custom != null && custom.isNotEmpty) return custom;
    switch (p.label.label) {
      case PhoneLabel.mobile:
        return loc.phoneLabelMobile;
      case PhoneLabel.work:
        return loc.phoneLabelWork;
      case PhoneLabel.home:
        return loc.phoneLabelHome;
      case PhoneLabel.main:
        return loc.phoneLabelMain;
      case PhoneLabel.other:
        return loc.phoneLabelOther;
      case PhoneLabel.custom:
        return loc.phoneLabelCustom;
      default:
        return null;
    }
  }

  String? _emailLabelSubtitle(Email e, AppLocalizations loc) {
    final custom = e.label.customLabel?.trim();
    if (custom != null && custom.isNotEmpty) return custom;
    switch (e.label.label) {
      case EmailLabel.work:
        return loc.emailLabelWork;
      case EmailLabel.home:
        return loc.emailLabelHome;
      case EmailLabel.other:
        return loc.emailLabelOther;
      case EmailLabel.custom:
        return loc.emailLabelCustom;
      default:
        return null;
    }
  }

  String _socialSubtitle(SocialMedia s, AppLocalizations loc) {
    final custom = s.label.customLabel?.trim();
    if (custom != null && custom.isNotEmpty) return custom;
    switch (s.label.label) {
      case SocialMediaLabel.other:
        return loc.socialLabelOther;
      case SocialMediaLabel.custom:
        return loc.socialLabelCustom;
      default:
        return s.label.label.name;
    }
  }

  Widget _buildToggleGroup(
    BuildContext context, {
    String? title,
    required List<Widget> tiles,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
            child: FormSectionTitle(title: title),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(16, title == null ? 8 : 0, 16, 0),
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
                for (var i = 0; i < tiles.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      thickness: 1,
                      indent: 16,
                      endIndent: 16,
                      color: colorScheme.outlineVariant.withValues(alpha: 0.35),
                    ),
                  tiles[i],
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSwitchTile(
    BuildContext context, {
    required String title,
    String? subtitle,
    required bool value,
    required ValueChanged<bool>? onChanged,
    int maxLines = 1,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final active = value && onChanged != null;
    final titleColor = active
        ? colorScheme.onSurface
        : colorScheme.onSurface.withValues(alpha: 0.5);
    final subtitleColor = active
        ? colorScheme.onSurfaceVariant
        : colorScheme.onSurfaceVariant.withValues(alpha: 0.55);

    return SwitchListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      title: Text(
        title,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: titleColor,
          fontWeight: active ? FontWeight.w500 : FontWeight.w400,
        ),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: subtitleColor),
            )
          : null,
      value: value,
      onChanged: onChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final contact = widget.contact;
    final children = <Widget>[];

    if (contact.name != null) {
      final nameTiles = <Widget>[
        _buildSwitchTile(
          context,
          title: loc.fieldName,
          subtitle: contact.displayName ?? '',
          value: _selection.name,
          onChanged: _setName,
        ),
      ];
      final nick = (contact.name!.nickname ?? '').trim();
      if (nick.isNotEmpty) {
        nameTiles.add(
          _buildSwitchTile(
            context,
            title: loc.nickname,
            subtitle: nick,
            value: _selection.nickname,
            onChanged: _selection.name ? _setNickname : null,
          ),
        );
      }
      children.add(_buildToggleGroup(context, tiles: nameTiles));
    }

    if (contact.phones.isNotEmpty) {
      final tiles = <Widget>[];
      for (var i = 0; i < contact.phones.length; i++) {
        final p = contact.phones[i];
        final on = i < _selection.phoneItems.length
            ? _selection.phoneItems[i]
            : false;
        tiles.add(
          _buildSwitchTile(
            context,
            title: p.number.trim().isEmpty ? '—' : p.number.trim(),
            subtitle: _phoneLabelSubtitle(p, loc),
            value: on,
            onChanged: (v) => _setPhone(i, v),
          ),
        );
      }
      children.add(
        _buildToggleGroup(context, title: loc.fieldPhones, tiles: tiles),
      );
    }

    if (contact.emails.isNotEmpty) {
      final tiles = <Widget>[];
      for (var i = 0; i < contact.emails.length; i++) {
        final e = contact.emails[i];
        final on = i < _selection.emailItems.length
            ? _selection.emailItems[i]
            : false;
        tiles.add(
          _buildSwitchTile(
            context,
            title: e.address.trim().isEmpty ? '—' : e.address.trim(),
            subtitle: _emailLabelSubtitle(e, loc),
            value: on,
            onChanged: (v) => _setEmail(i, v),
          ),
        );
      }
      children.add(
        _buildToggleGroup(context, title: loc.fieldEmails, tiles: tiles),
      );
    }

    if (contact.organizations.isNotEmpty) {
      final tiles = <Widget>[];
      for (var i = 0; i < contact.organizations.length; i++) {
        final o = contact.organizations[i];
        final on = i < _selection.organizationItems.length
            ? _selection.organizationItems[i]
            : false;
        final text = _organizationSubtitle(o);
        tiles.add(
          _buildSwitchTile(
            context,
            title: text.isEmpty ? '—' : text,
            value: on,
            onChanged: (v) => _setOrganization(i, v),
          ),
        );
      }
      children.add(
        _buildToggleGroup(context, title: loc.fieldOrganization, tiles: tiles),
      );
    }

    if (contact.addresses.isNotEmpty) {
      final tiles = <Widget>[];
      for (var i = 0; i < contact.addresses.length; i++) {
        final a = contact.addresses[i];
        final on = i < _selection.addressItems.length
            ? _selection.addressItems[i]
            : false;
        final sub = _addressSubtitle(a);
        tiles.add(
          _buildSwitchTile(
            context,
            title: sub.isEmpty ? '—' : sub,
            value: on,
            onChanged: (v) => _setAddress(i, v),
            maxLines: 2,
          ),
        );
      }
      children.add(
        _buildToggleGroup(context, title: loc.fieldAddresses, tiles: tiles),
      );
    }

    if (contact.websites.isNotEmpty) {
      final tiles = <Widget>[];
      for (var i = 0; i < contact.websites.length; i++) {
        final w = contact.websites[i];
        final on = i < _selection.websiteItems.length
            ? _selection.websiteItems[i]
            : false;
        tiles.add(
          _buildSwitchTile(
            context,
            title: w.url.trim().isEmpty ? '—' : w.url.trim(),
            value: on,
            onChanged: (v) => _setWebsite(i, v),
          ),
        );
      }
      children.add(
        _buildToggleGroup(context, title: loc.fieldWebsites, tiles: tiles),
      );
    }

    if (contact.socialMedias.isNotEmpty) {
      final tiles = <Widget>[];
      for (var i = 0; i < contact.socialMedias.length; i++) {
        final s = contact.socialMedias[i];
        final on = i < _selection.socialMediaItems.length
            ? _selection.socialMediaItems[i]
            : false;
        tiles.add(
          _buildSwitchTile(
            context,
            title: s.username.trim().isEmpty ? '—' : s.username.trim(),
            subtitle: _socialSubtitle(s, loc),
            value: on,
            onChanged: (v) => _setSocialMedia(i, v),
          ),
        );
      }
      children.add(
        _buildToggleGroup(context, title: loc.fieldSocialMedia, tiles: tiles),
      );
    }

    if (contact.notes.isNotEmpty) {
      final tiles = <Widget>[];
      for (var i = 0; i < contact.notes.length; i++) {
        final n = contact.notes[i];
        final on = i < _selection.noteItems.length
            ? _selection.noteItems[i]
            : false;
        final preview = n.note.trim();
        tiles.add(
          _buildSwitchTile(
            context,
            title: preview.isEmpty
                ? '—'
                : (preview.length > 80
                      ? '${preview.substring(0, 80)}…'
                      : preview),
            value: on,
            onChanged: (v) => _setNote(i, v),
            maxLines: 2,
          ),
        );
      }
      children.add(
        _buildToggleGroup(context, title: loc.fieldNotes, tiles: tiles),
      );
    }

    if (widget.onPrimary != null) {
      children.add(const SizedBox(height: 24));
      children.add(
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: FilledButton(
            onPressed: widget.onPrimary,
            style: FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, 48),
            ),
            child: Text(widget.primaryButtonLabel),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: children,
    );
  }
}
