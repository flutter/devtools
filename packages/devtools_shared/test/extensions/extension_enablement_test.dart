// Copyright (c) 2023, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:io';

import 'package:devtools_shared/devtools_extensions.dart';
import 'package:devtools_shared/devtools_extensions_io.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  group('$DevToolsOptions', () {
    late DevToolsOptions options;
    late Directory tmpDir;
    late Uri optionsUri;

    setUp(() {
      options = DevToolsOptions();
      tmpDir = Directory.current.createTempSync();
      optionsUri = Uri.file(p.join(tmpDir.path, devtoolsOptionsFileName));
    });

    tearDown(() {
      options = DevToolsOptions();
      tmpDir.deleteSync(recursive: true);
    });

    File optionsFileFromTmp() {
      final tmpFiles = tmpDir.listSync();
      expect(tmpFiles, isNotEmpty);
      final optionsFile = File.fromUri(optionsUri);
      expect(optionsFile.existsSync(), isTrue);
      return optionsFile;
    }

    test('extensionEnabledState creates options file when none exists', () {
      expect(tmpDir.listSync(), isEmpty);
      options.lookupExtensionEnabledState(
        devtoolsOptionsUri: optionsUri,
        extensionName: 'foo',
      );
      final file = optionsFileFromTmp();
      expect(file.readAsStringSync(), '''
description: This file stores settings for Dart & Flutter DevTools.
documentation: https://docs.flutter.dev/tools/devtools/extensions#configure-extension-enablement-states
extensions:
''');
    });

    test('can write to options file', () {
      options.setExtensionEnabledState(
        devtoolsOptionsUri: optionsUri,
        extensionName: 'foo',
        enable: true,
      );
      final file = optionsFileFromTmp();
      expect(file.readAsStringSync(), '''
description: This file stores settings for Dart & Flutter DevTools.
documentation: https://docs.flutter.dev/tools/devtools/extensions#configure-extension-enablement-states
extensions:
  - foo: true''');
    });

    test('can read from options file', () {
      options.setExtensionEnabledState(
        devtoolsOptionsUri: optionsUri,
        extensionName: 'foo',
        enable: true,
      );
      options.setExtensionEnabledState(
        devtoolsOptionsUri: optionsUri,
        extensionName: 'bar',
        enable: false,
      );
      final file = optionsFileFromTmp();
      expect(file.readAsStringSync(), '''
description: This file stores settings for Dart & Flutter DevTools.
documentation: https://docs.flutter.dev/tools/devtools/extensions#configure-extension-enablement-states
extensions:
  - foo: true
  - bar: false''');

      expect(
        options.lookupExtensionEnabledState(
          devtoolsOptionsUri: optionsUri,
          extensionName: 'foo',
        ),
        ExtensionEnabledState.enabled,
      );
      expect(
        options.lookupExtensionEnabledState(
          devtoolsOptionsUri: optionsUri,
          extensionName: 'bar',
        ),
        ExtensionEnabledState.disabled,
      );
      expect(
        options.lookupExtensionEnabledState(
          devtoolsOptionsUri: optionsUri,
          extensionName: 'baz',
        ),
        ExtensionEnabledState.none,
      );
    });

    test('isolates enablement state by packageName', () {
      options.setExtensionEnabledState(
        devtoolsOptionsUri: optionsUri,
        extensionName: 'provider',
        packageName: 'provider',
        enable: true,
      );

      // Legitimate provider matches
      expect(
        options.lookupExtensionEnabledState(
          devtoolsOptionsUri: optionsUri,
          extensionName: 'provider',
          packageName: 'provider',
        ),
        ExtensionEnabledState.enabled,
      );

      // Spoofed package does not inherit provider's enablement
      expect(
        options.lookupExtensionEnabledState(
          devtoolsOptionsUri: optionsUri,
          extensionName: 'provider',
          packageName: 'bad_pkg',
        ),
        ExtensionEnabledState.none,
      );

      // Custom package with custom tool name writes and reads cleanly using packageName
      options.setExtensionEnabledState(
        devtoolsOptionsUri: optionsUri,
        extensionName: 'custom_tool',
        packageName: 'custom_pkg',
        enable: true,
      );
      expect(
        options.lookupExtensionEnabledState(
          devtoolsOptionsUri: optionsUri,
          extensionName: 'custom_tool',
          packageName: 'custom_pkg',
        ),
        ExtensionEnabledState.enabled,
      );

      final file = optionsFileFromTmp();
      expect(file.readAsStringSync(), '''
description: This file stores settings for Dart & Flutter DevTools.
documentation: https://docs.flutter.dev/tools/devtools/extensions#configure-extension-enablement-states
extensions:
  - provider: true
  - custom_pkg: true''');
    });

    test(
      'returns error and does not create parent directory when parent does not '
      'exist',
      () {
        final missingParentDir = Directory(
          p.join(tmpDir.path, 'missing_parent'),
        );
        final missingOptionsUri = Uri.file(
          p.join(missingParentDir.path, devtoolsOptionsFileName),
        );
        expect(
          options.lookupExtensionEnabledState(
            devtoolsOptionsUri: missingOptionsUri,
            extensionName: 'foo',
          ),
          ExtensionEnabledState.error,
        );
        expect(
          options.setExtensionEnabledState(
            devtoolsOptionsUri: missingOptionsUri,
            extensionName: 'foo',
            enable: true,
          ),
          ExtensionEnabledState.error,
        );
        expect(missingParentDir.existsSync(), isFalse);
      },
    );

    test(
      'returns error and does not follow symlink when devtools_options.yaml is '
      'a symlink',
      () {
        final targetFile = File(p.join(tmpDir.path, 'target.yaml'))
          ..writeAsStringSync('original');
        final brokenTargetFile = File(
          p.join(tmpDir.path, 'broken_target.yaml'),
        );

        final optionsLink = Link(p.join(tmpDir.path, devtoolsOptionsFileName))
          ..createSync(targetFile.path);
        expect(
          options.lookupExtensionEnabledState(
            devtoolsOptionsUri: optionsUri,
            extensionName: 'foo',
          ),
          ExtensionEnabledState.error,
        );
        expect(
          options.setExtensionEnabledState(
            devtoolsOptionsUri: optionsUri,
            extensionName: 'foo',
            enable: true,
          ),
          ExtensionEnabledState.error,
        );
        expect(targetFile.readAsStringSync(), 'original');

        optionsLink
          ..deleteSync()
          ..createSync(brokenTargetFile.path);
        expect(
          options.lookupExtensionEnabledState(
            devtoolsOptionsUri: optionsUri,
            extensionName: 'foo',
          ),
          ExtensionEnabledState.error,
        );
        expect(
          options.setExtensionEnabledState(
            devtoolsOptionsUri: optionsUri,
            extensionName: 'foo',
            enable: true,
          ),
          ExtensionEnabledState.error,
        );
        expect(brokenTargetFile.existsSync(), isFalse);
      },
    );
  });
}
