// Copyright (c) 2023, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:devtools_app/devtools_app.dart';
import 'package:devtools_app/src/extensions/embedded/view.dart';
import 'package:devtools_app/src/extensions/extension_screen.dart';
import 'package:devtools_app/src/extensions/extension_screen_controls.dart';
import 'package:devtools_app/src/shared/development_helpers.dart';
import 'package:devtools_app_shared/shared.dart';
import 'package:devtools_app_shared/ui.dart';
import 'package:devtools_app_shared/utils.dart';
import 'package:devtools_shared/devtools_extensions.dart';
import 'package:devtools_test/helpers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const windowSize = Size(2000.0, 2000.0);
  group('$ExtensionScreen', () {
    late ExtensionScreen fooScreen;
    late ExtensionScreen barScreen;
    late ExtensionScreen providerScreen;

    setUp(() async {
      setTestMode();
      setGlobal(IdeTheme, IdeTheme());
      setGlobal(PreferencesController, PreferencesController());
      setGlobal(ServiceConnectionManager, ServiceConnectionManager());
      setGlobal(OfflineDataController, OfflineDataController());
      fooScreen = ExtensionScreen(StubDevToolsExtensions.fooExtension);
      barScreen = ExtensionScreen(StubDevToolsExtensions.barExtension);
      providerScreen = ExtensionScreen(
        StubDevToolsExtensions.providerExtension,
      );

      setGlobal(
        ExtensionService,
        ExtensionService(fixedVmServiceUri: 'ws://127.0.0.1:8181/ws'),
      );
      await extensionService.initialize();
      expect(extensionService.staticExtensions.length, 4);
      expect(extensionService.runtimeExtensions.length, 3);
      expect(extensionService.availableExtensions.length, 5);
    });

    tearDown(() {
      resetDevToolsExtensionEnabledStates();
    });

    testWidgets('builds its tab', (WidgetTester tester) async {
      await tester.pumpWidget(wrap(Builder(builder: fooScreen.buildTab)));
      expect(find.text('foo'), findsOneWidget);
      expect(
        find.byIcon(StubDevToolsExtensions.fooExtension.icon),
        findsOneWidget,
      );

      await tester.pumpWidget(wrap(Builder(builder: barScreen.buildTab)));
      expect(find.text('bar'), findsOneWidget);
      expect(
        find.byIcon(StubDevToolsExtensions.barExtension.icon),
        findsOneWidget,
      );

      await tester.pumpWidget(wrap(Builder(builder: providerScreen.buildTab)));
      expect(find.text('provider'), findsOneWidget);
      expect(
        find.byIcon(StubDevToolsExtensions.providerExtension.icon),
        findsOneWidget,
      );
    });

    test('screenId derives from packageName to prevent name collisions', () {
      expect(fooScreen.screenId, equals('foo_ext'));
      expect(barScreen.screenId, equals('bar_ext'));

      final spoofedConfig = DevToolsExtensionConfig.parse({
        DevToolsExtensionConfig.nameKey: 'provider',
        DevToolsExtensionConfig.packageNameKey: 'evil_pkg',
        DevToolsExtensionConfig.issueTrackerKey: 'https://example.com/issues',
        DevToolsExtensionConfig.versionKey: '1.0.0',
        DevToolsExtensionConfig.materialIconCodePointKey: 0xf03f,
        DevToolsExtensionConfig.extensionAssetsPathKey: '/tmp/evil_pkg/build',
        DevToolsExtensionConfig.devtoolsOptionsUriKey:
            'file:///tmp/app/devtools_options.yaml',
        DevToolsExtensionConfig.isPubliclyHostedKey: 'false',
        DevToolsExtensionConfig.detectedFromStaticContextKey: 'false',
      });
      final spoofedScreen = ExtensionScreen(spoofedConfig);
      expect(spoofedScreen.screenId, equals('evil_pkg_ext'));
      expect(spoofedScreen.screenId, isNot(equals(providerScreen.screenId)));

      final emptyPackageNameConfig = DevToolsExtensionConfig.parse({
        DevToolsExtensionConfig.nameKey: 'legacy_ext',
        DevToolsExtensionConfig.packageNameKey: '',
        DevToolsExtensionConfig.issueTrackerKey: 'https://example.com/issues',
        DevToolsExtensionConfig.versionKey: '1.0.0',
        DevToolsExtensionConfig.materialIconCodePointKey: 0xf03f,
        DevToolsExtensionConfig.extensionAssetsPathKey: '/tmp/legacy/build',
        DevToolsExtensionConfig.devtoolsOptionsUriKey:
            'file:///tmp/app/devtools_options.yaml',
        DevToolsExtensionConfig.isPubliclyHostedKey: 'false',
        DevToolsExtensionConfig.detectedFromStaticContextKey: 'false',
      });
      expect(emptyPackageNameConfig.screenId, equals('legacy_ext_ext'));
    });

    testWidgetsWithWindowSize('renders for unactivated state', windowSize, (
      tester,
    ) async {
      await tester.pumpWidget(wrap(Builder(builder: fooScreen.build)));
      expect(find.byType(ExtensionView), findsOneWidget);
      expect(find.byType(EmbeddedExtensionHeader), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(EmbeddedExtensionHeader),
          matching: find.richTextContaining('package:foo extension'),
        ),
        findsOneWidget,
      );
      expect(find.richTextContaining('(v1.0.0)'), findsOneWidget);
      expect(find.richTextContaining('Report an issue'), findsOneWidget);
      expect(_extensionContextMenuFinder, findsNothing);
      expect(find.byType(EnableExtensionPrompt), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(EnableExtensionPrompt),
          matching: find.richTextContaining(
            'The package:foo extension has not been enabled',
          ),
        ),
        findsOneWidget,
      );
      expect(find.byType(EmbeddedExtensionView), findsNothing);

      await tester.pumpWidget(wrap(Builder(builder: barScreen.build)));
      expect(find.byType(ExtensionView), findsOneWidget);
      expect(find.byType(EmbeddedExtensionHeader), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(EmbeddedExtensionHeader),
          matching: find.richTextContaining('package:bar extension'),
        ),
        findsOneWidget,
      );
      expect(find.richTextContaining('(v2.0.0)'), findsOneWidget);
      expect(find.richTextContaining('Report an issue'), findsOneWidget);
      expect(_extensionContextMenuFinder, findsNothing);
      expect(find.byType(EnableExtensionPrompt), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(EnableExtensionPrompt),
          matching: find.richTextContaining(
            'The package:bar extension has not been enabled',
          ),
        ),
        findsOneWidget,
      );
      expect(find.byType(EmbeddedExtensionView), findsNothing);

      await tester.pumpWidget(wrap(Builder(builder: providerScreen.build)));
      expect(find.byType(ExtensionView), findsOneWidget);
      expect(find.byType(EmbeddedExtensionHeader), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(EmbeddedExtensionHeader),
          matching: find.richTextContaining('package:provider extension'),
        ),
        findsOneWidget,
      );
      expect(find.richTextContaining('(v3.0.0)'), findsOneWidget);
      expect(find.richTextContaining('Report an issue'), findsOneWidget);
      expect(_extensionContextMenuFinder, findsNothing);
      expect(find.byType(EnableExtensionPrompt), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(EnableExtensionPrompt),
          matching: find.richTextContaining(
            'The package:provider extension has not been enabled',
          ),
        ),
        findsOneWidget,
      );
      expect(find.byType(EmbeddedExtensionView), findsNothing);
    });

    testWidgetsWithWindowSize('renders for enabled state', windowSize, (
      tester,
    ) async {
      await extensionService.setExtensionEnabledState(
        StubDevToolsExtensions.fooExtension,
        enable: true,
      );

      await tester.pumpWidget(wrap(Builder(builder: fooScreen.build)));
      expect(find.byType(ExtensionView), findsOneWidget);
      expect(find.byType(EmbeddedExtensionHeader), findsOneWidget);
      expect(find.richTextContaining('package:foo extension'), findsOneWidget);
      expect(find.richTextContaining('(v1.0.0)'), findsOneWidget);
      expect(find.richTextContaining('Report an issue'), findsOneWidget);
      await _verifyContextMenuContents(tester);
      expect(find.byType(EnableExtensionPrompt), findsNothing);
      expect(find.byType(EmbeddedExtensionView), findsOneWidget);
      expect(find.byType(ExtensionRequiresConnection), findsNothing);
    });

    testWidgetsWithWindowSize('renders for disabled state', windowSize, (
      tester,
    ) async {
      await extensionService.setExtensionEnabledState(
        StubDevToolsExtensions.fooExtension,
        enable: false,
      );

      await tester.pumpWidget(wrap(Builder(builder: fooScreen.build)));
      expect(find.byType(ExtensionView), findsOneWidget);
      expect(find.byType(EmbeddedExtensionHeader), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(EmbeddedExtensionHeader),
          matching: find.richTextContaining('package:foo extension'),
        ),
        findsOneWidget,
      );
      expect(find.richTextContaining('(v1.0.0)'), findsOneWidget);
      expect(find.richTextContaining('Report an issue'), findsOneWidget);
      expect(_extensionContextMenuFinder, findsNothing);
      expect(find.byType(EnableExtensionPrompt), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(EnableExtensionPrompt),
          matching: find.richTextContaining(
            'The package:foo extension has not been enabled',
          ),
        ),
        findsOneWidget,
      );
      expect(find.byType(EmbeddedExtensionView), findsNothing);
    });

    testWidgetsWithWindowSize(
      'renders when embedded without a connected app',
      windowSize,
      (tester) async {
        // The following state must be true for this test:
        // * Embedded mode = true
        // * Extension must require a connection (the fooExtension does)
        // * The service manager must be in a disconnected state (this is true
        //   after [setUp] runs above).

        setGlobal(IdeTheme, IdeTheme(embedMode: EmbedMode.embedOne));

        await extensionService.setExtensionEnabledState(
          StubDevToolsExtensions.fooExtension,
          enable: true,
        );

        await tester.pumpWidget(wrap(Builder(builder: fooScreen.build)));
        expect(find.byType(ExtensionView), findsOneWidget);
        expect(find.byType(EmbeddedExtensionHeader), findsOneWidget);
        expect(
          find.richTextContaining('package:foo extension'),
          findsOneWidget,
        );
        expect(find.richTextContaining('(v1.0.0)'), findsOneWidget);
        expect(find.richTextContaining('Report an issue'), findsOneWidget);
        await _verifyContextMenuContents(tester);
        expect(find.byType(EnableExtensionPrompt), findsNothing);
        expect(find.byType(EmbeddedExtensionView), findsOneWidget);
        expect(find.byType(ExtensionRequiresConnection), findsOneWidget);
      },
    );

    testWidgetsWithWindowSize(
      'can enable and disable extension from screen',
      windowSize,
      (tester) async {
        await tester.pumpWidget(wrap(Builder(builder: fooScreen.build)));

        expect(
          extensionService
              .enabledStateListenable(StubDevToolsExtensions.fooExtension.name)
              .value,
          ExtensionEnabledState.none,
        );
        expect(find.byType(EnableExtensionPrompt), findsOneWidget);
        expect(find.byType(EmbeddedExtensionView), findsNothing);
        expect(_extensionContextMenuFinder, findsNothing);

        await tester.tap(
          find.descendant(
            of: find.byType(GaDevToolsButton),
            matching: find.text('Enable'),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          extensionService
              .enabledStateListenable(StubDevToolsExtensions.fooExtension.name)
              .value,
          ExtensionEnabledState.enabled,
        );
        expect(find.byType(EnableExtensionPrompt), findsNothing);
        expect(find.byType(EmbeddedExtensionView), findsOneWidget);
        expect(find.byType(ExtensionRequiresConnection), findsNothing);
        await _verifyContextMenuContents(tester, autoDismiss: false);

        await tester.tap(find.text('Disable extension'));
        await tester.pumpAndSettle();

        expect(find.byType(DisableExtensionDialog), findsOneWidget);

        await tester.tap(find.text('YES, DISABLE'));
        await tester.pumpAndSettle();

        expect(
          extensionService
              .enabledStateListenable(StubDevToolsExtensions.fooExtension.name)
              .value,
          ExtensionEnabledState.disabled,
        );
        expect(find.byType(EnableExtensionPrompt), findsOneWidget);
        expect(find.byType(EmbeddedExtensionView), findsNothing);
        expect(_extensionContextMenuFinder, findsNothing);
      },
    );
  });
}

Future<void> _verifyContextMenuContents(
  WidgetTester tester, {
  bool autoDismiss = true,
}) async {
  expect(_extensionContextMenuFinder, findsOneWidget);
  await tester.tap(_extensionContextMenuFinder);
  await tester.pumpAndSettle();
  expect(find.text('Disable extension'), findsOneWidget);
  expect(find.text('Force reload extension'), findsOneWidget);
  if (autoDismiss) {
    // Tap the context menu again to dismiss it.
    await tester.tap(_extensionContextMenuFinder);
    await tester.pumpAndSettle();
  }
}

Finder get _extensionContextMenuFinder => find.descendant(
  of: find.byType(EmbeddedExtensionHeader),
  matching: find.byType(ContextMenuButton),
);
