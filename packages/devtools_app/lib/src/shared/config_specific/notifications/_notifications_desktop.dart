// Copyright (c) 2020, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

class Notification {
  Notification(String title, {String? body}) {
    throw Exception('unsupported platform');
  }

  static Future<String> requestPermission() {
    throw Exception('unsupported platform');
  }

  void close() {
    throw Exception('unsupported platform');
  }
}
