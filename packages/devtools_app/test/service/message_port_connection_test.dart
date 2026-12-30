// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:async';

import 'package:devtools_app/src/service/message_port_connection.dart';
import 'package:devtools_shared/devtools_shared.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('isMessagePortUri', () {
    test('accepts messageport URIs', () {
      expect(isMessagePortUri(Uri.parse('messageport:*')), isTrue);
      expect(
        isMessagePortUri(Uri.parse('messageport:https://example.com')),
        isTrue,
      );
      expect(isMessagePortUri(Uri.parse('MessagePort:*')), isTrue);
    });

    test('rejects other URIs', () {
      expect(isMessagePortUri(Uri.parse('ws://127.0.0.1:8181/ws')), isFalse);
      expect(isMessagePortUri(Uri.parse('http://127.0.0.1:8181/')), isFalse);
      expect(isMessagePortUri(Uri.parse('sse://127.0.0.1:8181/')), isFalse);
      expect(isMessagePortUri(Uri.parse('messageport')), isFalse);
    });

    test(
      'parseMessagePortUri preserves target origin and rejects other URIs',
      () {
        for (final targetOrigin in ['https://example.com', '*']) {
          expect(normalizeVmServiceUri('messageport:$targetOrigin'), isNull);
          final uri = parseMessagePortUri('  messageport:$targetOrigin#/vm  ')!;
          expect(isMessagePortUri(uri), isTrue);
          expect(uri.path, targetOrigin);
          expect(uri.toString(), 'messageport:$targetOrigin');
        }
        expect(parseMessagePortUri('messageport:'), isNull);
        expect(parseMessagePortUri('ws://127.0.0.1:8181/ws'), isNull);
      },
    );
  });

  test('connectWithMessagePort is not supported outside the web', () {
    expect(
      () => connectWithMessagePort(
        uri: Uri.parse('messageport:*'),
        finishedCompleter: Completer<void>(),
      ),
      throwsUnsupportedError,
    );
  }, testOn: 'vm');
}
