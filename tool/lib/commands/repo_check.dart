// Copyright (c) 2020, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:async';
import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:path/path.dart' as path;

import '../model.dart';

class RepoCheckCommand extends Command {
  @override
  String get name => 'repo-check';

  @override
  String get description => 'Validate properties of the repo source code.';

  @override
  Future run() async {
    final repo = DevToolsRepo.getInstance();
    print('DevTools repo at ${repo.repoPath}.');

    final checks = <Check>[DevToolsVersionCheck(), GoldenMatcherCheck()];

    print('\nPerforming checks...');

    int failureCount = 0;

    for (final check in checks) {
      print('\nchecking ${check.name}:');

      try {
        await check.performCheck(repo);

        print('  check successful');
      } catch (e) {
        failureCount++;

        print('  failed: $e');
      }
    }

    return failureCount == 0 ? 0 : 1;
  }
}

abstract class Check {
  String get name;

  // Throw if the check fails.
  Future<void> performCheck(DevToolsRepo repo);
}

class DevToolsVersionCheck extends Check {
  @override
  String get name => 'devtools version';

  @override
  Future<void> performCheck(DevToolsRepo repo) {
    // TODO(devoncarew): Update this to use a package to parse the pubspec file;
    //                   https://pub.dev/packages/pubspec.
    final pubspecContents = repo.readFile(
      Uri.parse('packages/devtools_app/pubspec.yaml'),
    );
    final versionString = pubspecContents
        .split('\n')
        .firstWhere((line) => line.startsWith('version:'));
    final pubspecVersion = versionString.substring('version:'.length).trim();

    final dartFileContents = repo.readFile(
      Uri.parse('packages/devtools_app/lib/devtools.dart'),
    );

    final regexp = RegExp(r"version = '(\S+)';");
    final match = regexp.firstMatch(dartFileContents);
    if (match == null) {
      throw 'Unable to parse the DevTools version from '
          'packages/devtools_app/lib/devtools.dart';
    }
    final dartVersion = match.group(1);

    if (pubspecVersion != dartVersion) {
      throw 'App version $dartVersion != pubspec version $pubspecVersion; '
          'these need to be kept in sync.';
    }

    print('  version $pubspecVersion');

    return Future.value();
  }
}

/// Verifies that tests use `matchesDevToolsGolden` instead of calling
/// `matchesGoldenFile` directly.
///
/// `matchesDevToolsGolden` only compares goldens on the platform the goldens
/// were generated on; a direct `matchesGoldenFile` call fails everywhere else.
class GoldenMatcherCheck extends Check {
  /// Files that implement `matchesDevToolsGolden` and are allowed to call
  /// `matchesGoldenFile`, relative to the repo root.
  static final allowedFiles = {
    path.join(
      'packages',
      'devtools_app',
      'test',
      'test_infra',
      'matchers',
      '_golden_matcher_io.dart',
    ),
    path.join(
      'packages',
      'devtools_app',
      'test',
      'test_infra',
      'matchers',
      '_golden_matcher_web.dart',
    ),
  };

  static final _directCall = RegExp(r'\bmatchesGoldenFile\s*\(');

  @override
  String get name => 'golden matchers';

  @override
  Future<void> performCheck(DevToolsRepo repo) {
    final violations = findViolations(repo.repoPath);
    if (violations.isNotEmpty) {
      throw 'use matchesDevToolsGolden instead of matchesGoldenFile in:\n'
          '${violations.map((v) => '    $v').join('\n')}';
    }
    return Future.value();
  }

  /// Returns `path:line` for every direct `matchesGoldenFile` call in a Dart
  /// file under `packages/` in [repoPath], other than [allowedFiles].
  List<String> findViolations(String repoPath) {
    final packagesDir = Directory(path.join(repoPath, 'packages'));
    if (!packagesDir.existsSync()) return const [];

    final violations = <String>[];
    final files =
        packagesDir
            .listSync(recursive: true, followLinks: false)
            .whereType<File>()
            .where((file) => file.path.endsWith('.dart'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    for (final file in files) {
      final relativePath = path.relative(file.path, from: repoPath);
      if (allowedFiles.contains(relativePath) ||
          path.split(relativePath).any((part) => part.startsWith('.'))) {
        continue;
      }
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        // Ignore comments, whole-line or trailing.
        final code = lines[i].split('//').first;
        if (_directCall.hasMatch(code)) {
          violations.add('$relativePath:${i + 1}');
        }
      }
    }
    return violations;
  }
}
