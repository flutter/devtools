// Copyright (c) 2019, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:devtools_app/src/screens/memory/panes/control/widgets/settings_dialog.dart';
import 'package:devtools_app/src/shared/globals.dart';
import 'package:devtools_app/src/shared/ui/common_widgets.dart';
import 'package:devtools_app_shared/src/ui/dialogs.dart';
import 'package:devtools_test/helpers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../test_infra/matchers/matchers.dart';
import '../../../test_infra/scenes/memory/default.dart';

void main() {
  late MemoryDefaultScene scene;

  // Set a wide enough screen width that we do not run into overflow.
  const windowSize = Size(2225.0, 1000.0);

  setUp(() async {
    scene = MemoryDefaultScene();
    await scene.setUp();
  });

  tearDown(() {
    scene.tearDown();
  });

  testWidgetsWithWindowSize('settings update preferences', windowSize, (
    WidgetTester tester,
  ) async {
    await scene.pump(tester);

    // Open the dialog.
    await tester.tap(find.byType(SettingsOutlinedButton));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MemorySettingsDialog),
      matchesDevToolsGolden(
        '../../../test_infra/goldens/settings_dialog_default.png',
      ),
    );

    // Modify settings and check the changes are reflected in the controller.
    expect(preferences.memory.androidCollectionEnabled.value, isFalse);
    await tester.tap(
      find.byKey(MemorySettingDialogKeys.showAndroidChartCheckBox),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MemorySettingsDialog),
      matchesDevToolsGolden(
        '../../../test_infra/goldens/settings_dialog_modified.png',
      ),
    );
    expect(preferences.memory.androidCollectionEnabled.value, isTrue);

    // Reopen the dialog and check the settings are not changed.
    await tester.tap(find.byType(DialogCloseButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SettingsOutlinedButton));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MemorySettingsDialog),
      matchesDevToolsGolden(
        '../../../test_infra/goldens/settings_dialog_modified.png',
      ),
    );
  });
}
