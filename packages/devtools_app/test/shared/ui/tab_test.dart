// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:devtools_app/src/shared/ui/tab.dart';
import 'package:devtools_test/helpers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('AnalyticsTabbedView', () {
    Widget buildTabbedView() {
      return wrapSimple(
        AnalyticsTabbedView(
          gaScreen: 'test',
          sendAnalytics: false,
          tabs: [
            (
              tab: DevToolsTab.create(tabName: 'Tab A', gaPrefix: 'test'),
              tabView: const Text('View A'),
            ),
            (
              tab: DevToolsTab.create(tabName: 'Tab B', gaPrefix: 'test'),
              tabView: const Text('View B'),
            ),
          ],
        ),
      );
    }

    void disableAnimations(WidgetTester tester) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
    }

    testWidgets('animates tab changes by default', (tester) async {
      await tester.pumpWidget(buildTabbedView());
      expect(find.text('View A'), findsOneWidget);

      await tester.tap(find.text('Tab B'));
      await tester.pump();
      // The animation has started, so the first view is still showing.
      expect(find.text('View A'), findsOneWidget);

      await tester.pumpAndSettle();
      expect(find.text('View A'), findsNothing);
      expect(find.text('View B'), findsOneWidget);
    });

    testWidgets('changes tabs without an animation when animations are '
        'disabled', (tester) async {
      disableAnimations(tester);
      await tester.pumpWidget(buildTabbedView());
      expect(find.text('View A'), findsOneWidget);

      await tester.tap(find.text('Tab B'));
      await tester.pump();
      expect(find.text('View A'), findsNothing);
      expect(find.text('View B'), findsOneWidget);
    });

    testWidgets('keeps the selected tab when animations are disabled while '
        'it is shown', (tester) async {
      await tester.pumpWidget(buildTabbedView());
      await tester.tap(find.text('Tab B'));
      await tester.pumpAndSettle();
      expect(find.text('View B'), findsOneWidget);

      disableAnimations(tester);
      await tester.pump();
      expect(find.text('View B'), findsOneWidget);

      await tester.tap(find.text('Tab A'));
      await tester.pump();
      expect(find.text('View A'), findsOneWidget);
      expect(find.text('View B'), findsNothing);
    });
  });
}
