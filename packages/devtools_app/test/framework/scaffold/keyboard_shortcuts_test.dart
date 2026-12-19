// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:devtools_app/src/framework/scaffold/scaffold.dart';
import 'package:devtools_app/src/shared/framework/screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('KeyboardShortcuts', () {
    const emptyAreaKey = Key('empty area');
    late int shortcutCount;

    Widget buildShortcuts() {
      return KeyboardShortcuts(
        keyboardShortcuts: ShortcutsConfiguration(
          shortcuts: {
            const SingleActivator(LogicalKeyboardKey.keyP, control: true):
                const _TestIntent(),
          },
          actions: {
            _TestIntent: CallbackAction<_TestIntent>(
              onInvoke: (_) => shortcutCount++,
            ),
          },
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 200, child: TextField()),
            SizedBox(key: emptyAreaKey, width: 200, height: 200),
          ],
        ),
      );
    }

    Future<void> pressShortcut(WidgetTester tester) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
    }

    setUp(() {
      shortcutCount = 0;
    });

    testWidgets('shortcuts work before and after a text field has focus', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(home: Material(child: buildShortcuts())),
      );
      await tester.pumpAndSettle();

      await pressShortcut(tester);
      expect(shortcutCount, 1);

      // Focus the text field. Shortcuts still work.
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      await pressShortcut(tester);
      expect(shortcutCount, 2);

      // Click outside of the text field, on an area that cannot be focused.
      // This unfocuses the text field, and shortcuts must still work.
      await tester.tap(find.byKey(emptyAreaKey));
      await tester.pumpAndSettle();
      await pressShortcut(tester);
      expect(shortcutCount, 3);
    }, variant: TargetPlatformVariant.desktop());
  });
}

class _TestIntent extends Intent {
  const _TestIntent();
}
