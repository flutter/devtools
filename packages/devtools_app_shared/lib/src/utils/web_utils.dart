// Copyright (c) 2020, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:js_interop';

import 'package:web/web.dart';

extension MessageExtension on Event {
  bool get isMessageEvent => instanceOfString('MessageEvent');
}

extension NodeListExtension on NodeList {
  external void forEach(JSFunction callback);
}
