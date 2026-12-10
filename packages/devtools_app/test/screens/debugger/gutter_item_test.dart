// Copyright 2026 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file or at https://developers.google.com/open-source/licenses/bsd.

import 'package:devtools_app/src/screens/debugger/breakpoints.dart';
import 'package:devtools_app/src/screens/debugger/codeview.dart';
import 'package:devtools_app_shared/ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pumpGutterItem(
    WidgetTester tester, {
    required bool isDarkTheme,
    bool isBreakpoint = false,
    bool isExecutable = false,
    bool isPausedHere = false,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: themeFor(
          isDarkTheme: isDarkTheme,
          ideTheme: IdeTheme(),
          theme: ThemeData(
            useMaterial3: true,
            colorScheme: isDarkTheme ? darkColorScheme : lightColorScheme,
          ),
        ),
        home: Material(
          child: GutterItem(
            lineNumber: 1,
            isBreakpoint: isBreakpoint,
            isExecutable: isExecutable,
            isPausedHere: isPausedHere,
            onPressed: () {},
            allowInteraction: true,
            coverageHit: null,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  ThemeData themeOf(WidgetTester tester) =>
      Theme.of(tester.element(find.byType(GutterItem)));

  AnimatedContainer dot(WidgetTester tester) =>
      tester.widget<AnimatedContainer>(find.byType(AnimatedContainer));

  Color? dotColor(WidgetTester tester) =>
      (dot(tester).decoration! as BoxDecoration).color;

  BoxConstraints dotConstraints(double diameter) =>
      BoxConstraints.tightFor(width: diameter, height: diameter);

  for (final isDarkTheme in [false, true]) {
    final themeName = isDarkTheme ? 'dark' : 'light';

    group('GutterItem ($themeName theme)', () {
      testWidgets('draws breakpoint dot with error color and diameter', (
        WidgetTester tester,
      ) async {
        await pumpGutterItem(
          tester,
          isDarkTheme: isDarkTheme,
          isBreakpoint: true,
          isExecutable: true,
        );

        expect(dot(tester).constraints, dotConstraints(breakpointDiameter));
        expect(dotColor(tester), themeOf(tester).colorScheme.error);
      });

      testWidgets('draws executable line dot with subtle color and size', (
        WidgetTester tester,
      ) async {
        await pumpGutterItem(
          tester,
          isDarkTheme: isDarkTheme,
          isExecutable: true,
        );

        expect(dot(tester).constraints, dotConstraints(executableLineRadius));
        expect(dotColor(tester), themeOf(tester).unselectedWidgetColor);
      });

      testWidgets('paused arrow keeps primary color on a breakpoint line', (
        WidgetTester tester,
      ) async {
        await pumpGutterItem(
          tester,
          isDarkTheme: isDarkTheme,
          isBreakpoint: true,
          isExecutable: true,
          isPausedHere: true,
        );

        expect(
          tester.widget<Icon>(find.byIcon(Icons.label)).color,
          themeOf(tester).colorScheme.primary,
        );
        expect(dotColor(tester), themeOf(tester).colorScheme.error);
      });
    });
  }
}
