// Copyright (c) 2023, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

// ignore_for_file: avoid_print

bool debugTestScript = false;

void debugLog(String message) {
  if (debugTestScript) {
    print('${DateTime.now()}: $message');
  }
}
