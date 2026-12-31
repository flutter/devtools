// Copyright (c) 2019, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:async';

import 'package:devtools_app/src/service/connected_app/connected_app.dart';
import 'package:devtools_app/src/service/service_extension_widgets.dart';
import 'package:devtools_app/src/service/service_extensions.dart' as extensions;
import 'package:devtools_app/src/service/service_manager.dart';
import 'package:devtools_app/src/service/service_registrations.dart';
import 'package:devtools_app/src/shared/managers/notifications.dart';
import 'package:devtools_app/src/shared/primitives/message_bus.dart';
import 'package:devtools_app_shared/service.dart';
import 'package:devtools_app_shared/ui.dart';
import 'package:devtools_app_shared/utils.dart';
import 'package:devtools_test/devtools_test.dart';
import 'package:devtools_test/helpers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mockito/mockito.dart';
import 'package:vm_service/vm_service.dart';

void main() {
  late MockServiceConnectionManager mockServiceConnection;
  late MockServiceManager mockServiceManager;

  setUp(() {
    mockServiceConnection = createMockServiceConnectionWithDefaults();
    mockServiceManager =
        mockServiceConnection.serviceManager as MockServiceManager;
    when(
      mockServiceConnection.appState,
    ).thenReturn(AppState(mockServiceManager.isolateManager.selectedIsolate));
    when(
      unawaited(mockServiceManager.runDeviceBusyTask(any)),
    ).thenAnswer((_) => Future<void>.value());
    when(mockServiceManager.isMainIsolatePaused).thenReturn(false);
    setGlobal(ServiceConnectionManager, mockServiceConnection);
    setGlobal(NotificationService, NotificationService());
    setGlobal(IdeTheme, IdeTheme());
  });

  group('Hot Reload Button', () {
    int reloads = 0;

    setUp(() {
      reloads = 0;

      // Intentionally unawaited.
      // ignore: discarded_futures
      when(mockServiceManager.performHotReload()).thenAnswer((invocation) {
        reloads++;
        return Future<void>.value();
      });
      setGlobal(IdeTheme, IdeTheme());
    });

    testWidgetsWithContext('performs a hot reload when pressed', (
      WidgetTester tester,
    ) async {
      registerServiceExtension(mockServiceManager, hotReload);
      const button = HotReloadButton();
      await tester.pumpWidget(
        wrap(
          wrapWithNotifications(const Scaffold(body: Center(child: button))),
        ),
      );
      expect(find.byWidget(button), findsOneWidget);
      await tester.pumpAndSettle();
      expect(reloads, 0);
      await tester.tap(find.byWidget(button));
      await tester.pumpAndSettle();
      expect(reloads, 1);
    }, context: {MessageBus: MessageBus()});

    testWidgets(
      'does not perform a hot reload when the extension is not registered.',
      (WidgetTester tester) async {
        registerServiceExtension(
          mockServiceManager,
          hotReload,
          serviceAvailable: false,
        );
        const button = HotReloadButton();
        await tester.pumpWidget(
          wrap(const Scaffold(body: Center(child: button))),
        );
        expect(find.byWidget(button), findsOneWidget);
        await tester.pumpAndSettle();
        expect(reloads, 0);
        await tester.tap(find.byWidget(button), warnIfMissed: false);
        await tester.pumpAndSettle();
        expect(reloads, 0);
      },
    );
  });

  group('Hot Restart Button', () {
    int restarts = 0;

    setUp(() {
      restarts = 0;

      // Intentionally unawaited.
      // ignore: discarded_futures
      when(mockServiceManager.performHotRestart()).thenAnswer((invocation) {
        restarts++;
        return Future<void>.value();
      });
    });

    testWidgetsWithContext('performs a hot restart when pressed', (
      WidgetTester tester,
    ) async {
      registerServiceExtension(mockServiceManager, hotRestart);
      const button = HotRestartButton();
      await tester.pumpWidget(
        wrap(
          wrapWithNotifications(const Scaffold(body: Center(child: button))),
        ),
      );
      expect(find.byWidget(button), findsOneWidget);
      await tester.pumpAndSettle();
      expect(restarts, 0);
      await tester.tap(find.byWidget(button));
      await tester.pumpAndSettle();
      expect(restarts, 1);
    }, context: {MessageBus: MessageBus()});

    testWidgets(
      'does not perform a hot restart when the service is not available',
      (WidgetTester tester) async {
        registerServiceExtension(
          mockServiceManager,
          hotRestart,
          serviceAvailable: false,
        );
        const button = HotRestartButton();
        await tester.pumpWidget(
          wrap(const Scaffold(body: Center(child: button))),
        );
        expect(find.byWidget(button), findsOneWidget);
        await tester.pumpAndSettle();
        expect(restarts, 0);
        await tester.tap(find.byWidget(button), warnIfMissed: false);
        await tester.pumpAndSettle();
        expect(restarts, 0);
      },
    );
  });

  group('Structured Errors toggle', () {
    late ValueListenable<ServiceExtensionState> serviceState;
    late ServiceExtensionState mostRecentState;
    void serviceStateListener() {
      mostRecentState = serviceState.value;
    }

    setUp(() async {
      await (mockServiceManager.serviceExtensionManager
              as FakeServiceExtensionManager)
          .fakeFrame();
      serviceState = mockServiceConnection
          .serviceManager
          .serviceExtensionManager
          .getServiceExtensionState(extensions.structuredErrors.extension);
      serviceState.addListener(serviceStateListener);
    });

    tearDown(() {
      serviceState.removeListener(serviceStateListener);
    });

    testWidgets('toggles', (WidgetTester tester) async {
      await (mockServiceManager.serviceExtensionManager
              as FakeServiceExtensionManager)
          .fakeAddServiceExtension(extensions.structuredErrors.extension);

      const button = StructuredErrorsToggle();
      await tester.pumpWidget(
        wrap(const Scaffold(body: Center(child: button))),
      );
      expect(find.byWidget(button), findsOneWidget);
      await tester.tap(find.byWidget(button));
      await tester.pumpAndSettle();
      await (mockServiceManager.serviceExtensionManager
              as FakeServiceExtensionManager)
          .fakeFrame();
      expect(mostRecentState.value, true);
      await tester.tap(find.byWidget(button));
      await tester.pumpAndSettle();
      expect(mostRecentState.value, false);
    });

    testWidgets('updates based on the service extension', (
      WidgetTester tester,
    ) async {
      await (mockServiceManager.serviceExtensionManager
              as FakeServiceExtensionManager)
          .fakeAddServiceExtension(extensions.structuredErrors.extension);
      const button = StructuredErrorsToggle();
      await tester.pumpWidget(
        wrap(const Scaffold(body: Center(child: button))),
      );
      expect(find.byWidget(button), findsOneWidget);

      await mockServiceManager.serviceExtensionManager.setServiceExtensionState(
        extensions.structuredErrors.extension,
        enabled: true,
        value: true,
      );
      await tester.pumpAndSettle();
      expect(toggle.value, true, reason: 'The extension is enabled.');

      await mockServiceManager.serviceExtensionManager.setServiceExtensionState(
        extensions.structuredErrors.extension,
        enabled: false,
        value: false,
      );
      await tester.pumpAndSettle();
      expect(toggle.value, false, reason: 'The extension is disabled.');
    });

    testWidgets('ignores taps while a request is pending', (
      WidgetTester tester,
    ) async {
      final fakeManager = _DelayedServiceExtensionManager();
      await fakeManager.fakeFrame();
      await fakeManager.fakeAddServiceExtension(
        extensions.structuredErrors.extension,
      );
      when(mockServiceManager.serviceExtensionManager).thenReturn(fakeManager);

      const button = StructuredErrorsToggle();
      await tester.pumpWidget(
        wrap(const Scaffold(body: Center(child: button))),
      );

      await tester.tap(find.byWidget(button));
      await tester.pump();
      expect(toggle.value, true);
      expect(toggle.onChanged, isNull);

      await tester.tap(find.byWidget(button));
      await tester.pump();
      expect(fakeManager.setStateCalls, 1);
      expect(toggle.value, true, reason: 'A pending tap must not flip it.');

      fakeManager.completePendingRequests();
      await tester.pumpAndSettle();
      expect(toggle.onChanged, isNotNull);

      await tester.tap(find.byWidget(button));
      await tester.pump();
      expect(fakeManager.setStateCalls, 2);
      expect(toggle.value, false);
      fakeManager.completePendingRequests();
      await tester.pumpAndSettle();
    });
  });

  group('ServiceExtensionCheckbox', () {
    testWidgets('shows value state even when unavailable', (
      WidgetTester tester,
    ) async {
      final ext = extensions.disableClipLayers;
      final customFake = _UnavailableServiceExtensionManager();
      customFake.makeUnavailable(ext.extension);

      // Override the serviceExtensionManager on mockServiceManager
      when(mockServiceManager.serviceExtensionManager).thenReturn(customFake);

      // Set state to enabled: false (which means clips not disabled -> checked true)
      await customFake.setServiceExtensionState(
        ext.extension,
        enabled: false,
        value: false,
      );

      final checkbox = ServiceExtensionCheckbox(serviceExtension: ext);
      await tester.pumpWidget(wrap(Scaffold(body: Center(child: checkbox))));
      await tester.pumpAndSettle();

      final checkboxFinder = find.byType(Checkbox);
      expect(checkboxFinder, findsOneWidget);

      final checkboxWidget = tester.widget<Checkbox>(checkboxFinder);
      expect(checkboxWidget.value, isTrue);
      expect(checkboxWidget.onChanged, isNull);
    });

    testWidgets('is disabled while a request is pending', (
      WidgetTester tester,
    ) async {
      final ext = extensions.debugPaint;
      final fakeManager = _DelayedServiceExtensionManager();
      await fakeManager.fakeFrame();
      await fakeManager.fakeAddServiceExtension(ext.extension);
      when(mockServiceManager.serviceExtensionManager).thenReturn(fakeManager);

      await tester.pumpWidget(
        wrap(
          Scaffold(
            body: Center(
              child: ServiceExtensionCheckbox(serviceExtension: ext),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<Checkbox>(find.byType(Checkbox)).onChanged,
        isNotNull,
      );

      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      expect(fakeManager.setStateCalls, 1);
      expect(
        tester.widget<Checkbox>(find.byType(Checkbox)).onChanged,
        isNull,
        reason: 'The checkbox is disabled while the request is pending.',
      );

      fakeManager.completePendingRequests();
      await tester.pumpAndSettle();
      expect(
        tester.widget<Checkbox>(find.byType(Checkbox)).onChanged,
        isNotNull,
      );
      expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
    });
  });

  group('PlatformOverrideDropdown', () {
    final platformExtension = extensions.togglePlatformMode.extension;
    late FakeServiceExtensionManager fakeExtensionManager;

    setUp(() async {
      fakeExtensionManager =
          mockServiceManager.serviceExtensionManager
              as FakeServiceExtensionManager;
      await fakeExtensionManager.fakeFrame();
    });

    Future<void> pumpDropdown(WidgetTester tester) async {
      await tester.pumpWidget(
        wrap(const Scaffold(body: Center(child: PlatformOverrideDropdown()))),
      );
    }

    testWidgets('overrides the platform of the connected app', (
      WidgetTester tester,
    ) async {
      fakeExtensionManager.extensionValueOnDevice = {
        platformExtension: 'android',
      };
      await fakeExtensionManager.fakeAddServiceExtension(platformExtension);
      await pumpDropdown(tester);
      expect(find.text('Android'), findsOneWidget);

      await tester.tap(find.byKey(PlatformOverrideDropdown.dropdownKey));
      await tester.pumpAndSettle(); // finish the menu animation
      expect(find.text('Fuchsia'), findsNothing);
      expect(find.text('Windows'), findsOneWidget);
      // The open menu shows each item again, so tap the last match.
      await tester.tap(find.text('iOS').last);
      await tester.pumpAndSettle(); // finish the menu animation

      expect(
        fakeExtensionManager.extensionValueOnDevice[platformExtension],
        'iOS',
      );
      expect(find.text('iOS'), findsOneWidget);
    });

    testWidgets('lists a platform that DevTools does not know about', (
      WidgetTester tester,
    ) async {
      fakeExtensionManager.extensionValueOnDevice = {
        platformExtension: 'newPlatform',
      };
      await fakeExtensionManager.fakeAddServiceExtension(platformExtension);
      await pumpDropdown(tester);
      expect(find.text('newPlatform'), findsOneWidget);
    });

    testWidgets('is hidden when the service extension is not available', (
      WidgetTester tester,
    ) async {
      await pumpDropdown(tester);
      expect(find.byKey(PlatformOverrideDropdown.dropdownKey), findsNothing);
    });

    testWidgets('updates after hot restart', (WidgetTester tester) async {
      fakeExtensionManager.extensionValueOnDevice = {
        platformExtension: 'android',
      };
      await fakeExtensionManager.fakeAddServiceExtension(platformExtension);
      await pumpDropdown(tester);
      expect(find.text('Android'), findsOneWidget);

      // Simulate hot restart: the main isolate exits and the service extension
      // manager clears its notifier maps.
      final fakeIsolateManager =
          mockServiceManager.isolateManager as FakeIsolateManager;
      fakeExtensionManager.fakeMainIsolateClosed();
      fakeIsolateManager.setMainIsolate(null);
      await tester.pumpAndSettle();
      expect(find.byKey(PlatformOverrideDropdown.dropdownKey), findsNothing);

      // Simulate the restarted isolate registering the extension again.
      await fakeExtensionManager.fakeFrame();
      await fakeExtensionManager.fakeAddServiceExtension(platformExtension);
      fakeIsolateManager.setMainIsolate(
        IsolateRef(id: 'restarted_isolate', name: 'main'),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(PlatformOverrideDropdown.dropdownKey), findsOneWidget);
      expect(find.text('Android'), findsOneWidget);

      // Verify the dropdown still updates when the extension state changes.
      fakeExtensionManager.fakeServiceExtensionStateChanged(
        platformExtension,
        'iOS',
      );
      await tester.pumpAndSettle();
      expect(find.text('iOS'), findsOneWidget);
    });
  });

  group('ServiceExtensionButtonGroup', () {
    testWidgets('ignores presses while a request is pending', (
      WidgetTester tester,
    ) async {
      final ext = extensions.debugPaint;
      final fakeManager = _DelayedServiceExtensionManager();
      await fakeManager.fakeFrame();
      await fakeManager.fakeAddServiceExtension(ext.extension);
      when(mockServiceManager.serviceExtensionManager).thenReturn(fakeManager);

      await tester.pumpWidget(
        wrap(
          Scaffold(
            body: Center(child: ServiceExtensionButtonGroup(extensions: [ext])),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final buttonFinder = find.byType(ServiceExtensionButton);
      final state = fakeManager.getServiceExtensionState(ext.extension);

      await tester.tap(buttonFinder);
      await tester.pump();
      await tester.tap(buttonFinder);
      await tester.pump();
      expect(
        fakeManager.setStateCalls,
        1,
        reason: 'The second press happened while the first was pending.',
      );

      fakeManager.completePendingRequests();
      await tester.pumpAndSettle();
      expect(state.value.enabled, isTrue);

      await tester.tap(buttonFinder);
      await tester.pump();
      expect(fakeManager.setStateCalls, 2);
      fakeManager.completePendingRequests();
      await tester.pumpAndSettle();
      expect(state.value.enabled, isFalse);
    });

    Future<_DelayedServiceExtensionManager> pumpButtonGroup(
      WidgetTester tester,
      List<extensions.ToggleableServiceExtensionDescription> exts,
    ) async {
      final fakeManager = _DelayedServiceExtensionManager();
      await fakeManager.fakeFrame();
      for (final ext in exts) {
        await fakeManager.fakeAddServiceExtension(ext.extension);
      }
      when(mockServiceManager.serviceExtensionManager).thenReturn(fakeManager);

      await tester.pumpWidget(
        wrap(
          Scaffold(
            body: Center(child: ServiceExtensionButtonGroup(extensions: exts)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return fakeManager;
    }

    Color? iconColor(WidgetTester tester, Finder button) {
      final image = find.descendant(of: button, matching: find.byType(Image));
      if (image.evaluate().isNotEmpty) {
        return tester.widget<Image>(image).color;
      }
      final icon = find.descendant(of: button, matching: find.byType(Icon));
      return tester.widget<Icon>(icon).color;
    }

    testWidgets('only greys out and blocks the pending button', (
      WidgetTester tester,
    ) async {
      final fakeManager = await pumpButtonGroup(tester, [
        extensions.debugPaint,
        extensions.performanceOverlay,
      ]);
      final first = find.byType(ServiceExtensionButton).first;
      final second = find.byType(ServiceExtensionButton).last;
      final subtle = Theme.of(
        tester.element(first),
      ).colorScheme.subtleTextColor;

      await tester.tap(first);
      await tester.pump();
      expect(iconColor(tester, first), subtle);
      expect(iconColor(tester, second), isNot(subtle));

      await tester.tap(second);
      await tester.pump();
      expect(fakeManager.setStateCalls, 2);

      fakeManager.completePendingRequests();
      await tester.pumpAndSettle();
      expect(iconColor(tester, first), isNot(subtle));
      expect(iconColor(tester, second), isNot(subtle));
    });

    testWidgets('can complete a request after being removed', (
      WidgetTester tester,
    ) async {
      final fakeManager = await pumpButtonGroup(tester, [
        extensions.debugPaint,
      ]);
      await tester.tap(find.byType(ServiceExtensionButton));
      await tester.pump();

      await tester.pumpWidget(wrap(const SizedBox.shrink()));
      fakeManager.completePendingRequests();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('is enabled again after the main isolate changes', (
      WidgetTester tester,
    ) async {
      final fakeManager = await pumpButtonGroup(tester, [
        extensions.debugPaint,
      ]);
      final button = find.byType(ServiceExtensionButton);
      await tester.tap(button);
      await tester.pump();

      (mockServiceManager.isolateManager.mainIsolate
              as ValueNotifier<IsolateRef?>)
          .value = IsolateRef.parse({
        'id': 'new_main_isolate_id',
      });
      await tester.pump();
      await tester.tap(button);
      await tester.pump();
      expect(fakeManager.setStateCalls, 2);

      fakeManager.completePendingRequests();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}

/// A [FakeServiceExtensionManager] whose [setServiceExtensionState] calls do
/// not complete until [completePendingRequests] is called, simulating a
/// connected app that is slow to respond.
base class _DelayedServiceExtensionManager extends FakeServiceExtensionManager {
  int setStateCalls = 0;

  final _pendingRequests = <Completer<void>>[];

  void completePendingRequests() {
    expect(_pendingRequests, isNotEmpty);
    for (final request in _pendingRequests) {
      request.complete();
    }
    _pendingRequests.clear();
  }

  @override
  Future<void> setServiceExtensionState(
    String name, {
    required bool enabled,
    required Object? value,
    bool callExtension = true,
  }) async {
    // Only delay calls that reach the connected app. The fake itself calls
    // this with `callExtension: false` to restore state when an extension is
    // added, and delaying those would block test setup.
    if (callExtension) {
      setStateCalls++;
      final request = Completer<void>();
      _pendingRequests.add(request);
      await request.future;
    }
    await super.setServiceExtensionState(
      name,
      enabled: enabled,
      value: value,
      callExtension: callExtension,
    );
  }
}

base class _UnavailableServiceExtensionManager
    extends FakeServiceExtensionManager {
  final _unavailableExtensions = <String>{};

  void makeUnavailable(String name) {
    _unavailableExtensions.add(name);
  }

  @override
  Future<bool> waitForServiceExtensionAvailable(String name) {
    if (_unavailableExtensions.contains(name)) {
      return Future.value(false);
    }
    return super.waitForServiceExtensionAvailable(name);
  }

  @override
  bool isServiceExtensionAvailable(String name) {
    if (_unavailableExtensions.contains(name)) {
      return false;
    }
    return super.isServiceExtensionAvailable(name);
  }
}

void registerServiceExtension(
  MockServiceManager mockServiceManager,
  RegisteredServiceDescription description, {
  bool serviceAvailable = true,
}) {
  when(
    mockServiceManager.registeredServiceListenable(description.service),
  ).thenAnswer((invocation) {
    final listenable = ImmediateValueNotifier(serviceAvailable);
    return listenable;
  });
}

Switch get toggle => find.byType(Switch).evaluate().first.widget as Switch;
