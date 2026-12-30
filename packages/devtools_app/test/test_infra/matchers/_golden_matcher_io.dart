// Copyright (c) 2022, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:io' as io;

import 'package:flutter_test/flutter_test.dart';

import 'matchers.dart';

Matcher matchesDevToolsGolden(Object key) {
  if (io.Platform.isMacOS) {
    return matchesGoldenFile(key);
  }
  return const AlwaysTrueMatcher();
}
