// Bumps the version in pubspec.yaml and dates the changelog.
//
//   dart run tool/bump_version.dart patch|minor|major|<x.y.z[-pre]>
//
// The build number always goes up by one. The [Unreleased] notes in
// CHANGELOG.md move under a heading for the new version, dated today.

import 'dart:io';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('Usage: dart run tool/bump_version.dart patch|minor|major|<x.y.z[-pre]>');
    exit(64);
  }
  final pubspec = File('pubspec.yaml');
  final text = pubspec.readAsStringSync();
  final match = RegExp(
    r'^version:\s*(\d+)\.(\d+)\.(\d+)(-[0-9A-Za-z.-]+)?\+(\d+)\s*$',
    multiLine: true,
  ).firstMatch(text);
  if (match == null) {
    stderr.writeln('pubspec.yaml has no version of the form x.y.z+n');
    exit(65);
  }
  var major = int.parse(match[1]!);
  var minor = int.parse(match[2]!);
  var patch = int.parse(match[3]!);
  final build = int.parse(match[5]!) + 1;
  String name;
  switch (args.single) {
    case 'major':
      major++;
      minor = 0;
      patch = 0;
      name = '$major.$minor.$patch';
    case 'minor':
      minor++;
      patch = 0;
      name = '$major.$minor.$patch';
    case 'patch':
      patch++;
      name = '$major.$minor.$patch';
    default:
      if (!RegExp(r'^\d+\.\d+\.\d+(-[0-9A-Za-z.-]+)?$').hasMatch(args.single)) {
        stderr.writeln('Not a version: ${args.single}');
        exit(64);
      }
      name = args.single;
  }
  pubspec.writeAsStringSync(text.replaceFirst(match[0]!, 'version: $name+$build'));

  final changelog = File('CHANGELOG.md');
  if (changelog.existsSync()) {
    final now = DateTime.now();
    final date = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    var log = changelog.readAsStringSync();
    log = log.replaceFirst('## [Unreleased]\n', '## [Unreleased]\n\n## [$name] - $date\n');
    final repo = 'https://github.com/lobojoel2003/Stumpbook';
    final previous = RegExp(
      r'^\[Unreleased\]: .*/compare/(v[^.]+\.[^.]+\.[^.]+?)\.\.\.HEAD$',
      multiLine: true,
    ).firstMatch(log);
    if (previous != null) {
      log = log.replaceFirst(
        previous[0]!,
        '[Unreleased]: $repo/compare/v$name...HEAD\n[$name]: $repo/compare/${previous[1]}...v$name',
      );
    }
    changelog.writeAsStringSync(log);
  }
  stdout.writeln('Version $name+$build. Next: review CHANGELOG.md, commit, then tag v$name.');
}
