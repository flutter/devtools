// Copyright (c) 2019, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:devtools_app/devtools_app.dart';
import 'package:devtools_app/src/framework/observer/disconnect_observer.dart';
import 'package:devtools_app/src/shared/framework/framework_controller.dart';
import 'package:devtools_app_shared/shared.dart';
import 'package:devtools_app_shared/ui.dart';
import 'package:devtools_app_shared/utils.dart';
import 'package:devtools_test/devtools_test.dart';
import 'package:devtools_test/helpers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../test_infra/matchers/matchers.dart';

void main() {
  group('DisconnectObserver', () {
    late FakeServiceConnectionManager fakeServiceConnectionManager;

    setUp(() {
      fakeServiceConnectionManager = FakeServiceConnectionManager();
      setGlobal(ServiceConnectionManager, fakeServiceConnectionManager);
      setGlobal(FrameworkController, FrameworkController());
      setGlobal(OfflineDataController, OfflineDataController());
      setGlobal(IdeTheme, IdeTheme());
    });

    Future<void> pumpDisconnectObserver(
      WidgetTester tester, {
      Widget child = const Placeholder(),
    }) async {
      await tester.pumpWidget(
        wrap(
          Builder(
            builder: (context) {
              return DisconnectObserver(
                routerDelegate: DevToolsRouterDelegate.of(context),
                child: child,
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    void verifyObserverState(
      WidgetTester tester, {
      required bool connected,
      required bool showingOverlay,
    }) {
      final DisconnectObserverState state = tester.state(
        find.byType(DisconnectObserver),
      );
      expect(state.currentConnectionState.connected, connected);
      expect(
        state.currentDisconnectedOverlay,
        showingOverlay ? isNotNull : isNull,
      );
      expect(
        find.text('Disconnected'),
        showingOverlay ? findsOneWidget : findsNothing,
      );
      expect(
        find.byType(ConnectToNewAppButton),
        showingOverlay && !isEmbedded() ? findsOneWidget : findsNothing,
      );
      // The Reconnect button should be shown in all modes when disconnected.
      expect(
        find.text('Reconnect'),
        showingOverlay ? findsOneWidget : findsNothing,
      );
      expect(
        find.text('Review recent data (offline)'),
        showingOverlay && offlineDataController.offlineDataJson.isNotEmpty
            ? findsOneWidget
            : findsNothing,
      );
    }

    testWidgets('initialized in a disconnected state', (
      WidgetTester tester,
    ) async {
      fakeServiceConnectionManager.serviceManager.setConnectedState(false);
      await pumpDisconnectObserver(tester);
      verifyObserverState(tester, connected: false, showingOverlay: false);
    });

    testWidgets('initialized in a connected state', (
      WidgetTester tester,
    ) async {
      await pumpDisconnectObserver(tester);
      verifyObserverState(tester, connected: true, showingOverlay: false);
    });

    testWidgets('handles connection changes', (WidgetTester tester) async {
      fakeServiceConnectionManager.serviceManager.setConnectedState(false);
      await pumpDisconnectObserver(tester);
      verifyObserverState(tester, connected: false, showingOverlay: false);

      // Establish a connection.
      fakeServiceConnectionManager.serviceManager.setConnectedState(true);
      await tester.pumpAndSettle();
      verifyObserverState(tester, connected: true, showingOverlay: false);

      // Trigger a disconnect.
      fakeServiceConnectionManager.serviceManager.setConnectedState(false);
      await tester.pumpAndSettle();
      verifyObserverState(tester, connected: false, showingOverlay: true);

      // Trigger a reconnect.
      fakeServiceConnectionManager.serviceManager.setConnectedState(true);
      await tester.pumpAndSettle();
      verifyObserverState(tester, connected: true, showingOverlay: false);
    });

    group('disconnected overlay', () {
      Future<void> showOverlayAndVerifyContents(WidgetTester tester) async {
        await pumpDisconnectObserver(tester);
        verifyObserverState(tester, connected: true, showingOverlay: false);
        fakeServiceConnectionManager.serviceManager.setConnectedState(false);
        await tester.pumpAndSettle();
        verifyObserverState(tester, connected: false, showingOverlay: true);
      }

      testWidgets('builds for embedded mode', (WidgetTester tester) async {
        setGlobal(IdeTheme, IdeTheme(embedMode: EmbedMode.embedOne));
        await showOverlayAndVerifyContents(tester);
      });

      testWidgets('builds for reviewing history', (WidgetTester tester) async {
        offlineDataController.offlineDataJson = {'foo': 'bar'};
        await showOverlayAndVerifyContents(tester);
      });

      // Regression test for https://github.com/flutter/devtools/issues/8050.
      testWidgets('hides widgets at lower z-index', (
        WidgetTester tester,
      ) async {
        await pumpDisconnectObserver(
          tester,
          child: Container(height: 100.0, width: 100.0, color: Colors.red),
        );
        verifyObserverState(tester, connected: true, showingOverlay: false);
        // At this point the red container should be visible.
        await expectLater(
          find.byType(MaterialApp),
          matchesDevToolsGolden(
            '../../test_infra/goldens/shared/disconnect_observer_connected.png',
          ),
        );

        // Trigger a disconnect.
        fakeServiceConnectionManager.serviceManager.setConnectedState(false);
        await tester.pumpAndSettle();

        verifyObserverState(tester, connected: false, showingOverlay: true);
        // Once the disconnect overlay is showing, the red container should
        // be hidden.
        await expectLater(
          find.byType(MaterialApp),
          matchesDevToolsGolden(
            '../../test_infra/goldens/shared/disconnect_observer_disconnected.png',
          ),
        );
      });
    });

    // TODO(kenz): test navigation that occurs by clicking on buttons. This will
    // require either modifying the test wrappers to take a set of routes or
    // writing an integration test for this user journey.

    group('reconnect button', () {
      testWidgets('shows Reconnect button in embedded mode', (
        WidgetTester tester,
      ) async {
        setGlobal(IdeTheme, IdeTheme(embedMode: EmbedMode.embedOne));
        await pumpDisconnectObserver(tester);
        verifyObserverState(tester, connected: true, showingOverlay: false);

        // Trigger a disconnect.
        fakeServiceConnectionManager.serviceManager.setConnectedState(false);
        await tester.pumpAndSettle();
        verifyObserverState(tester, connected: false, showingOverlay: true);

        // Verify the Reconnect button is present in embedded mode.
        expect(find.text('Reconnect'), findsOneWidget);
        // ConnectToNewAppButton should NOT be shown in embedded mode.
        expect(find.byType(ConnectToNewAppButton), findsNothing);
      });

      testWidgets('shows Reconnect button in non-embedded mode', (
        WidgetTester tester,
      ) async {
        await pumpDisconnectObserver(tester);
        verifyObserverState(tester, connected: true, showingOverlay: false);

        // Trigger a disconnect.
        fakeServiceConnectionManager.serviceManager.setConnectedState(false);
        await tester.pumpAndSettle();
        verifyObserverState(tester, connected: false, showingOverlay: true);

        // Both Reconnect and ConnectToNewAppButton should be shown.
        expect(find.text('Reconnect'), findsOneWidget);
        expect(find.byType(ConnectToNewAppButton), findsOneWidget);
      });

      testWidgets('hides overlay when reconnection succeeds', (
        WidgetTester tester,
      ) async {
        await pumpDisconnectObserver(tester);
        verifyObserverState(tester, connected: true, showingOverlay: false);

        // Trigger a disconnect.
        fakeServiceConnectionManager.serviceManager.setConnectedState(false);
        await tester.pumpAndSettle();
        verifyObserverState(tester, connected: false, showingOverlay: true);

        // Simulate a successful reconnection by setting connected state.
        fakeServiceConnectionManager.serviceManager.setConnectedState(true);
        await tester.pumpAndSettle();
        verifyObserverState(tester, connected: true, showingOverlay: false);
      });
    });
  });
}
