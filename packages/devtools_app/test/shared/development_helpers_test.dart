// Copyright (c) 2023, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:devtools_app/src/shared/development_helpers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('debug flags are false', () {
    expect(debugDtdUri, isNull);
    expect(debugSendAnalytics, isFalse);
    expect(debugShowAnalyticsConsentMessage, isFalse);
    expect(debugDevToolsExtensions, isFalse);
    expect(debugSurvey, isFalse);
    expect(debugPerfettoTraceProcessing, isFalse);
    expect(debugTimers, isFalse);
  });
}
