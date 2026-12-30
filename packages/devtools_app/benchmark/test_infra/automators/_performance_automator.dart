// Copyright (c) 2023, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

// ignore_for_file: invalid_use_of_visible_for_testing_member, valid use for benchmark tests.

import 'package:devtools_app/devtools_app.dart';
import 'package:devtools_test/helpers.dart';
import 'package:devtools_test/test_data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class PerformanceScreenAutomator {
  const PerformanceScreenAutomator(this.controller);

  final WidgetController controller;

  Future<void> run() async {
    logStatus('Loading offline performance data and interacting');
    await loadSampleData(controller, performanceLargeFileName);

    logStatus('Select frames with the Frame Analysis tab open');
    final frames = find.byType(FlutterFramesChartItem);
    for (var i = 0; i < 5; i++) {
      await controller.tap(frames.at(i));
      await controller.pump(shortPumpDuration);
    }

    logStatus('Open the Timeline Events tab');
    await controller.tap(find.widgetWithText(InkWell, 'Timeline Events'));
    await controller.pump(safePumpDuration);

    logStatus('Select frames with the Timeline Events tab open');
    for (var i = 5; i < 10; i++) {
      await controller.tap(frames.at(i));
      await controller.pump(shortPumpDuration);
    }

    logStatus('Scroll through the frames chart');
    await scrollToEnd<FramesChart>(controller);

    logStatus('End loading offline performance data and interacting');
  }
}
