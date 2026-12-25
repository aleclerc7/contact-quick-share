// SPDX-FileCopyrightText: © 2026 Alexandre Leclerc
//
// SPDX-License-Identifier: MPL-2.0

import 'dart:io';

final _fullVersionPattern = RegExp(
  r'^(\d+)\.(\d+)\.(\d+)(?:-[0-9A-Za-z.-]+)?\+(\d+)$',
);
final _pubspecVersionLinePattern = RegExp(
  r'^(version:\s*)(\S+)(.*)$',
  multiLine: true,
);

void main(List<String> args) {
  if (args.length != 1 || args.first == '-h' || args.first == '--help') {
    _printUsage();
    exit(args.length == 1 ? 0 : 2);
  }

  final repoRoot = File.fromUri(Platform.script).parent.parent.parent;
  final pubspecFile = File('${repoRoot.path}${Platform.pathSeparator}pubspec.yaml');
  if (!pubspecFile.existsSync()) {
    stderr.writeln('Could not locate pubspec.yaml under ${repoRoot.path}.');
    exit(1);
  }

  final text = pubspecFile.readAsStringSync();
  final match = _pubspecVersionLinePattern.firstMatch(text);
  if (match == null) {
    stderr.writeln('Could not find version: line in ${pubspecFile.path}.');
    exit(1);
  }

  final current = match.group(2)!;
  final arg = args.first.trim();

  if (arg == '--show') {
    stdout.writeln(current);
    return;
  }

  final parsed = _fullVersionPattern.firstMatch(current);
  String newVersion;

  if (parsed != null && const {'patch', 'minor', 'major', 'build'}.contains(arg)) {
    var major = int.parse(parsed.group(1)!);
    var minor = int.parse(parsed.group(2)!);
    var patch = int.parse(parsed.group(3)!);
    final build = int.parse(parsed.group(4)!) + 1;
    switch (arg) {
      case 'major':
        major += 1;
        minor = 0;
        patch = 0;
      case 'minor':
        minor += 1;
        patch = 0;
      case 'patch':
        patch += 1;
      case 'build':
        break;
    }
    newVersion = '$major.$minor.$patch+$build';
  } else if (_fullVersionPattern.hasMatch(arg)) {
    newVersion = arg;
  } else {
    stderr.writeln(
      'Invalid argument "$arg". Expected patch, minor, major, build, --show, '
      'or MAJOR.MINOR.PATCH+BUILD (e.g. 1.2.0+6).',
    );
    exit(2);
  }

  final updated = text.replaceFirstMapped(
    _pubspecVersionLinePattern,
    (m) => '${m.group(1)}$newVersion${m.group(3)}',
  );
  pubspecFile.writeAsStringSync(updated);
  stdout.writeln('Updated pubspec.yaml: $current -> $newVersion');
  stdout.writeln('Next: update CHANGELOG.md and docs/release_notes.txt, then commit & push.');
}

void _printUsage() {
  stdout.writeln('''
Usage:
  dart run tool/release/bump_version.dart --show
  dart run tool/release/bump_version.dart patch    # 1.1.0+5 -> 1.1.1+6
  dart run tool/release/bump_version.dart minor    # 1.1.0+5 -> 1.2.0+6
  dart run tool/release/bump_version.dart major    # 1.1.0+5 -> 2.0.0+6
  dart run tool/release/bump_version.dart build    # 1.1.0+5 -> 1.1.0+6
  dart run tool/release/bump_version.dart <X.Y.Z+B>
''');
}
