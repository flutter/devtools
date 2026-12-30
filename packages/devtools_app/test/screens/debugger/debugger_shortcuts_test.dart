// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:devtools_app/devtools_app.dart';
import 'package:devtools_app/src/screens/debugger/debugger_model.dart';
import 'package:devtools_app_shared/ui.dart';
import 'package:devtools_app_shared/utils.dart';
import 'package:devtools_test/devtools_test.dart';
import 'package:devtools_test/helpers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mockito/mockito.dart';
import 'package:vm_service/vm_service.dart';

void main() {
  group('debugger keyboard shortcuts', () {
    late MockDebuggerController debuggerController;

    setUp(() {
      setGlobal(ServiceConnectionManager, FakeServiceConnectionManager());
      setGlobal(IdeTheme, IdeTheme());
      setGlobal(NotificationService, NotificationService());
      debuggerController = createMockDebuggerControllerWithDefaults();
      when(debuggerController.canStep).thenReturn(true);
      when(debuggerController.canPauseOrResume).thenReturn(true);
      when(
        debuggerController.stackFramesWithLocation,
      ).thenReturn(ValueNotifier([_frame(0)]));
      when(
        debuggerController.pauseOrResume(),
      ).thenAnswer((_) async => Success());
      when(debuggerController.stepOver()).thenAnswer((_) async => Success());
      when(debuggerController.stepIn()).thenAnswer((_) async => Success());
      when(debuggerController.stepOut()).thenAnswer((_) async => Success());
      when(
        debuggerController.selectAdjacentStackFrame(
          towardsCaller: anyNamed('towardsCaller'),
        ),
      ).thenAnswer((_) async {});
    });

    Future<void> pumpShortcuts(WidgetTester tester) async {
      await tester.pumpWidget(
        wrapWithControllers(
          Builder(
            builder: (context) {
              final config = DebuggerScreen().buildKeyboardShortcuts(context);
              return Shortcuts(
                shortcuts: config.shortcuts,
                child: Actions(
                  actions: config.actions,
                  child: const Focus(autofocus: true, child: SizedBox()),
                ),
              );
            },
          ),
          debugger: debuggerController,
        ),
      );
      await tester.pump();
    }

    Future<void> pressShifted(
      WidgetTester tester,
      LogicalKeyboardKey key,
    ) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
    }

    Future<void> pressWithControl(
      WidgetTester tester,
      LogicalKeyboardKey key,
    ) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
    }

    testWidgets('F8 pauses or resumes', (tester) async {
      await pumpShortcuts(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.f8);
      verify(debuggerController.pauseOrResume()).called(1);
    });

    testWidgets('F8 does nothing when pausing and resuming are disabled', (
      tester,
    ) async {
      when(debuggerController.canPauseOrResume).thenReturn(false);
      await pumpShortcuts(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.f8);
      verifyNever(debuggerController.pauseOrResume());
    });

    testWidgets('F10, F11 and Shift+F11 step over, in and out', (tester) async {
      await pumpShortcuts(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.f10);
      verify(debuggerController.stepOver()).called(1);

      await tester.sendKeyEvent(LogicalKeyboardKey.f11);
      verify(debuggerController.stepIn()).called(1);
      verifyNever(debuggerController.stepOut());

      await pressShifted(tester, LogicalKeyboardKey.f11);
      verify(debuggerController.stepOut()).called(1);
      verifyNever(debuggerController.stepIn());
    });

    testWidgets('step shortcuts do nothing when stepping is disabled', (
      tester,
    ) async {
      when(debuggerController.canStep).thenReturn(false);
      await pumpShortcuts(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.f10);
      await tester.sendKeyEvent(LogicalKeyboardKey.f11);
      await pressShifted(tester, LogicalKeyboardKey.f11);

      verifyNever(debuggerController.stepOver());
      verifyNever(debuggerController.stepIn());
      verifyNever(debuggerController.stepOut());
    });

    testWidgets('Control+. and Control+, move through the call stack', (
      tester,
    ) async {
      await pumpShortcuts(tester);

      await pressWithControl(tester, LogicalKeyboardKey.period);
      verify(
        debuggerController.selectAdjacentStackFrame(towardsCaller: true),
      ).called(1);

      await pressWithControl(tester, LogicalKeyboardKey.comma);
      verify(
        debuggerController.selectAdjacentStackFrame(towardsCaller: false),
      ).called(1);
    });
  });

  group('adjacentStackFrameIndex', () {
    final frames = [
      _frame(0),
      _frame(1),
      _frame(2, kind: FrameKind.kAsyncSuspensionMarker),
      _frame(3),
    ];

    test('moves towards the caller', () {
      expect(
        adjacentStackFrameIndex(frames, currentIndex: 0, towardsCaller: true),
        1,
      );
    });

    test('moves back up the call stack', () {
      expect(
        adjacentStackFrameIndex(frames, currentIndex: 1, towardsCaller: false),
        0,
      );
    });

    test('skips async suspension markers in both directions', () {
      expect(
        adjacentStackFrameIndex(frames, currentIndex: 1, towardsCaller: true),
        3,
      );
      expect(
        adjacentStackFrameIndex(frames, currentIndex: 3, towardsCaller: false),
        1,
      );
    });

    test('returns null at either end of the stack', () {
      expect(
        adjacentStackFrameIndex(frames, currentIndex: 3, towardsCaller: true),
        isNull,
      );
      expect(
        adjacentStackFrameIndex(frames, currentIndex: 0, towardsCaller: false),
        isNull,
      );
    });

    test('returns null for an empty stack or an unknown frame', () {
      expect(
        adjacentStackFrameIndex([], currentIndex: 0, towardsCaller: true),
        isNull,
      );
      expect(
        adjacentStackFrameIndex(frames, currentIndex: -1, towardsCaller: true),
        isNull,
      );
    });
  });
}

StackFrameAndSourcePosition _frame(
  int index, {
  String kind = FrameKind.kRegular,
}) => StackFrameAndSourcePosition(Frame(index: index, kind: kind));
