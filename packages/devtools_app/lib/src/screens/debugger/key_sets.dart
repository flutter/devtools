// Copyright (c) 2021, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/config_specific/host_platform/host_platform.dart';
import '../../shared/primitives/utils.dart';

final goToLineNumberKeySet = LogicalKeySet(
  HostPlatform.instance.isMacOS
      ? LogicalKeyboardKey.meta
      : LogicalKeyboardKey.control,
  LogicalKeyboardKey.keyG,
);

final goToLineNumberKeySetDescription = goToLineNumberKeySet.describeKeys(
  isMacOS: HostPlatform.instance.isMacOS,
);

final searchInFileKeySet = LogicalKeySet(
  HostPlatform.instance.isMacOS
      ? LogicalKeyboardKey.meta
      : LogicalKeyboardKey.control,
  LogicalKeyboardKey.keyF,
);

final escapeKeySet = LogicalKeySet(LogicalKeyboardKey.escape);

final openFileKeySet = LogicalKeySet(
  HostPlatform.instance.isMacOS
      ? LogicalKeyboardKey.meta
      : LogicalKeyboardKey.control,
  LogicalKeyboardKey.keyP,
);

final openFileKeySetDescription = openFileKeySet.describeKeys(
  isMacOS: HostPlatform.instance.isMacOS,
);

// These match the default debugger shortcuts in Chrome DevTools. Step over,
// step in, and step out also match VS Code.

final pauseOrResumeKeySet = LogicalKeySet(LogicalKeyboardKey.f8);

final stepOverKeySet = LogicalKeySet(LogicalKeyboardKey.f10);

final stepInKeySet = LogicalKeySet(LogicalKeyboardKey.f11);

final stepOutKeySet = LogicalKeySet(
  LogicalKeyboardKey.shift,
  LogicalKeyboardKey.f11,
);

// These match Chrome DevTools' shortcuts for moving through the call stack.

final nextStackFrameKeySet = LogicalKeySet(
  LogicalKeyboardKey.control,
  LogicalKeyboardKey.period,
);

final previousStackFrameKeySet = LogicalKeySet(
  LogicalKeyboardKey.control,
  LogicalKeyboardKey.comma,
);
