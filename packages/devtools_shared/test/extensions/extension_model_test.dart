// Copyright (c) 2023, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:devtools_shared/devtools_extensions.dart';
import 'package:test/test.dart';

void main() {
  group('$DevToolsExtensionConfig', () {
    test('parses with a String materialIconCodePoint field', () {
      final config = DevToolsExtensionConfig.parse({
        'name': 'foo',
        'packageName': 'foo',
        'issueTracker': 'www.google.com',
        'version': '1.0.0',
        'materialIconCodePoint': '0xf012',
        // requiresConnection field can be omitted because it is optional.
        'extensionAssetsPath': '/absolute/path/to/foo/extension',
        'devtoolsOptionsUri': 'file:///path/to/package/devtools_options.yaml',
        'isPubliclyHosted': 'false',
        'detectedFromStaticContext': 'false',
      });

      expect(config.name, 'foo');
      expect(config.packageName, 'foo');
      expect(config.extensionAssetsPath, '/absolute/path/to/foo/extension');
      expect(config.issueTrackerLink, 'www.google.com');
      expect(config.version, '1.0.0');
      expect(config.materialIconCodePoint, 0xf012);
      expect(config.requiresConnection, true);
    });

    test('parses with an int materialIconCodePoint field', () {
      final config = DevToolsExtensionConfig.parse({
        'name': 'foo',
        'packageName': 'foo',
        'issueTracker': 'www.google.com',
        'version': '1.0.0',
        'materialIconCodePoint': 0xf012,
        'requiresConnection': 'true',
        'extensionAssetsPath': '/absolute/path/to/foo/extension',
        'devtoolsOptionsUri': 'file:///path/to/package/devtools_options.yaml',
        'isPubliclyHosted': 'false',
        'detectedFromStaticContext': 'false',
      });

      expect(config.name, 'foo');
      expect(config.packageName, 'foo');
      expect(config.extensionAssetsPath, '/absolute/path/to/foo/extension');
      expect(config.issueTrackerLink, 'www.google.com');
      expect(config.version, '1.0.0');
      expect(config.materialIconCodePoint, 0xf012);
      expect(config.requiresConnection, true);
    });

    test('parses with a String requiresConnection field', () {
      final config = DevToolsExtensionConfig.parse({
        'name': 'foo',
        'packageName': 'foo',
        'issueTracker': 'www.google.com',
        'version': '1.0.0',
        'materialIconCodePoint': '0xf012',
        'requiresConnection': 'false',
        'extensionAssetsPath': '/absolute/path/to/foo/extension',
        'devtoolsOptionsUri': 'file:///path/to/package/devtools_options.yaml',
        'isPubliclyHosted': 'false',
        'detectedFromStaticContext': 'false',
      });

      expect(config.name, 'foo');
      expect(config.packageName, 'foo');
      expect(config.extensionAssetsPath, '/absolute/path/to/foo/extension');
      expect(config.issueTrackerLink, 'www.google.com');
      expect(config.version, '1.0.0');
      expect(config.materialIconCodePoint, 0xf012);
      expect(config.requiresConnection, false);
    });

    test('parses with a bool requiresConnection field', () {
      final config = DevToolsExtensionConfig.parse({
        'name': 'foo',
        'packageName': 'foo',
        'issueTracker': 'www.google.com',
        'version': '1.0.0',
        'materialIconCodePoint': 0xf012,
        'requiresConnection': false,
        'extensionAssetsPath': '/absolute/path/to/foo/extension',
        'devtoolsOptionsUri': 'file:///path/to/package/devtools_options.yaml',
        'isPubliclyHosted': 'false',
        'detectedFromStaticContext': 'false',
      });

      expect(config.name, 'foo');
      expect(config.packageName, 'foo');
      expect(config.extensionAssetsPath, '/absolute/path/to/foo/extension');
      expect(config.issueTrackerLink, 'www.google.com');
      expect(config.version, '1.0.0');
      expect(config.materialIconCodePoint, 0xf012);
      expect(config.requiresConnection, false);
    });

    test('parses with a packageName field and computes identifier', () {
      final configWithMatchingPackage = DevToolsExtensionConfig.parse({
        'name': 'foo',
        'packageName': 'foo',
        'issueTracker': 'www.google.com',
        'version': '1.0.0',
        'materialIconCodePoint': 0xf012,
        'extensionAssetsPath': '/absolute/path/to/foo/extension',
        'devtoolsOptionsUri': 'file:///path/to/package/devtools_options.yaml',
        'isPubliclyHosted': 'false',
        'detectedFromStaticContext': 'false',
      });
      expect(configWithMatchingPackage.packageName, 'foo');
      expect(configWithMatchingPackage.identifier, 'foo_1.0.0');

      final configWithDistinctPackage = DevToolsExtensionConfig.parse({
        'name': 'bar',
        'packageName': 'foo',
        'issueTracker': 'www.google.com',
        'version': '1.0.0',
        'materialIconCodePoint': 0xf012,
        'extensionAssetsPath': '/absolute/path/to/foo/extension',
        'devtoolsOptionsUri': 'file:///path/to/package/devtools_options.yaml',
        'isPubliclyHosted': 'false',
        'detectedFromStaticContext': 'false',
      });
      expect(configWithDistinctPackage.packageName, 'foo');
      expect(configWithDistinctPackage.identifier, 'foo-bar_1.0.0');

      final devicePreviewConfig = DevToolsExtensionConfig.parse({
        'name': 'device_preview',
        'packageName': 'device_preview',
        'issueTracker': 'www.google.com',
        'version': '1.0.0',
        'materialIconCodePoint': 0xf012,
        'extensionAssetsPath': '/absolute/path/to/device_preview/extension',
        'devtoolsOptionsUri': 'file:///path/to/package/devtools_options.yaml',
        'isPubliclyHosted': 'false',
        'detectedFromStaticContext': 'false',
      });
      final spoofedDeviceConfig = DevToolsExtensionConfig.parse({
        'name': 'preview',
        'packageName': 'device',
        'issueTracker': 'www.google.com',
        'version': '1.0.0',
        'materialIconCodePoint': 0xf012,
        'extensionAssetsPath': '/absolute/path/to/device/extension',
        'devtoolsOptionsUri': 'file:///path/to/package/devtools_options.yaml',
        'isPubliclyHosted': 'false',
        'detectedFromStaticContext': 'false',
      });
      expect(devicePreviewConfig.identifier, 'device_preview_1.0.0');
      expect(spoofedDeviceConfig.identifier, 'device-preview_1.0.0');
      expect(
        spoofedDeviceConfig.identifier,
        isNot(equals(devicePreviewConfig.identifier)),
      );
    });

    group('parse throws when missing required field', () {
      Matcher throwsMissingRequiredFieldsError() {
        return throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'missing required fields StateError',
            startsWith('Missing required fields'),
          ),
        );
      }

      Matcher throwsMissingGeneratedKeysError() {
        return throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'Missing generated keys StateError',
            startsWith('Missing generated keys'),
          ),
        );
      }

      test('name', () {
        expect(() {
          DevToolsExtensionConfig.parse({
            'packageName': 'foo',
            'issueTracker': 'www.google.com',
            'version': '1.0.0',
            'materialIconCodePoint': 0xf012,
            'extensionAssetsPath': '/absolute/path/to/foo/extension',
            'devtoolsOptionsUri':
                'file:///path/to/package/devtools_options.yaml',
            'isPubliclyHosted': 'false',
            'detectedFromStaticContext': 'false',
          });
        }, throwsMissingRequiredFieldsError());
      });

      test('issueTracker', () {
        expect(() {
          DevToolsExtensionConfig.parse({
            'name': 'foo',
            'packageName': 'foo',
            'version': '1.0.0',
            'materialIconCodePoint': 0xf012,
            'extensionAssetsPath': '/absolute/path/to/foo/extension',
            'devtoolsOptionsUri':
                'file:///path/to/package/devtools_options.yaml',
            'isPubliclyHosted': 'false',
            'detectedFromStaticContext': 'false',
          });
        }, throwsMissingRequiredFieldsError());
      });

      test('version', () {
        expect(() {
          DevToolsExtensionConfig.parse({
            'name': 'foo',
            'packageName': 'foo',
            'issueTracker': 'www.google.com',
            'materialIconCodePoint': 0xf012,
            'extensionAssetsPath': '/absolute/path/to/foo/extension',
            'devtoolsOptionsUri':
                'file:///path/to/package/devtools_options.yaml',
            'isPubliclyHosted': 'false',
            'detectedFromStaticContext': 'false',
          });
        }, throwsMissingRequiredFieldsError());
      });

      test('materialIconCodePoint', () {
        expect(() {
          DevToolsExtensionConfig.parse({
            'name': 'foo',
            'packageName': 'foo',
            'issueTracker': 'www.google.com',
            'version': '1.0.0',
            'extensionAssetsPath': '/absolute/path/to/foo/extension',
            'devtoolsOptionsUri':
                'file:///path/to/package/devtools_options.yaml',
            'isPubliclyHosted': 'false',
            'detectedFromStaticContext': 'false',
          });
        }, throwsMissingRequiredFieldsError());
      });

      test('packageName', () {
        expect(() {
          DevToolsExtensionConfig.parse({
            'name': 'foo',
            'issueTracker': 'www.google.com',
            'version': '1.0.0',
            'materialIconCodePoint': 0xf012,
            'extensionAssetsPath': '/absolute/path/to/foo/extension',
            'devtoolsOptionsUri':
                'file:///path/to/package/devtools_options.yaml',
            'isPubliclyHosted': 'false',
            'detectedFromStaticContext': 'false',
          });
        }, throwsMissingGeneratedKeysError());
      });

      test('extensionAssetsPath', () {
        expect(() {
          DevToolsExtensionConfig.parse({
            'name': 'foo',
            'packageName': 'foo',
            'issueTracker': 'www.google.com',
            'version': '1.0.0',
            'materialIconCodePoint': 0xf012,
            'devtoolsOptionsUri':
                'file:///path/to/package/devtools_options.yaml',
            'isPubliclyHosted': 'false',
            'detectedFromStaticContext': 'false',
          });
        }, throwsMissingGeneratedKeysError());
      });

      test('devtoolsOptionsUri', () {
        expect(() {
          DevToolsExtensionConfig.parse({
            'name': 'foo',
            'packageName': 'foo',
            'issueTracker': 'www.google.com',
            'version': '1.0.0',
            'materialIconCodePoint': 0xf012,
            'extensionAssetsPath': '/absolute/path/to/foo/extension',
            'isPubliclyHosted': 'false',
            'detectedFromStaticContext': 'false',
          });
        }, throwsMissingGeneratedKeysError());
      });

      test('isPubliclyHosted', () {
        expect(() {
          DevToolsExtensionConfig.parse({
            'name': 'foo',
            'packageName': 'foo',
            'issueTracker': 'www.google.com',
            'version': '1.0.0',
            'materialIconCodePoint': 0xf012,
            'extensionAssetsPath': '/absolute/path/to/foo/extension',
            'devtoolsOptionsUri': 'path/to/package/devtools_options.yaml',
            'detectedFromStaticContext': 'false',
          });
        }, throwsMissingGeneratedKeysError());
      });

      test('detectedFromStaticContext', () {
        expect(() {
          DevToolsExtensionConfig.parse({
            'name': 'foo',
            'packageName': 'foo',
            'issueTracker': 'www.google.com',
            'version': '1.0.0',
            'materialIconCodePoint': 0xf012,
            'extensionAssetsPath': '/absolute/path/to/foo/extension',
            'devtoolsOptionsUri':
                'file:///path/to/package/devtools_options.yaml',
            'isPubliclyHosted': 'false',
          });
        }, throwsMissingGeneratedKeysError());
      });
    });

    test('parse throws when value has unexpected type', () {
      Matcher throwsUnexpectedValueTypesError() {
        return throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'unexpected value types StateError',
            startsWith('Unexpected value types'),
          ),
        );
      }

      expect(() {
        DevToolsExtensionConfig.parse({
          // Expects a String here.
          'name': 23,
          'packageName': 'foo',
          'issueTracker': 'www.google.com',
          'version': '1.0.0',
          'materialIconCodePoint': 0xf012,
          'extensionAssetsPath': '/absolute/path/to/foo/extension',
          'devtoolsOptionsUri': 'file:///path/to/package/devtools_options.yaml',
          'isPubliclyHosted': 'false',
          'detectedFromStaticContext': 'false',
        });
      }, throwsUnexpectedValueTypesError());

      expect(() {
        DevToolsExtensionConfig.parse({
          'name': 'foo',
          'packageName': 'foo',
          'issueTracker': 'www.google.com',
          'version': '1.0.0',
          'materialIconCodePoint': 0xf012,
          'extensionAssetsPath': '/absolute/path/to/foo/extension',
          'devtoolsOptionsUri': 'file:///path/to/package/devtools_options.yaml',
          // Expects a String here.
          'isPubliclyHosted': false,
          'detectedFromStaticContext': 'false',
        });
      }, throwsUnexpectedValueTypesError());
    });

    test('parse throws for invalid name', () {
      Matcher throwsInvalidNameError() {
        return throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'unexpected value types StateError',
            startsWith('The "name" field in the extension config.yaml should'),
          ),
        );
      }

      expect(() {
        DevToolsExtensionConfig.parse({
          'name': 'name with spaces',
          'packageName': 'foo',
          'issueTracker': 'www.google.com',
          'version': '1.0.0',
          'materialIconCodePoint': 0xf012,
          'extensionAssetsPath': '/absolute/path/to/foo/extension',
          'devtoolsOptionsUri': 'file:///path/to/package/devtools_options.yaml',
          'isPubliclyHosted': 'false',
          'detectedFromStaticContext': 'false',
        });
      }, throwsInvalidNameError());

      expect(() {
        DevToolsExtensionConfig.parse({
          'name': 'Name_With_Capital_Letters',
          'packageName': 'foo',
          'issueTracker': 'www.google.com',
          'version': '1.0.0',
          'materialIconCodePoint': 0xf012,
          'extensionAssetsPath': '/absolute/path/to/foo/extension',
          'devtoolsOptionsUri': 'file:///path/to/package/devtools_options.yaml',
          'isPubliclyHosted': 'false',
          'detectedFromStaticContext': 'false',
        });
      }, throwsInvalidNameError());

      expect(() {
        DevToolsExtensionConfig.parse({
          'name': 'name.with\'specialchars/',
          'packageName': 'foo',
          'issueTracker': 'www.google.com',
          'version': '1.0.0',
          'materialIconCodePoint': 0xf012,
          'extensionAssetsPath': '/absolute/path/to/foo/extension',
          'devtoolsOptionsUri': 'file:///path/to/package/devtools_options.yaml',
          'isPubliclyHosted': 'false',
          'detectedFromStaticContext': 'false',
        });
      }, throwsInvalidNameError());
    });

    test('parse throws for invalid version', () {
      Matcher throwsInvalidVersionError() {
        return throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'invalid version StateError',
            startsWith(
              'The "version" field in the extension config.yaml must be a '
              'valid semantic version',
            ),
          ),
        );
      }

      for (final invalidVersion in [
        'bar_2.0.0',
        '1.0.0_1',
        '1.0',
        'invalid',
        '1.0.0/../../etc',
        '1.0.0 beta',
        '',
      ]) {
        expect(
          () {
            DevToolsExtensionConfig.parse({
              'name': 'foo',
              'packageName': 'foo',
              'issueTracker': 'www.google.com',
              'version': invalidVersion,
              'materialIconCodePoint': 0xf012,
              'extensionAssetsPath': '/absolute/path/to/foo/extension',
              'devtoolsOptionsUri':
                  'file:///path/to/package/devtools_options.yaml',
              'isPubliclyHosted': 'false',
              'detectedFromStaticContext': 'false',
            });
          },
          throwsInvalidVersionError(),
          reason: 'Expected version "$invalidVersion" to be rejected',
        );
      }

      for (final validVersion in [
        '1.0.0',
        '0.0.1-dev.1',
        '2.1.0+build.42',
        '1.0.0-alpha.1+exp.sha.5114f85',
      ]) {
        final config = DevToolsExtensionConfig.parse({
          'name': 'foo',
          'packageName': 'foo',
          'issueTracker': 'www.google.com',
          'version': validVersion,
          'materialIconCodePoint': 0xf012,
          'extensionAssetsPath': '/absolute/path/to/foo/extension',
          'devtoolsOptionsUri': 'file:///path/to/package/devtools_options.yaml',
          'isPubliclyHosted': 'false',
          'detectedFromStaticContext': 'false',
        });
        expect(config.version, validVersion);
      }
    });
  });
}
