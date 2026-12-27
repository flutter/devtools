// Copyright (c) 2023, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

// ignore_for_file: unused-code, platform specific imports.

import 'dart:js_interop';

import 'package:web/web.dart';

import 'post_message.dart';

Stream<PostMessageEvent> get onPostMessage {
  return window.onMessage.map(
    (message) => PostMessageEvent(data: message.data.dartify()),
  );
}

void postMessage(Object? message, String targetOrigin) =>
    window.parent?.postMessage(message.jsify(), targetOrigin.toJS);
