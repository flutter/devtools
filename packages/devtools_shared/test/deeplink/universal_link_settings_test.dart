// Copyright (c) 2025, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:devtools_shared/src/deeplink/universal_link_settings.dart';
import 'package:test/test.dart';

void main() {
  group('UniversalLinkSettings', () {
    test('parses json correctly', () {
      const json = '''
{
  "bundleIdentifier": "com.example.app",
  "teamIdentifier": "TEAMID",
  "associatedDomains": ["applinks:example.com"]
}
''';
      final settings = UniversalLinkSettings.fromJson(json);
      expect(settings.bundleIdentifier, 'com.example.app');
      expect(settings.teamIdentifier, 'TEAMID');
      expect(settings.associatedDomains, ['applinks:example.com']);
    });

    test('handles null bundleIdentifier', () {
      const json = '''
{
  "teamIdentifier": "TEAMID",
  "associatedDomains": ["applinks:example.com"]
}
''';
      final settings = UniversalLinkSettings.fromJson(json);
      expect(settings.bundleIdentifier, isEmpty);
      expect(settings.teamIdentifier, 'TEAMID');
      expect(settings.associatedDomains, ['applinks:example.com']);
    });

    test('handles null teamIdentifier', () {
      const json = '''
{
  "bundleIdentifier": "com.example.app",
  "associatedDomains": ["applinks:example.com"]
}
''';
      final settings = UniversalLinkSettings.fromJson(json);
      expect(settings.bundleIdentifier, 'com.example.app');
      expect(settings.teamIdentifier, isEmpty);
      expect(settings.associatedDomains, ['applinks:example.com']);
      expect(settings.error, isNull);
    });

    test('parses error json correctly', () {
      const json = '{"error": "Failed to load iOS settings"}';
      final settings = UniversalLinkSettings.fromErrorJson(json);
      expect(settings.bundleIdentifier, isEmpty);
      expect(settings.teamIdentifier, isEmpty);
      expect(settings.associatedDomains, isEmpty);
      expect(settings.error, 'Failed to load iOS settings');
    });

    test('creates error settings correctly', () {
      final settings = UniversalLinkSettings.error('Some error');
      expect(settings.bundleIdentifier, isEmpty);
      expect(settings.teamIdentifier, isEmpty);
      expect(settings.associatedDomains, isEmpty);
      expect(settings.error, 'Some error');
    });
  });
}
