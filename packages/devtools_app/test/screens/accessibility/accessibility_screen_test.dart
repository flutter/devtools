// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

@TestOn('vm')
library;

import 'dart:convert';
import 'dart:ui' show SemanticsFlag;

import 'package:devtools_app/devtools_app.dart';
import 'package:devtools_app_shared/service_extensions.dart'
    show showSemanticsDebugger;
import 'package:devtools_app_shared/ui.dart';
import 'package:devtools_app_shared/utils.dart';
import 'package:devtools_test/devtools_test.dart';
import 'package:devtools_test/helpers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mockito/mockito.dart';

import '../../test_infra/utils/view_metrics_override_utils.dart';

void main() {
  late AccessibilityScreen screen;
  late AccessibilityController controller;
  late FakeViewMetricsOverrideExtension fakeExtension;
  late FakeServiceExtensionManager extensionManager;
  const windowSize = Size(1000.0, 1000.0);

  group('Accessibility Screen', () {
    Future<void> pumpAccessibilityScreen(WidgetTester tester) async {
      await tester.pumpWidget(
        wrapWithControllers(
          const AccessibilityScreenBody(),
          accessibility: controller,
        ),
      );
    }

    /// Finds [text] in the row of the text scale override, because the
    /// brightness dropdown can show the same text.
    Finder findInTextScaleRow(String text) {
      return find.descendant(
        of: find.ancestor(
          of: find.text('Text Scale'),
          matching: find.byType(Wrap),
        ),
        matching: find.text(text),
      );
    }

    /// Registers the service extension of the Screen Reader Debugger switch and
    /// sends a frame, which [FakeServiceExtensionManager] waits for before
    /// reporting any extension.
    Future<void> registerScreenReader() async {
      await extensionManager.fakeAddServiceExtension(
        showSemanticsDebugger.extension,
      );
      await extensionManager.fakeFrame();
    }

    setUp(() {
      final fakeServiceConnection = ViewMetricsOverrideServiceConnection();
      fakeExtension = fakeServiceConnection.extension;
      extensionManager =
          fakeServiceConnection.serviceManager.serviceExtensionManager;
      when(
        fakeServiceConnection.serviceManager.connectedApp!.isFlutterWebAppNow,
      ).thenReturn(false);
      when(
        fakeServiceConnection.serviceManager.connectedApp!.isProfileBuildNow,
      ).thenReturn(false);
      when(
        fakeServiceConnection.errorBadgeManager.errorCountNotifier(
          'accessibility',
        ),
      ).thenReturn(ValueNotifier<int>(0));

      setGlobal(NotificationService, NotificationService());
      setGlobal(
        DevToolsEnvironmentParameters,
        ExternalDevToolsEnvironmentParameters(),
      );
      setGlobal(PreferencesController, PreferencesController());
      setGlobal(ServiceConnectionManager, fakeServiceConnection);
      setGlobal(IdeTheme, IdeTheme());

      controller = AccessibilityController();
      screen = AccessibilityScreen();
    });

    testWidgets('builds its tab', (WidgetTester tester) async {
      await tester.pumpWidget(wrap(Builder(builder: screen.buildTab)));
      expect(find.text('Accessibility'), findsOneWidget);
    });

    testWidgetsWithWindowSize('builds split view with panes', windowSize, (
      WidgetTester tester,
    ) async {
      await pumpAccessibilityScreen(tester);
      await tester.pumpAndSettle();

      expect(find.byType(AccessibilityScreenBody), findsOneWidget);
      expect(find.byType(SplitPane), findsAtLeastNWidgets(1));

      // Semantics Tree pane should be visible
      expect(find.byType(AccessibilitySemanticsTreePane), findsOneWidget);

      // Semantics Node Details pane should be visible
      expect(find.byType(SemanticsNodeDetailsPane), findsOneWidget);

      // Overrides pane should be visible
      expect(find.byType(AccessibilityOverridesPane), findsOneWidget);
    });

    testWidgetsWithWindowSize(
      'renders all override controls in AccessibilityOverridesPane',
      windowSize,
      (WidgetTester tester) async {
        await pumpAccessibilityScreen(tester);
        await tester.pumpAndSettle();

        expect(find.text('Accessibility Overrides'), findsOneWidget);
        expect(
          find.text(
            'Simulate and test accessibility settings on the connected device in real-time.',
          ),
          findsOneWidget,
        );

        // Brightness controls
        expect(find.text('Brightness'), findsOneWidget);
        expect(
          find.text('Override the color scheme mode of the app.'),
          findsOneWidget,
        );
        expect(
          find.byType(RoundedDropDownButton<BrightnessOverride>),
          findsOneWidget,
        );

        // Text Scale controls
        expect(find.text('Text Scale'), findsOneWidget);
        expect(find.text('Scale the system font size.'), findsOneWidget);
        expect(findInTextScaleRow('System Default'), findsOneWidget);
        expect(find.byType(Slider), findsOneWidget);

        // Switches
        expect(find.text('Bold Text'), findsOneWidget);
        expect(
          find.text('Forces all text in the application to be bold.'),
          findsOneWidget,
        );
        expect(find.text('Screen Reader Debugger'), findsOneWidget);
        expect(
          find.text('Debug and test screen reader layouts.'),
          findsOneWidget,
        );
        expect(find.text('High Contrast'), findsOneWidget);
        expect(
          find.text('Increases the contrast of text and icons.'),
          findsOneWidget,
        );
        expect(find.byType(Switch), findsNWidgets(3));
      },
    );

    Finder findSwitchFor(String label) {
      return find.descendant(
        of: find.ancestor(of: find.text(label), matching: find.byType(Row)),
        matching: find.byType(Switch),
      );
    }

    testWidgetsWithWindowSize(
      'interacting with override controls updates the app and the controller',
      windowSize,
      (WidgetTester tester) async {
        await pumpAccessibilityScreen(tester);
        await fakeExtension.register();
        await registerScreenReader();
        await tester.pumpAndSettle();

        // 1. Test Brightness Dropdown
        expect(controller.brightness.value, BrightnessOverride.system);
        await tester.tap(
          find.byType(RoundedDropDownButton<BrightnessOverride>),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Light Mode').last);
        await tester.pumpAndSettle();
        expect(controller.brightness.value, BrightnessOverride.light);

        // 2. Test Bold Text Switch
        expect(controller.boldText.value, isFalse);
        final boldTextSwitch = findSwitchFor('Bold Text');
        await tester.ensureVisible(boldTextSwitch);
        await tester.pumpAndSettle();
        await tester.tap(boldTextSwitch);
        await tester.pumpAndSettle();
        expect(controller.boldText.value, isTrue);

        // 3. Test Screen Reader Debugger Switch
        expect(controller.screenReader.value, isFalse);
        final screenReaderSwitch = findSwitchFor('Screen Reader Debugger');
        await tester.ensureVisible(screenReaderSwitch);
        await tester.pumpAndSettle();
        await tester.tap(screenReaderSwitch);
        await tester.pumpAndSettle();
        expect(controller.screenReader.value, isTrue);
        expect(
          extensionManager.extensionValueOnDevice[showSemanticsDebugger
              .extension],
          isTrue,
        );

        // 4. Test High Contrast Switch
        expect(controller.highContrast.value, isFalse);
        final highContrastSwitch = findSwitchFor('High Contrast');
        await tester.ensureVisible(highContrastSwitch);
        await tester.pumpAndSettle();
        await tester.tap(highContrastSwitch);
        await tester.pumpAndSettle();
        expect(controller.highContrast.value, isTrue);

        // Brightness and the Screen Reader Debugger switch do not go through
        // ext.flutter.viewMetricsOverride.
        expect(fakeExtension.registry, {
          '0': {'boldText': true, 'highContrast': true},
        });

        // Turning a switch off lets the app use the setting of the platform.
        await tester.tap(boldTextSwitch);
        await tester.pumpAndSettle();
        expect(controller.boldText.value, isFalse);
        expect(fakeExtension.registry['0'], {'highContrast': true});
      },
    );

    testWidgetsWithWindowSize(
      'disables the overrides and explains why while the app does not support them',
      windowSize,
      (WidgetTester tester) async {
        await pumpAccessibilityScreen(tester);
        await tester.pumpAndSettle();

        final unavailableMessage = find.textContaining('unavailable');
        final allUnavailableMessage = find.textContaining(
          'Text scale, bold text, high contrast and the screen reader debugger '
          'are unavailable',
        );
        final screenReaderSwitch = findSwitchFor('Screen Reader Debugger');
        final screenReaderTop = tester.getTopLeft(screenReaderSwitch).dy;
        Color? textColor(Finder text) => tester.widget<Text>(text).style?.color;
        for (final label in ['Bold Text', 'High Contrast']) {
          expect(tester.widget<Switch>(findSwitchFor(label)).onChanged, isNull);
        }
        expect(tester.widget<Slider>(find.byType(Slider)).onChanged, isNull);
        expect(unavailableMessage, findsOneWidget);
        expect(allUnavailableMessage, findsOneWidget);
        expect(
          tester.getTopLeft(unavailableMessage).dy,
          greaterThan(tester.getBottomLeft(screenReaderSwitch).dy),
        );
        // The text of the disabled controls is dimmed. Brightness is always
        // enabled.
        final enabledColor = textColor(find.text('Brightness'));
        final textOfDisabledControls = [
          find.text('Text Scale'),
          findInTextScaleRow('System Default'),
          find.text('Bold Text'),
          find.text('High Contrast'),
        ];
        for (final text in textOfDisabledControls) {
          expect(textColor(text), isNot(enabledColor));
        }

        // The controls are enabled once the app registers the extension, and
        // the Screen Reader Debugger switch stays in place.
        await fakeExtension.register();
        await tester.pumpAndSettle();
        expect(
          tester.widget<Switch>(findSwitchFor('Bold Text')).onChanged,
          isNotNull,
        );
        expect(tester.widget<Slider>(find.byType(Slider)).onChanged, isNotNull);
        expect(unavailableMessage, findsOneWidget);
        expect(
          find.textContaining('The screen reader debugger is unavailable'),
          findsOneWidget,
        );
        expect(tester.getTopLeft(screenReaderSwitch).dy, screenReaderTop);
        for (final text in textOfDisabledControls) {
          expect(textColor(text), enabledColor);
        }

        // Registering the screen reader debugger hides the notice, and exiting
        // the main isolate restores the single combined notice without moving
        // the switch.
        await registerScreenReader();
        await tester.pumpAndSettle();
        expect(unavailableMessage, findsNothing);
        expect(tester.getTopLeft(screenReaderSwitch).dy, screenReaderTop);

        fakeExtension.exitMainIsolate();
        await tester.pumpAndSettle();
        expect(unavailableMessage, findsOneWidget);
        expect(allUnavailableMessage, findsOneWidget);
        expect(tester.getTopLeft(screenReaderSwitch).dy, screenReaderTop);
      },
    );

    testWidgetsWithWindowSize(
      'a switch shows its new value until the app answers',
      windowSize,
      (WidgetTester tester) async {
        await pumpAccessibilityScreen(tester);
        await fakeExtension.register();
        await tester.pumpAndSettle();

        // The app does not answer, as while it is paused at a breakpoint.
        fakeExtension.holdCalls = true;
        final boldTextSwitch = findSwitchFor('Bold Text');
        await tester.ensureVisible(boldTextSwitch);
        await tester.pumpAndSettle();
        await tester.tap(boldTextSwitch);
        await tester.pumpAndSettle();
        expect(tester.widget<Switch>(boldTextSwitch).value, isTrue);
        expect(controller.boldText.value, isFalse);
        expect(fakeExtension.registry, isEmpty);

        // A hot restart ends the write, and the switch shows what the app
        // reports again.
        fakeExtension.holdCalls = false;
        await fakeExtension.hotRestart();
        await tester.pumpAndSettle();
        expect(tester.widget<Switch>(boldTextSwitch).value, isFalse);
      },
    );

    testWidgetsWithWindowSize(
      'disables the Screen Reader Debugger switch and explains why while the app cannot show the debugger',
      windowSize,
      (WidgetTester tester) async {
        await pumpAccessibilityScreen(tester);
        await tester.pumpAndSettle();

        final label = find.text('Screen Reader Debugger');
        final screenReaderSwitch = findSwitchFor('Screen Reader Debugger');
        final unavailableMessage = find.textContaining('unavailable');
        Color? textColor(Finder text) => tester.widget<Text>(text).style?.color;
        // Brightness is always enabled.
        final enabledColor = textColor(find.text('Brightness'));
        expect(tester.widget<Switch>(screenReaderSwitch).onChanged, isNull);
        expect(textColor(label), isNot(enabledColor));
        expect(unavailableMessage, findsOneWidget);
        expect(
          find.textContaining('screen reader debugger are unavailable'),
          findsOneWidget,
        );

        // The switch is enabled once the app registers the extension, leaving
        // only the still-unavailable view metrics overrides in the notice.
        await registerScreenReader();
        await tester.pumpAndSettle();
        expect(tester.widget<Switch>(screenReaderSwitch).onChanged, isNotNull);
        expect(textColor(label), enabledColor);
        expect(unavailableMessage, findsOneWidget);
        expect(
          find.textContaining(
            'Text scale, bold text and high contrast are unavailable',
          ),
          findsOneWidget,
        );

        // It shows the debugger that another tool turns on.
        expect(tester.widget<Switch>(screenReaderSwitch).value, isFalse);
        extensionManager.fakeServiceExtensionStateChanged(
          showSemanticsDebugger.extension,
          'true',
        );
        await tester.pumpAndSettle();
        expect(tester.widget<Switch>(screenReaderSwitch).value, isTrue);
      },
    );

    testWidgetsWithWindowSize(
      'the Screen Reader Debugger switch shows its new value until the app answers',
      windowSize,
      (WidgetTester tester) async {
        await pumpAccessibilityScreen(tester);
        await registerScreenReader();
        await tester.pumpAndSettle();

        // The app does not answer, as while it is paused at a breakpoint.
        extensionManager.holdCalls = true;
        final screenReaderSwitch = findSwitchFor('Screen Reader Debugger');
        await tester.ensureVisible(screenReaderSwitch);
        await tester.pumpAndSettle();
        await tester.tap(screenReaderSwitch);
        await tester.pumpAndSettle();
        expect(tester.widget<Switch>(screenReaderSwitch).value, isTrue);
        expect(controller.screenReader.value, isFalse);

        // A hot restart ends the change, and the switch shows what the app
        // reports again.
        fakeExtension.exitMainIsolate();
        await tester.pumpAndSettle();
        expect(tester.widget<Switch>(screenReaderSwitch).value, isFalse);
      },
    );

    testWidgetsWithWindowSize(
      'text scale shows the override of the app, and the slider and reset change it',
      windowSize,
      (WidgetTester tester) async {
        fakeExtension.registry['0'] = {
          'textScaling': [
            [1.0, 4.0],
          ],
        };
        await pumpAccessibilityScreen(tester);
        await fakeExtension.register();
        await tester.pumpAndSettle();

        // The slider stays within its range.
        expect(find.text('4.00x'), findsOneWidget);
        expect(tester.widget<Slider>(find.byType(Slider)).value, 3.0);

        await tester.drag(find.byType(Slider), const Offset(-1000, 0));
        await tester.pumpAndSettle();
        expect(find.text('0.50x'), findsOneWidget);
        expect(fakeExtension.registry['0'], {
          'textScaling': [
            [1, 0.5],
          ],
        });

        await tester.tap(find.byIcon(Icons.restart_alt));
        await tester.pumpAndSettle();
        expect(findInTextScaleRow('System Default'), findsOneWidget);
        expect(fakeExtension.registry, isEmpty);

        // The row follows the app again once the app has answered.
        fakeExtension.callFromOtherClient({
          'viewId': '0',
          'overrides': jsonEncode({
            'textScaling': [
              [1, 2],
            ],
          }),
        });
        await tester.pumpAndSettle();
        expect(find.text('2.00x'), findsOneWidget);
      },
    );

    testWidgetsWithWindowSize(
      'text scale shows the value of the slider or the reset until the app answers',
      windowSize,
      (WidgetTester tester) async {
        await pumpAccessibilityScreen(tester);
        await fakeExtension.register();
        await tester.pumpAndSettle();
        bool resetEnabled() =>
            tester
                .widget<IconButton>(
                  find.widgetWithIcon(IconButton, Icons.restart_alt),
                )
                .onPressed !=
            null;
        expect(resetEnabled(), isFalse);

        // The app does not answer, as while it is paused at a breakpoint.
        fakeExtension.holdCalls = true;
        await tester.drag(find.byType(Slider), const Offset(1000, 0));
        await tester.pumpAndSettle();
        expect(findInTextScaleRow('3.00x'), findsOneWidget);
        expect(resetEnabled(), isTrue);

        // The reset replaces the value that the slider left in the row.
        await tester.tap(find.byIcon(Icons.restart_alt));
        await tester.pumpAndSettle();
        expect(findInTextScaleRow('System Default'), findsOneWidget);
        expect(tester.widget<Slider>(find.byType(Slider)).value, 1.0);
        expect(resetEnabled(), isFalse);
        expect(fakeExtension.registry, isEmpty);

        // A hot restart ends the writes, and the row shows what the app
        // reports again.
        fakeExtension.holdCalls = false;
        await fakeExtension.hotRestart();
        fakeExtension.registry['0'] = {
          'textScaling': [
            [1.0, 2.0],
          ],
        };
        await tester.pumpAndSettle();
        expect(findInTextScaleRow('2.00x'), findsOneWidget);
      },
    );

    testWidgetsWithWindowSize(
      'text scale forgets a dragged value when the overrides become unavailable',
      windowSize,
      (WidgetTester tester) async {
        await pumpAccessibilityScreen(tester);
        await fakeExtension.register();
        await tester.pumpAndSettle();

        final drag = await tester.startGesture(
          tester.getCenter(find.byType(Slider)),
        );
        await drag.moveBy(const Offset(1000, 0));
        await tester.pump();
        expect(findInTextScaleRow('3.00x'), findsOneWidget);

        // The app exits during the drag, and the disabled slider does not
        // report the end of the drag.
        fakeExtension.exitMainIsolate();
        await tester.pump();
        expect(findInTextScaleRow('System Default'), findsOneWidget);
        await drag.up();
        await tester.pumpAndSettle();
        expect(findInTextScaleRow('System Default'), findsOneWidget);
      },
    );

    testWidgets('the text scale value wraps below its label in a narrow pane', (
      WidgetTester tester,
    ) async {
      final paneWidth = ValueNotifier<double>(800);
      addTearDown(paneWidth.dispose);
      await tester.pumpWidget(
        wrapWithControllers(
          Align(
            alignment: Alignment.topLeft,
            child: ValueListenableBuilder<double>(
              valueListenable: paneWidth,
              builder: (context, width, pane) =>
                  SizedBox(width: width, child: pane),
              child: const AccessibilityOverridesPane(),
            ),
          ),
          accessibility: controller,
        ),
      );
      await tester.pumpAndSettle();
      final description = find.text('Scale the system font size.');
      final value = findInTextScaleRow('System Default');

      // In a wide pane, the value and the reset button are at the end of the
      // line of the label.
      expect(
        tester.getTopLeft(value).dy,
        lessThan(tester.getBottomLeft(description).dy),
      );
      expect(
        tester
            .getTopRight(find.widgetWithIcon(IconButton, Icons.restart_alt))
            .dx,
        tester.getTopRight(find.byType(Slider)).dx,
      );

      // In a narrow pane, they wrap below the label, and nothing overflows.
      paneWidth.value = 200;
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(value).dy,
        greaterThan(tester.getBottomLeft(description).dy),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'the disabled Screen Reader Debugger switch and its message fit a narrow pane',
      (WidgetTester tester) async {
        const paneWidth = 200.0;
        await tester.pumpWidget(
          wrapWithControllers(
            const Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: paneWidth,
                child: AccessibilityOverridesPane(),
              ),
            ),
            accessibility: controller,
          ),
        );
        await tester.pumpAndSettle();

        final message = find.textContaining('unavailable');
        expect(message, findsOneWidget);
        expect(tester.getSize(message).width, lessThan(paneWidth));
        expect(
          tester.getTopRight(findSwitchFor('Screen Reader Debugger')).dx,
          lessThan(paneWidth),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgetsWithWindowSize(
      'renders semantics tree when nodes are loaded',
      windowSize,
      (WidgetTester tester) async {
        final rootNode = SemanticsNodeModel(
          id: '0',
          label: 'Root Node',
          flags: {SemanticsFlag.isHeader},
          widgetName: 'HeaderWidget',
        );
        controller.semanticsRoots.value = [rootNode];

        await pumpAccessibilityScreen(tester);
        await tester.pumpAndSettle();

        expect(find.text('SemanticsNode #0'), findsAtLeastNWidgets(1));
        expect(find.text('"Root Node"'), findsAtLeastNWidgets(1));
        expect(find.text('HeaderWidget'), findsOneWidget);
      },
    );

    testWidgetsWithWindowSize(
      'renders semantics tree error state when error occurs',
      windowSize,
      (WidgetTester tester) async {
        controller.semanticsTreeError.value =
            'Failed to load semantics tree: network error.';

        await pumpAccessibilityScreen(tester);
        await tester.pumpAndSettle();

        expect(
          find.text('Failed to load semantics tree: network error.'),
          findsOneWidget,
        );
        expect(find.text('Try Again'), findsOneWidget);
      },
    );

    testWidgetsWithWindowSize(
      'renders parent and child nodes in semantics tree',
      windowSize,
      (WidgetTester tester) async {
        final childNode = SemanticsNodeModel(
          id: '1',
          label: 'Child Node',
          flags: {SemanticsFlag.isButton},
          widgetName: 'ElevatedButton',
        );
        final rootNode = SemanticsNodeModel(
          id: '0',
          label: 'Root Node',
          widgetName: 'Column',
        )..addChild(childNode);

        rootNode.expandCascading();
        controller.semanticsRoots.value = [rootNode];

        await pumpAccessibilityScreen(tester);
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byType(AccessibilitySemanticsTreePane),
            matching: find.text('SemanticsNode #0'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(AccessibilitySemanticsTreePane),
            matching: find.text('SemanticsNode #1'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(AccessibilitySemanticsTreePane),
            matching: find.text('"Child Node"'),
          ),
          findsOneWidget,
        );
        expect(find.text('ElevatedButton'), findsOneWidget);
      },
    );

    testWidgetsWithWindowSize(
      'renders empty state with Load Semantics Tree button when no roots',
      windowSize,
      (WidgetTester tester) async {
        controller.semanticsRoots.value = [];
        await pumpAccessibilityScreen(tester);
        controller.semanticsTreeError.value = null;
        await tester.pumpAndSettle();

        expect(
          find.text(
            'No semantics tree loaded. Inspect the accessibility hierarchy of the connected app.',
          ),
          findsOneWidget,
        );
        expect(
          find.widgetWithText(DevToolsButton, 'Load Semantics Tree'),
          findsOneWidget,
        );
        expect(find.byType(RefreshButton), findsNothing);
      },
    );

    testWidgetsWithWindowSize(
      'renders refresh button when roots are loaded',
      windowSize,
      (WidgetTester tester) async {
        final rootNode = SemanticsNodeModel(id: '0', label: 'Root Node');
        controller.semanticsRoots.value = [rootNode];

        await pumpAccessibilityScreen(tester);
        await tester.pumpAndSettle();

        expect(find.byType(RefreshButton), findsOneWidget);
      },
    );

    testWidgetsWithWindowSize(
      'renders appropriate icon for node with hasCheckedState flag',
      windowSize,
      (WidgetTester tester) async {
        final node = SemanticsNodeModel(
          id: '0',
          label: 'Checkbox Node',
          flags: {SemanticsFlag.hasCheckedState},
        );
        controller.semanticsRoots.value = [node];

        await pumpAccessibilityScreen(tester);
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.check_box_outlined), findsOneWidget);
      },
    );

    testWidgetsWithWindowSize(
      'renders node details placeholder when no node is selected',
      windowSize,
      (WidgetTester tester) async {
        controller.semanticsRoots.value = [];

        await pumpAccessibilityScreen(tester);
        await tester.pumpAndSettle();

        expect(find.text('Semantics Node Details'), findsOneWidget);
        expect(
          find.text('Select a node in the semantics tree to view its details.'),
          findsOneWidget,
        );
      },
    );

    testWidgetsWithWindowSize(
      'renders root node details automatically and updates when a child node is selected',
      windowSize,
      (WidgetTester tester) async {
        final childNode = SemanticsNodeModel(
          id: '26',
          label: 'CloseButton',
          rect: const Rect.fromLTWH(0, 0, 763, 32),
          flags: {
            SemanticsFlag.isButton,
            SemanticsFlag.hasEnabledState,
            SemanticsFlag.isEnabled,
            SemanticsFlag.isFocusable,
          },
          widgetName: 'CloseButton',
        );
        final rootNode = SemanticsNodeModel(
          id: '0',
          label: 'Root Node',
          value: 'Initial Value',
          hint: 'Tap to interact',
          rect: const Rect.fromLTWH(0, 0, 1000, 1000),
          flags: {SemanticsFlag.isHeader},
        )..addChild(childNode);

        rootNode.expandCascading();
        controller.semanticsRoots.value = [rootNode];

        await pumpAccessibilityScreen(tester);
        await tester.pumpAndSettle();

        final detailsPane = find.byType(SemanticsNodeDetailsPane);

        // Initially, root node (#0) is automatically selected
        expect(
          find.descendant(
            of: detailsPane,
            matching: find.text('SemanticsNode #0'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: detailsPane, matching: find.text('"Root Node"')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: detailsPane,
            matching: find.text('"Initial Value"'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: detailsPane,
            matching: find.text('"Tap to interact"'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: detailsPane,
            matching: find.text('rect: Rect.fromLTWH(0, 0, 1000, 1000)'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: detailsPane, matching: find.text('isHeader')),
          findsOneWidget,
        );

        // Tap child node (#26) in the tree pane
        await tester.tap(
          find.descendant(
            of: find.byType(AccessibilitySemanticsTreePane),
            matching: find.text('SemanticsNode #26'),
          ),
        );
        await tester.pumpAndSettle();

        // Details pane should now display SemanticsNode #26 details
        expect(
          find.descendant(
            of: detailsPane,
            matching: find.text('SemanticsNode #26'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: detailsPane,
            matching: find.text('"CloseButton"'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: detailsPane,
            matching: find.text('rect: Rect.fromLTWH(0, 0, 763, 32)'),
          ),
          findsOneWidget,
        );
        // Empty value and hint should render as (empty)
        expect(
          find.descendant(of: detailsPane, matching: find.text('(empty)')),
          findsNWidgets(2),
        );
        // Flags chips
        expect(
          find.descendant(of: detailsPane, matching: find.text('isButton')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: detailsPane,
            matching: find.text('hasEnabledState'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: detailsPane, matching: find.text('isEnabled')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: detailsPane, matching: find.text('isFocusable')),
          findsOneWidget,
        );

        // Tap parent node (#0) in the tree pane to select it; its child (#26)
        // should remain expanded and visible in the tree.
        await tester.tap(
          find.descendant(
            of: find.byType(AccessibilitySemanticsTreePane),
            matching: find.text('SemanticsNode #0'),
          ),
        );
        await tester.pumpAndSettle();

        expect(controller.selectedSemanticsNode.value, equals(rootNode));
        expect(rootNode.isExpanded, isTrue);
        expect(
          find.descendant(
            of: find.byType(AccessibilitySemanticsTreePane),
            matching: find.text('SemanticsNode #26'),
          ),
          findsOneWidget,
        );

        // Select child (#26) again, then tap the expand/collapse arrow on
        // parent (#0); it should collapse without changing the selected node.
        controller.selectSemanticsNode(childNode);
        await tester.pumpAndSettle();
        expect(controller.selectedSemanticsNode.value, equals(childNode));

        await tester.tap(
          find.descendant(
            of: find.byType(AccessibilitySemanticsTreePane),
            matching: find.byIcon(Icons.keyboard_arrow_down),
          ),
        );
        await tester.pumpAndSettle();

        expect(rootNode.isExpanded, isFalse);
        expect(controller.selectedSemanticsNode.value, equals(childNode));
      },
    );

    testWidgetsWithWindowSize(
      'renders accessibility issues in tree pane and node details pane',
      windowSize,
      (WidgetTester tester) async {
        final nodeWithIssue = SemanticsNodeModel(
          id: '13',
          issues: const [
            AccessibilityIssue(
              rule: 'labeledTapTarget',
              description:
                  'Interactive element has no label for screen readers.',
            ),
          ],
        );
        final rootNode = SemanticsNodeModel(id: '0', label: 'Root Node')
          ..addChild(nodeWithIssue);

        rootNode.expandCascading();
        controller.semanticsRoots.value = [rootNode];

        await pumpAccessibilityScreen(tester);
        await tester.pumpAndSettle();

        final treePane = find.byType(AccessibilitySemanticsTreePane);
        final detailsPane = find.byType(SemanticsNodeDetailsPane);

        // Tree pane should display a warning icon for node #13.
        expect(
          find.descendant(
            of: treePane,
            matching: find.byIcon(Icons.warning_amber_rounded),
          ),
          findsOneWidget,
        );

        // Initially root node (#0) has no issues, so details pane has no issues section.
        expect(
          find.descendant(
            of: detailsPane,
            matching: find.textContaining('Accessibility Issues'),
          ),
          findsNothing,
        );

        // Select node #13 in the tree pane.
        await tester.tap(
          find.descendant(
            of: treePane,
            matching: find.text('SemanticsNode #13'),
          ),
        );
        await tester.pumpAndSettle();

        // Details pane should now show the Accessibility Issues section and card.
        expect(
          find.descendant(
            of: detailsPane,
            matching: find.text('Accessibility Issues (1)'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: detailsPane,
            matching: find.text('labeledTapTarget'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: detailsPane,
            matching: find.text(
              'Interactive element has no label for screen readers.',
            ),
          ),
          findsOneWidget,
        );
      },
    );
  });
}
