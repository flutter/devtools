// Copyright (c) 2020, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:devtools_app/devtools_app.dart';
import 'package:devtools_app/src/shared/framework/framework_controller.dart';
import 'package:devtools_app_shared/service_extensions.dart' as extensions;
import 'package:devtools_app_shared/utils.dart';
import 'package:devtools_shared/devtools_shared.dart';
import 'package:devtools_test/devtools_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:vm_service/vm_service.dart';

void main() {
  group('visible_screens', () {
    late FakeServiceConnectionManager fakeServiceConnection;

    setUp(() async {
      fakeServiceConnection = FakeServiceConnectionManager(
        availableLibraries: [],
      );
      setGlobal(
        DevToolsEnvironmentParameters,
        ExternalDevToolsEnvironmentParameters(),
      );
      setGlobal(ServiceConnectionManager, fakeServiceConnection);
      setGlobal(BreakpointManager, BreakpointManager());
      setGlobal(FrameworkController, FrameworkController());
      setGlobal(PreferencesController, PreferencesController());
      setGlobal(OfflineDataController, OfflineDataController());
      final scriptManager = MockScriptManager();
      when(
        scriptManager.sortedScripts,
      ).thenReturn(const FixedValueListenable<List<ScriptRef>>([]));
      setGlobal(ScriptManager, scriptManager);

      await whenValueNonNull(
        serviceConnection.serviceManager.isolateManager.selectedIsolate,
      );
    });

    void setupMockConnectedApp({
      bool web = false,
      bool debuggableWeb = true,
      bool flutter = false,
      bool debugMode = true,
      SemanticVersion? flutterVersion,
    }) {
      if (web) {
        fakeServiceConnection.serviceManager.availableLibraries.add(
          'dart:js_interop',
        );
      }
      mockConnectedApp(
        fakeServiceConnection.serviceManager.connectedApp!,
        isFlutterApp: flutter,
        isProfileBuild: !debugMode,
        isWebApp: web,
        isDebuggableWebApp: debuggableWeb,
      );
      if (flutter) {
        fakeServiceConnection.serviceManager.availableLibraries.add(
          'package:flutter/src/widgets/binding.dart',
        );
      }
      flutterVersion ??= SemanticVersion(major: 2, minor: 3, patch: 1);
      mockFlutterVersion(
        fakeServiceConnection.serviceManager.connectedApp!,
        flutterVersion,
      );
    }

    testWidgets('are correct for Dart CLI app', (WidgetTester tester) async {
      setupMockConnectedApp();

      expect(
        visibleScreenTypes,
        equals([
          HomeScreen,
          // InspectorScreen,
          // LegacyPerformanceScreen,
          PerformanceScreen,
          ProfilerScreen,
          MemoryScreen,
          DebuggerScreen,
          NetworkScreen,
          LoggingScreen,
          AppSizeScreen,
          // DeepLinksScreen,
          // VMDeveloperToolsScreen,
          // DTDToolsScreen,
        ]),
      );
    });

    testWidgets('are correct for Dart Web app', (WidgetTester tester) async {
      setupMockConnectedApp(web: true);

      expect(
        visibleScreenTypes,
        equals([
          HomeScreen,
          // InspectorScreen,
          // LegacyPerformanceScreen,
          PerformanceScreen,
          // ProfilerScreen,
          // MemoryScreen,
          DebuggerScreen,
          // NetworkScreen,
          LoggingScreen,
          // AppSizeScreen,
          // DeepLinksScreen,
          // VMDeveloperToolsScreen,
          // DTDToolsScreen,
        ]),
      );
    });

    testWidgets('are correct for Dart Web app (DWDS websocket mode)', (
      WidgetTester tester,
    ) async {
      setupMockConnectedApp(web: true, debuggableWeb: false);

      expect(
        visibleScreenTypes,
        equals([
          HomeScreen,
          // InspectorScreen,
          // LegacyPerformanceScreen,
          // PerformanceScreen,
          // ProfilerScreen,
          // MemoryScreen,
          // DebuggerScreen,
          // NetworkScreen,
          LoggingScreen,
          // AppSizeScreen,
          // DeepLinksScreen,
          // VMDeveloperToolsScreen,
          // DTDToolsScreen,
        ]),
      );
    });

    testWidgets('are correct for Flutter (non-web) debug app', (
      WidgetTester tester,
    ) async {
      setupMockConnectedApp(flutter: true);

      expect(
        visibleScreenTypes,
        equals([
          HomeScreen,
          InspectorScreen,
          // LegacyPerformanceScreen,
          PerformanceScreen,
          ProfilerScreen,
          MemoryScreen,
          DebuggerScreen,
          NetworkScreen,
          LoggingScreen,
          AppSizeScreen,
          DeepLinksScreen,
          // VMDeveloperToolsScreen,
          // DTDToolsScreen,
        ]),
      );
    });

    testWidgets('explain unavailable evaluation in an unattached debug app', (
      WidgetTester tester,
    ) async {
      // Failed expression evaluation makes the build-mode heuristic report
      // profile mode, even though debug-only extensions are registered.
      setupMockConnectedApp(flutter: true, debugMode: false);
      final extensionManager =
          fakeServiceConnection.serviceManager.serviceExtensionManager;
      // The extension may still be pending its first frame.
      await extensionManager.fakeAddServiceExtension(
        extensions.debugAllowBanner.extension,
      );

      final result = shouldShowScreen(DebuggerScreen());
      expect(result.show, isFalse);
      expect(result.disabledReason?.message, contains('flutter attach'));
      expect(
        result.disabledReason?.message,
        isNot(contains('only supports debug')),
      );
    });

    testWidgets('keep the profile-build explanation for a real profile app', (
      WidgetTester tester,
    ) async {
      setupMockConnectedApp(flutter: true, debugMode: false);
      final result = shouldShowScreen(DebuggerScreen());
      expect(result.show, isFalse);
      expect(result.disabledReason?.message, 'only supports debug builds.');
    });

    testWidgets('are correct for Flutter (non-web) profile app', (
      WidgetTester tester,
    ) async {
      setupMockConnectedApp(flutter: true, debugMode: false);

      expect(
        visibleScreenTypes,
        equals([
          HomeScreen,
          // InspectorScreen,
          // LegacyPerformanceScreen,
          PerformanceScreen,
          ProfilerScreen,
          MemoryScreen,
          // DebuggerScreen,
          NetworkScreen,
          LoggingScreen,
          AppSizeScreen,
          DeepLinksScreen,
          // VMDeveloperToolsScreen,
          // DTDToolsScreen,
        ]),
      );
    });

    testWidgets('are correct for Flutter web debug app', (
      WidgetTester tester,
    ) async {
      setupMockConnectedApp(flutter: true, web: true);

      expect(
        visibleScreenTypes,
        equals([
          HomeScreen,
          InspectorScreen,
          // LegacyPerformanceScreen,
          PerformanceScreen,
          // ProfilerScreen,
          // MemoryScreen,
          DebuggerScreen,
          // NetworkScreen,
          LoggingScreen,
          // AppSizeScreen,
          // DeepLinksScreen,
          // VMDeveloperToolsScreen,
          // DTDToolsScreen,
        ]),
      );
    });

    testWidgets('are correct for Flutter web debug app (DWDS websocket mode)', (
      WidgetTester tester,
    ) async {
      setupMockConnectedApp(flutter: true, web: true, debuggableWeb: false);

      expect(
        visibleScreenTypes,
        equals([
          HomeScreen,
          InspectorScreen,
          // LegacyPerformanceScreen,
          // PerformanceScreen,
          // ProfilerScreen,
          // MemoryScreen,
          // DebuggerScreen,
          // NetworkScreen,
          LoggingScreen,
          // AppSizeScreen,
          // DeepLinksScreen,
          // VMDeveloperToolsScreen,
          // DTDToolsScreen,
        ]),
      );
    });

    testWidgets('are correct for Flutter app on old Flutter version', (
      WidgetTester tester,
    ) async {
      setupMockConnectedApp(
        flutter: true,
        flutterVersion: SemanticVersion(
          major: 2,
          minor: 3,
          // Specifying patch makes the version number more readable.
          // ignore: avoid_redundant_argument_values
          patch: 0,
          preReleaseMajor: 15,
          preReleaseMinor: 0,
        ),
      );

      expect(
        visibleScreenTypes,
        equals([
          HomeScreen,
          InspectorScreen,
          PerformanceScreen,
          ProfilerScreen,
          MemoryScreen,
          DebuggerScreen,
          NetworkScreen,
          LoggingScreen,
          AppSizeScreen,
          DeepLinksScreen,
          // VMDeveloperToolsScreen,
          // DTDToolsScreen,
        ]),
      );
    });

    testWidgets('are correct when offline', (WidgetTester tester) async {
      offlineDataController.startShowingOfflineData(
        offlineApp: serviceConnection.serviceManager.connectedApp!,
      );
      setupMockConnectedApp(web: true); // Web apps would normally hide

      expect(
        visibleScreenTypes,
        equals([
          // HomeScreen,
          // InspectorScreen,
          PerformanceScreen, // Works offline, so appears regardless of web flag
          ProfilerScreen, // Works offline, so appears regardless of web flag
          MemoryScreen, // Works offline, so appears regardless of web flag
          // DebuggerScreen,
          NetworkScreen,
          // LoggingScreen,
          // AppSizeScreen,
          // DeepLinksScreen,
          // VMDeveloperToolsScreen,
          // DTDToolsScreen,
        ]),
      );
      offlineDataController.stopShowingOfflineData();
    });

    testWidgets('are correct with no connected app', (
      WidgetTester tester,
    ) async {
      // Ensure the service manager is not connected to an app.
      await fakeServiceConnection.serviceManager.manuallyDisconnect();
      expect(
        visibleScreenTypes,
        equals([
          HomeScreen,
          // InspectorScreen,
          PerformanceScreen,
          ProfilerScreen,
          MemoryScreen,
          // DebuggerScreen,
          NetworkScreen,
          // LoggingScreen,
          AppSizeScreen,
          DeepLinksScreen,
          // VMDeveloperToolsScreen,
          // DTDToolsScreen,
        ]),
      );
    });

    testWidgets('are correct with no connected app (advanced developer mode)', (
      WidgetTester tester,
    ) async {
      // Ensure the service manager is not connected to an app.
      await fakeServiceConnection.serviceManager.manuallyDisconnect();
      preferences.toggleAdvancedDeveloperMode(true);
      expect(
        visibleScreenTypes,
        equals([
          HomeScreen,
          // InspectorScreen,
          PerformanceScreen,
          ProfilerScreen,
          MemoryScreen,
          // DebuggerScreen,
          NetworkScreen,
          // LoggingScreen,
          AppSizeScreen,
          DeepLinksScreen,
          // VMDeveloperToolsScreen,
          DTDToolsScreen,
        ]),
      );
    });

    testWidgets(
      'are correct for Dart CLI app with advanced developer mode enabled',
      (WidgetTester tester) async {
        preferences.toggleAdvancedDeveloperMode(true);
        setupMockConnectedApp();
        expect(
          visibleScreenTypes,
          equals([
            HomeScreen,
            // InspectorScreen,
            // LegacyPerformanceScreen,
            PerformanceScreen,
            ProfilerScreen,
            MemoryScreen,
            DebuggerScreen,
            NetworkScreen,
            LoggingScreen,
            AppSizeScreen,
            // DeepLinksScreen,
            VMDeveloperToolsScreen,
            DTDToolsScreen,
          ]),
        );
        preferences.toggleAdvancedDeveloperMode(false);
      },
    );
  });
}

List<Type> get visibleScreenTypes => defaultScreens()
    .map((s) => s.screen)
    .where((s) => shouldShowScreen(s).show)
    .map((s) => s.runtimeType)
    .toList();
