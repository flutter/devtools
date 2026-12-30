// Copyright (c) 2023, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:devtools_app_shared/ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Finder findDebuggerButtonWithIcon(IconData icon) => find.ancestor(
  of: find.byWidgetPredicate(
    (Widget widget) => widget is MaterialIconLabel && widget.iconData == icon,
  ),
  matching: find.byType(OutlinedButton),
);

Finder findDebuggerButtonWithIconAsset(String iconName) => find.ancestor(
  of: find.byWidgetPredicate(
    (Widget widget) =>
        widget is MaterialIconLabel &&
        widget.iconAsset != null &&
        widget.iconAsset!.contains(iconName),
  ),
  matching: find.byType(OutlinedButton),
);
