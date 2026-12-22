// Copyright (c) 2023, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stager/stager.dart';

extension StagerTestExtensions on WidgetTester {
  Future<void> pumpScene(Scene scene) async {
    await pumpWidget(
      Builder(builder: (BuildContext context) => scene.build(context)),
    );
  }

  Future<void> pumpSceneAsync(Scene scene) async {
    await runAsync(() async {
      await pumpWidget(
        Builder(builder: (BuildContext context) => scene.build(context)),
      );
    });
  }
}
