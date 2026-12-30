// Copyright 2026 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file or at https://developers.google.com/open-source/licenses/bsd.

import 'dart:io';

import 'package:devtools_tool/commands/repo_check.dart';
import 'package:path/path.dart' as path;
import 'package:test/test.dart';

void main() {
  group('GoldenMatcherCheck', () {
    late Directory repo;

    setUp(() {
      repo = Directory.systemTemp.createTempSync('repo_check_test_');
    });

    tearDown(() {
      repo.deleteSync(recursive: true);
    });

    void writeFile(String relativePath, String contents) {
      File(path.join(repo.path, relativePath))
        ..createSync(recursive: true)
        ..writeAsStringSync(contents);
    }

    test('passes when tests use matchesDevToolsGolden', () {
      writeFile(
        'packages/devtools_app/test/foo_test.dart',
        "await expectLater(finder, matchesDevToolsGolden('foo.png'));\n",
      );
      expect(GoldenMatcherCheck().findViolations(repo.path), isEmpty);
    });

    test('reports direct matchesGoldenFile calls', () {
      writeFile(
        'packages/devtools_app/test/foo_test.dart',
        "import 'x.dart';\n"
            "await expectLater(finder, matchesGoldenFile('foo.png'));\n",
      );
      expect(GoldenMatcherCheck().findViolations(repo.path), [
        path.join('packages', 'devtools_app', 'test', 'foo_test.dart:2'),
      ]);
    });

    test('allows the matchesDevToolsGolden implementation and comments', () {
      for (final allowed in GoldenMatcherCheck.allowedFiles) {
        writeFile(allowed, "return matchesGoldenFile(key);\n");
      }
      writeFile(
        'packages/devtools_app/test/foo_test.dart',
        '// Never call matchesGoldenFile(key) directly.\n'
            '/// See [matchesGoldenFile].\n'
            'final m = matchesDevToolsGolden(key); // not matchesGoldenFile(key)\n',
      );
      expect(GoldenMatcherCheck().findViolations(repo.path), isEmpty);
    });
  });
}
