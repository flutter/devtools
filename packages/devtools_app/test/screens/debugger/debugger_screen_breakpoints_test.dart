// Copyright (c) 2020, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:devtools_app/devtools_app.dart';
import 'package:devtools_app/src/screens/debugger/breakpoints.dart';
import 'package:devtools_app/src/screens/debugger/debugger_model.dart';
import 'package:devtools_app/src/shared/diagnostics/primitives/source_location.dart';
import 'package:devtools_app_shared/ui.dart';
import 'package:devtools_app_shared/utils.dart';
import 'package:devtools_test/devtools_test.dart';
import 'package:devtools_test/helpers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mockito/mockito.dart';
import 'package:vm_service/vm_service.dart';

void main() {
  const windowSize = Size(4000.0, 4000.0);
  final mockBreakpointManager = MockBreakpointManager();
  final fakeServiceConnection = FakeServiceConnectionManager();
  final scriptManager = MockScriptManager();
  mockConnectedApp(fakeServiceConnection.serviceManager.connectedApp!);
  setGlobal(ServiceConnectionManager, fakeServiceConnection);
  setGlobal(IdeTheme, IdeTheme());
  setGlobal(ScriptManager, scriptManager);
  setGlobal(NotificationService, NotificationService());
  setGlobal(BreakpointManager, mockBreakpointManager);
  setGlobal(
    DevToolsEnvironmentParameters,
    ExternalDevToolsEnvironmentParameters(),
  );
  setGlobal(PreferencesController, PreferencesController());
  fakeServiceConnection.consoleService.ensureServiceInitialized();
  when(
    fakeServiceConnection.errorBadgeManager.errorCountNotifier('debugger'),
  ).thenReturn(ValueNotifier<int>(0));
  final debuggerController = createMockDebuggerControllerWithDefaults();

  final breakpoints = [
    Breakpoint(
      breakpointNumber: 1,
      id: 'bp1',
      resolved: false,
      location: UnresolvedSourceLocation(
        scriptUri: 'package:test/script.dart',
        line: 10,
      ),
      enabled: true,
    ),
  ];

  final breakpointsWithLocation = [
    BreakpointAndSourcePosition.create(
      breakpoints.first,
      const SourcePosition(line: 10, column: 1),
    ),
  ];
  final codeViewController = debuggerController.codeViewController;
  when(
    mockBreakpointManager.breakpointsWithLocation,
  ).thenReturn(ValueNotifier(breakpointsWithLocation));

  when(scriptManager.sortedScripts).thenReturn(ValueNotifier([]));
  when(codeViewController.scriptLocation).thenReturn(ValueNotifier(null));
  when(codeViewController.showFileOpener).thenReturn(ValueNotifier(false));

  Future<void> pumpDebuggerScreen(
    WidgetTester tester,
    DebuggerController controller,
  ) async {
    await tester.pumpWidget(
      wrapWithControllers(const DebuggerWindows(), debugger: controller),
    );
  }

  testWidgetsWithWindowSize('Breakpoints show items', windowSize, (
    WidgetTester tester,
  ) async {
    await pumpDebuggerScreen(tester, debuggerController);

    expect(find.text('Breakpoints'), findsOneWidget);

    // test for items in the breakpoint list
    expect(
      find.byWidgetPredicate(
        (Widget widget) =>
            widget is RichText &&
            widget.text.toPlainText().contains('script.dart:10'),
      ),
      findsOneWidget,
    );
  });

  group('enabled checkbox', () {
    final breakpointCheckbox = find.descendant(
      of: find.byType(Breakpoints),
      matching: find.byType(Checkbox),
    );

    testWidgetsWithWindowSize(
      'reflects that the breakpoint is enabled',
      windowSize,
      (WidgetTester tester) async {
        await pumpDebuggerScreen(tester, debuggerController);

        expect(tester.widget<Checkbox>(breakpointCheckbox).value, isTrue);
      },
    );

    testWidgetsWithWindowSize(
      'reflects that the breakpoint is disabled',
      windowSize,
      (WidgetTester tester) async {
        final disabledBreakpoint = Breakpoint(
          breakpointNumber: 2,
          id: 'bp2',
          resolved: false,
          location: UnresolvedSourceLocation(
            scriptUri: 'package:test/script.dart',
            line: 20,
          ),
          enabled: false,
        );
        when(mockBreakpointManager.breakpointsWithLocation).thenReturn(
          ValueNotifier([
            BreakpointAndSourcePosition.create(
              disabledBreakpoint,
              const SourcePosition(line: 20, column: 1),
            ),
          ]),
        );
        addTearDown(
          () => when(
            mockBreakpointManager.breakpointsWithLocation,
          ).thenReturn(ValueNotifier(breakpointsWithLocation)),
        );

        await pumpDebuggerScreen(tester, debuggerController);

        expect(tester.widget<Checkbox>(breakpointCheckbox).value, isFalse);
      },
    );

    testWidgetsWithWindowSize(
      'disables the breakpoint when unchecked',
      windowSize,
      (WidgetTester tester) async {
        await pumpDebuggerScreen(tester, debuggerController);

        await tester.tap(breakpointCheckbox);
        await tester.pump();

        verify(
          mockBreakpointManager.setBreakpointEnabled(
            breakpoints.first,
            enabled: false,
          ),
        ).called(1);
      },
    );

    testWidgetsWithWindowSize('is hidden for Dart web apps', windowSize, (
      WidgetTester tester,
    ) async {
      final connectedApp = fakeServiceConnection.serviceManager.connectedApp!;
      mockConnectedApp(connectedApp, isWebApp: true);
      addTearDown(() => mockConnectedApp(connectedApp));

      await pumpDebuggerScreen(tester, debuggerController);

      expect(breakpointCheckbox, findsNothing);
    });
  });
}
