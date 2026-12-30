// Copyright (c) 2020, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:devtools_app/devtools_app.dart';
import 'package:devtools_app/src/shared/primitives/query_parameters.dart';
import 'package:devtools_app_shared/ui.dart';
import 'package:devtools_app_shared/utils.dart';
import 'package:devtools_test/devtools_test.dart';
import 'package:devtools_test/helpers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// TODO(kenz): add tests for other widgets in common_widgets.dart

void main() {
  setUp(() {
    setGlobal(
      DevToolsEnvironmentParameters,
      ExternalDevToolsEnvironmentParameters(),
    );
    setGlobal(PreferencesController, PreferencesController());
    setGlobal(ServiceConnectionManager, FakeServiceConnectionManager());
    setGlobal(IdeTheme, IdeTheme());
  });

  group('NotifierCheckbox', () {
    bool? findCheckboxValue() {
      final checkboxWidget =
          find.byType(Checkbox).evaluate().first.widget as Checkbox;
      return checkboxWidget.value;
    }

    testWidgets('tap checkbox', (WidgetTester tester) async {
      final notifier = ValueNotifier<bool>(false);
      await tester.pumpWidget(wrap(NotifierCheckbox(notifier: notifier)));
      final checkbox = find.byType(Checkbox);
      expect(checkbox, findsOneWidget);
      expect(notifier.value, isFalse);
      expect(findCheckboxValue(), isFalse);
      await tester.tap(checkbox);
      await tester.pump();
      expect(notifier.value, isTrue);
      expect(findCheckboxValue(), isTrue);

      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      expect(notifier.value, isFalse);
      expect(findCheckboxValue(), isFalse);
    });

    testWidgets('change notifier value', (WidgetTester tester) async {
      final notifier = ValueNotifier<bool>(false);
      await tester.pumpWidget(wrap(NotifierCheckbox(notifier: notifier)));
      expect(notifier.value, isFalse);
      expect(findCheckboxValue(), isFalse);

      notifier.value = true;
      await tester.pump();
      expect(notifier.value, isTrue);
      expect(findCheckboxValue(), isTrue);

      notifier.value = false;
      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      expect(notifier.value, isFalse);
      expect(findCheckboxValue(), isFalse);
    });

    testWidgets('change notifier', (WidgetTester tester) async {
      final falseNotifier = ValueNotifier<bool>(false);
      final trueNotifier = ValueNotifier<bool>(true);
      await tester.pumpWidget(wrap(NotifierCheckbox(notifier: falseNotifier)));
      expect(findCheckboxValue(), isFalse);

      await tester.pumpWidget(wrap(NotifierCheckbox(notifier: trueNotifier)));
      expect(findCheckboxValue(), isTrue);

      await tester.pumpWidget(wrap(NotifierCheckbox(notifier: falseNotifier)));
      expect(findCheckboxValue(), isFalse);

      await tester.pumpWidget(wrap(NotifierCheckbox(notifier: trueNotifier)));
      expect(findCheckboxValue(), isTrue);

      // ensure we can modify the value of the notifier and changes are
      // reflected even though this is different than the initial notifier.
      trueNotifier.value = false;
      await tester.pump();
      expect(findCheckboxValue(), isFalse);

      trueNotifier.value = true;
      await tester.pump();
      expect(findCheckboxValue(), isTrue);
    });
  });

  group('$ExitOfflineButton', () {
    setUp(() {
      setGlobal(OfflineDataController, OfflineDataController());
    });

    tearDown(() {
      DevToolsRouterDelegate.currentPage = null;
    });

    Future<DevToolsRouterDelegate> pumpButtonInOfflineMode(
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(wrap(const ExitOfflineButton(gaScreen: 'test')));
      // Simulate entering offline mode from the CPU profiler screen.
      DevToolsRouterDelegate.currentPage = 'cpu-profiler';
      offlineDataController.startShowingOfflineData(
        offlineApp: MockConnectedApp(),
      );
      final routerDelegate =
          DevToolsRouterDelegate.of(
            tester.element(find.byType(ExitOfflineButton)),
          )..navigate(snapshotScreenId, {
            DevToolsQueryParams.offlineScreenIdKey: 'performance',
          });
      await tester.pump();
      return routerDelegate;
    }

    testWidgets('returns to the page shown before offline mode', (
      WidgetTester tester,
    ) async {
      final routerDelegate = await pumpButtonInOfflineMode(tester);

      await tester.tap(find.byType(ExitOfflineButton));
      await tester.pump();

      expect(offlineDataController.showingOfflineData.value, isFalse);
      final configuration = routerDelegate.currentConfiguration!;
      expect(configuration.page, 'cpu-profiler');
      expect(configuration.params.offlineScreenId, isNull);
    });

    testWidgets('goes to the home page when the app is disconnected', (
      WidgetTester tester,
    ) async {
      final routerDelegate = await pumpButtonInOfflineMode(tester);
      (serviceConnection.serviceManager as FakeServiceManager)
          .setConnectedState(false);

      await tester.tap(find.byType(ExitOfflineButton));
      await tester.pump();

      expect(offlineDataController.showingOfflineData.value, isFalse);
      expect(routerDelegate.currentConfiguration!.page, homeScreenId);
    });
  });
}
