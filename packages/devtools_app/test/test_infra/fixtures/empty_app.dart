// Copyright (c) 2019, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

// ignore_for_file: avoid_print

import 'dart:async';

void main() {
  print('starting empty app');

  // Don't exit until it's indicated we should by the controller.
  Timer(const Duration(days: 1), () {});
}
