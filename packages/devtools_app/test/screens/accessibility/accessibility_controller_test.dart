// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

@TestOn('vm')
library;

import 'dart:async';
import 'dart:ui' show Rect, SemanticsFlag;

import 'package:devtools_app/devtools_app.dart';
import 'package:devtools_app/src/service/service_registrations.dart'
    as registrations;
import 'package:devtools_app_shared/service.dart' show ServiceExtensionState;
import 'package:devtools_app_shared/service_extensions.dart'
    show showSemanticsDebugger;
import 'package:devtools_app_shared/utils.dart';
import 'package:devtools_test/devtools_test.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:vm_service/vm_service.dart';

import '../../test_infra/utils/view_metrics_override_utils.dart';

void main() {
  group('AccessibilityController', () {
    late AccessibilityController controller;
    late FakeViewMetricsOverrideExtension fakeExtension;

    setUp(() {
      final fakeServiceConnection = ViewMetricsOverrideServiceConnection();
      fakeExtension = fakeServiceConnection.extension;
      when(
        fakeServiceConnection.serviceManager.connectedApp!.isFlutterWebAppNow,
      ).thenReturn(false);
      when(
        fakeServiceConnection.serviceManager.connectedApp!.isProfileBuildNow,
      ).thenReturn(false);

      fakeServiceConnection
              .serviceManager
              .serviceExtensionResponses[registrations.enableSemantics] =
          Response.parse({})!;
      fakeServiceConnection
          .serviceManager
          .serviceExtensionResponses[registrations
          .getIssuesAndSemanticsTree] = Response.parse({
        'data': {
          '0': {'id': '0', 'label': 'Root'},
        },
      })!;

      setGlobal(NotificationService, NotificationService());
      setGlobal(
        DevToolsEnvironmentParameters,
        ExternalDevToolsEnvironmentParameters(),
      );
      setGlobal(PreferencesController, PreferencesController());
      setGlobal(ServiceConnectionManager, fakeServiceConnection);

      controller = AccessibilityController()..init();
    });

    test('initial state', () {
      final uninitializedController = AccessibilityController();
      expect(
        uninitializedController.brightness.value,
        BrightnessOverride.system,
      );
      expect(uninitializedController.overridesAvailable.value, isFalse);
      expect(uninitializedController.textScale.value, isNull);
      expect(uninitializedController.boldText.value, isFalse);
      expect(uninitializedController.screenReaderAvailable.value, isFalse);
      expect(uninitializedController.screenReader.value, isFalse);
      expect(uninitializedController.highContrast.value, isFalse);
      expect(uninitializedController.semanticsRoots.value, isEmpty);
      expect(uninitializedController.semanticsTreeLoading.value, isFalse);
    });

    test(
      'service extension state change updates controller brightness state',
      () {
        final fakeServiceExtensionManager =
            serviceConnection.serviceManager.serviceExtensionManager
                as FakeServiceExtensionManager;

        expect(controller.brightness.value, BrightnessOverride.system);

        // Simulate service extension state change from device to dark mode
        fakeServiceExtensionManager.fakeServiceExtensionStateChanged(
          brightnessMode.extension,
          'Brightness.dark',
        );
        expect(controller.brightness.value, BrightnessOverride.dark);

        // Simulate service extension state change from device to light mode
        fakeServiceExtensionManager.fakeServiceExtensionStateChanged(
          brightnessMode.extension,
          'Brightness.light',
        );
        expect(controller.brightness.value, BrightnessOverride.light);

        // Simulate service extension state change from device to system
        fakeServiceExtensionManager.fakeServiceExtensionStateChanged(
          brightnessMode.extension,
          'system',
        );
        expect(controller.brightness.value, BrightnessOverride.system);
      },
    );

    test(
      'setting controller brightness updates service extension state',
      () async {
        final fakeServiceExtensionManager =
            serviceConnection.serviceManager.serviceExtensionManager
                as FakeServiceExtensionManager;

        // Initial state
        expect(controller.brightness.value, BrightnessOverride.system);

        // Set to dark mode
        controller.brightness.value = BrightnessOverride.dark;

        // Wait for async operations to complete
        await Future<void>.delayed(Duration.zero);

        final darkState = fakeServiceExtensionManager
            .getServiceExtensionState(brightnessMode.extension)
            .value;
        expect(darkState.value, equals('Brightness.dark'));
        expect(darkState.enabled, isTrue);

        // Set to light mode
        controller.brightness.value = BrightnessOverride.light;
        await Future<void>.delayed(Duration.zero);

        final lightState = fakeServiceExtensionManager
            .getServiceExtensionState(brightnessMode.extension)
            .value;
        expect(lightState.value, equals('Brightness.light'));
        expect(lightState.enabled, isTrue);

        // Set to system
        controller.brightness.value = BrightnessOverride.system;
        await Future<void>.delayed(Duration.zero);

        final systemState = fakeServiceExtensionManager
            .getServiceExtensionState(brightnessMode.extension)
            .value;
        expect(systemState.value, equals('system'));
        expect(systemState.enabled, isFalse);
      },
    );

    test(
      'SemanticsNodeModel properties, parseRect, rectDisplay, and shallowCopy',
      () {
        const expectedRect = Rect.fromLTWH(0, 0, 763, 32);
        const expectedIssues = [
          AccessibilityIssue(
            rule: 'labeledTapTarget',
            description: 'Interactive element has no label for screen readers.',
          ),
        ];
        final child = SemanticsNodeModel(
          id: '1',
          label: 'Child Node',
          value: 'Child Value',
          hint: 'Child Hint',
          rect: expectedRect,
          flags: {SemanticsFlag.isButton, SemanticsFlag.hasCheckedState},
          issues: expectedIssues,
          widgetName: 'ElevatedButton',
        );
        final parent = SemanticsNodeModel(
          id: '0',
          label: 'Parent Node',
          flags: {SemanticsFlag.isHeader},
          widgetName: 'Column',
        )..addChild(child);

        expect(parent.children, hasLength(1));
        expect(parent.children.first.id, equals('1'));
        expect(parent.rectDisplay, isNull);
        expect(child.rectDisplay, equals('rect: Rect.fromLTWH(0, 0, 763, 32)'));

        final copy = child.shallowCopy();
        expect(copy.id, equals('1'));
        expect(copy.label, equals('Child Node'));
        expect(copy.value, equals('Child Value'));
        expect(copy.hint, equals('Child Hint'));
        expect(copy.rect, equals(expectedRect));
        expect(
          copy.flags,
          equals({SemanticsFlag.isButton, SemanticsFlag.hasCheckedState}),
        );
        expect(copy.issues, equals(expectedIssues));
        expect(copy.widgetName, equals('ElevatedButton'));
        expect(copy.children, isEmpty);

        expect(
          SemanticsNodeModel.parseRect({
            'left': 10,
            'top': 20,
            'width': 100,
            'height': 50,
          }),
          equals(const Rect.fromLTWH(10, 20, 100, 50)),
        );
        expect(
          SemanticsNodeModel.parseRect({
            'left': 10,
            'top': 20,
            'right': 110,
            'bottom': 70,
          }),
          equals(const Rect.fromLTRB(10, 20, 110, 70)),
        );
        expect(SemanticsNodeModel.parseRect(null), isNull);
        expect(SemanticsNodeModel.parseRect('invalid'), isNull);
      },
    );

    test(
      'loadSemanticsTree sets error state when no main isolate connected',
      () async {
        final fakeServiceConnection = _NullIsolateServiceConnectionManager();
        setGlobal(ServiceConnectionManager, fakeServiceConnection);

        final testController = AccessibilityController();
        expect(testController.semanticsTreeError.value, isNull);
        await testController.loadSemanticsTree();
        expect(
          testController.semanticsTreeError.value,
          equals('Failed to load semantics tree: no connected application.'),
        );
        expect(testController.semanticsTreeLoading.value, isFalse);
        expect(testController.semanticsRoots.value, isEmpty);
        expect(testController.selectedSemanticsNode.value, isNull);
      },
    );

    test(
      'loadSemanticsTree sets error state when service extension returns error',
      () async {
        final fakeServiceManager =
            serviceConnection.serviceManager as FakeServiceManager;
        fakeServiceManager.serviceExtensionResponses[registrations
            .enableSemantics] = Response.parse(
          {},
        )!;
        fakeServiceManager.serviceExtensionResponses[registrations
            .getIssuesAndSemanticsTree] = Response.parse({
          'error': 'Semantics not enabled.',
        })!;

        final testController = AccessibilityController();
        await testController.loadSemanticsTree();

        expect(
          testController.semanticsTreeError.value,
          equals(
            'Failed to load semantics tree: Exception: Semantics not enabled.',
          ),
        );
        expect(testController.semanticsRoots.value, isEmpty);
        expect(testController.selectedSemanticsNode.value, isNull);
      },
    );

    test('loadSemanticsTree waits for the first semantics frame', () {
      final fakeServiceConnection = _NeedsFrameServiceConnectionManager(
        framesNeeded: 1,
      );
      setGlobal(ServiceConnectionManager, fakeServiceConnection);
      final testController = AccessibilityController();
      addTearDown(testController.dispose);

      fakeAsync((async) {
        unawaited(testController.loadSemanticsTree());
        async.flushMicrotasks();
        expect(testController.semanticsTreeLoading.value, isTrue);
        expect(testController.semanticsTreeError.value, isNull);

        async.elapse(const Duration(seconds: 1));
      });

      expect(testController.semanticsTreeError.value, isNull);
      expect(testController.semanticsTreeLoading.value, isFalse);
      expect(testController.semanticsRoots.value.single.label, 'Root');
      expect(fakeServiceConnection.serviceManager.treeRequests, 2);
    });

    test('loadSemanticsTree stops waiting if no frame is drawn', () {
      final fakeServiceConnection = _NeedsFrameServiceConnectionManager(
        framesNeeded: 100,
      );
      setGlobal(ServiceConnectionManager, fakeServiceConnection);
      final testController = AccessibilityController();
      addTearDown(testController.dispose);

      fakeAsync((async) {
        unawaited(testController.loadSemanticsTree());
        async.elapse(const Duration(seconds: 1));
      });

      expect(
        testController.semanticsTreeError.value,
        'Failed to load semantics tree: '
        'Exception: rootSemanticsNode is null, needs a frame.',
      );
      expect(testController.semanticsTreeLoading.value, isFalse);
      expect(fakeServiceConnection.serviceManager.treeRequests, 5);
    });

    test(
      'loadSemanticsTree parses full SemanticsNode.toJson format with multiple nodes and selects root',
      () async {
        final fakeServiceManager =
            serviceConnection.serviceManager as FakeServiceManager;
        fakeServiceManager.serviceExtensionResponses[registrations
            .enableSemantics] = Response.parse(
          {},
        )!;
        fakeServiceManager.serviceExtensionResponses[registrations
            .getIssuesAndSemanticsTree] = Response.parse({
          'data': {
            '0': {
              'id': 0,
              'label': 'Root View',
              'value': 'Main Screen',
              'hint': '',
              'tooltip': '',
              'increasedValue': '',
              'decreasedValue': '',
              'flags': ['hasEnabledState', 'isEnabled'],
              'actions': [],
              'rect': {
                'left': 0.0,
                'top': 0.0,
                'width': 390.0,
                'height': 844.0,
              },
              'transform': [
                1.0,
                0.0,
                0.0,
                0.0,
                0.0,
                1.0,
                0.0,
                0.0,
                0.0,
                0.0,
                1.0,
                0.0,
                0.0,
                0.0,
                0.0,
                1.0,
              ],
              'childrenInTraversalOrder': [1, 2],
              'childrenInHitTestOrder': [2, 1],
            },
            '1': {
              'id': 1,
              'label': 'Settings Header',
              'flags': ['isHeader'],
              'actions': [],
              'rect': {
                'left': 16.0,
                'top': 40.0,
                'width': 358.0,
                'height': 32.0,
              },
            },
            '2': {
              'id': 2,
              'label': 'Search Input',
              'value': 'Flutter',
              'hint': 'Enter search query',
              'tooltip': 'Search field',
              'flags': ['isTextField'],
              'actions': ['tap', 'setSelection'],
              'rect': {
                'left': 16.0,
                'top': 88.0,
                'width': 358.0,
                'height': 48.0,
              },
              'childrenInTraversalOrder': [3],
              'childrenInHitTestOrder': [3],
            },
            '3': {
              'id': 3,
              'label': 'Clear Text',
              'tooltip': 'Clear input content',
              'flags': ['isButton', 'hasCheckedState'],
              'actions': ['tap'],
              'rect': {
                'left': 330.0,
                'top': 96.0,
                'width': 32.0,
                'height': 32.0,
              },
            },
          },
        })!;

        final testController = AccessibilityController();
        await testController.loadSemanticsTree();

        expect(testController.semanticsRoots.value, hasLength(1));
        final root = testController.semanticsRoots.value.first;
        expect(root.id, equals('0'));
        expect(root.label, equals('Root View'));
        expect(root.value, equals('Main Screen'));
        expect(root.hint, isEmpty);
        expect(root.rect, equals(const Rect.fromLTWH(0, 0, 390, 844)));
        expect(
          root.flags,
          equals({SemanticsFlag.hasEnabledState, SemanticsFlag.isEnabled}),
        );
        expect(root.children, hasLength(2));

        // Root node is automatically selected on load
        expect(testController.selectedSemanticsNode.value, equals(root));
        expect(root.isSelected, isTrue);

        // Node 1: Settings Header
        final headerNode = root.children[0];
        expect(headerNode.id, equals('1'));
        expect(headerNode.label, equals('Settings Header'));
        expect(headerNode.rect, equals(const Rect.fromLTWH(16, 40, 358, 32)));
        expect(headerNode.flags, equals({SemanticsFlag.isHeader}));
        expect(headerNode.children, isEmpty);

        // Node 2: Search Input
        final searchNode = root.children[1];
        expect(searchNode.id, equals('2'));
        expect(searchNode.label, equals('Search Input'));
        expect(searchNode.value, equals('Flutter'));
        expect(searchNode.hint, equals('Enter search query'));
        expect(searchNode.rect, equals(const Rect.fromLTWH(16, 88, 358, 48)));
        expect(searchNode.flags, equals({SemanticsFlag.isTextField}));
        expect(searchNode.children, hasLength(1));

        // Node 3: Clear Text Button (child of Node 2)
        final clearButtonNode = searchNode.children.first;
        expect(clearButtonNode.id, equals('3'));
        expect(clearButtonNode.label, equals('Clear Text'));
        expect(
          clearButtonNode.rect,
          equals(const Rect.fromLTWH(330, 96, 32, 32)),
        );
        expect(
          clearButtonNode.flags,
          equals({SemanticsFlag.isButton, SemanticsFlag.hasCheckedState}),
        );
        expect(clearButtonNode.children, isEmpty);

        // Selecting another node updates selectedSemanticsNode and isSelected state
        testController.selectSemanticsNode(clearButtonNode);
        expect(
          testController.selectedSemanticsNode.value,
          equals(clearButtonNode),
        );
        expect(clearButtonNode.isSelected, isTrue);
        expect(root.isSelected, isFalse);
      },
    );

    test(
      'loadSemanticsTree parses flat nodes map and builds child hierarchy',
      () async {
        final fakeServiceManager =
            serviceConnection.serviceManager as FakeServiceManager;
        fakeServiceManager.serviceExtensionResponses[registrations
            .enableSemantics] = Response.parse(
          {},
        )!;
        fakeServiceManager.serviceExtensionResponses[registrations
            .getIssuesAndSemanticsTree] = Response.parse({
          'data': {
            '0': {
              'id': 0,
              'label': 'Root',
              'childrenInTraversalOrder': [1],
            },
            '1': {
              'id': 1,
              'label': 'Child full',
              'flags': ['isButton'],
            },
          },
        })!;

        final testController = AccessibilityController();
        await testController.loadSemanticsTree();

        expect(testController.semanticsRoots.value, hasLength(1));
        final root = testController.semanticsRoots.value.first;
        expect(root.id, equals('0'));
        expect(root.label, equals('Root'));
        expect(root.children, hasLength(1));
        expect(root.children.first.id, equals('1'));
        expect(root.children.first.label, equals('Child full'));
        expect(root.children.first.flags, equals({SemanticsFlag.isButton}));
      },
    );

    test(
      'loadSemanticsTree parses accessibility issues from getIssuesAndSemanticsTree',
      () async {
        final fakeServiceManager =
            serviceConnection.serviceManager as FakeServiceManager;
        fakeServiceManager.serviceExtensionResponses[registrations
            .enableSemantics] = Response.parse(
          {},
        )!;
        fakeServiceManager.serviceExtensionResponses[registrations
            .getIssuesAndSemanticsTree] = Response.parse({
          'data': {
            '0': {
              'id': 0,
              'label': 'Root',
              'childrenInTraversalOrder': [13],
            },
            '13': {
              'id': 13,
              'label': '',
              'flags': ['isButton'],
            },
          },
          'issues': [
            {
              'nodeId': 13,
              'rule': 'labeledTapTarget',
              'description':
                  'Interactive element has no label for screen readers.',
            },
          ],
        })!;

        final testController = AccessibilityController();
        await testController.loadSemanticsTree();

        expect(testController.semanticsRoots.value, hasLength(1));
        final root = testController.semanticsRoots.value.first;
        expect(root.issues, isEmpty);
        expect(root.children, hasLength(1));

        final child = root.children.first;
        expect(child.id, equals('13'));
        expect(child.issues, hasLength(1));
        expect(child.issues.first.rule, equals('labeledTapTarget'));
        expect(
          child.issues.first.description,
          equals('Interactive element has no label for screen readers.'),
        );
      },
    );

    test('dispose calls disposeSemantics', () async {
      final recordingServiceConnection = _RecordingServiceConnectionManager();
      setGlobal(ServiceConnectionManager, recordingServiceConnection);

      final testController = AccessibilityController();
      testController.dispose();
      await Future<void>.delayed(Duration.zero);

      final calls =
          (recordingServiceConnection.serviceManager
                  as _RecordingServiceManager)
              .recordedCalls;
      expect(
        calls.any((call) => call.$1 == registrations.disposeSemantics),
        isTrue,
      );
    });

    group('view metrics overrides', () {
      test('show the overrides of the app once it supports them', () async {
        fakeExtension.registry['0'] = {
          'textScaling': [
            [8, 16],
            [100, 100],
          ],
          'boldText': true,
          'highContrast': false,
        };
        expect(controller.overridesAvailable.value, isFalse);

        await fakeExtension.register();
        await pumpEventQueue();

        expect(controller.overridesAvailable.value, isTrue);
        // Like the app, the page reports the ratio of the first point.
        expect(controller.textScale.value, 2.0);
        expect(controller.boldText.value, isTrue);
        expect(controller.highContrast.value, isFalse);
      });

      test('1.0 is a text scale override', () async {
        await fakeExtension.register();
        await pumpEventQueue();

        await controller.setTextScale(1.0);
        expect(fakeExtension.registry['0'], {
          'textScaling': [
            [1, 1.0],
          ],
        });
        expect(controller.textScale.value, 1.0);
      });

      test('ignore a text scaling table without a valid first point', () async {
        fakeExtension.registry['0'] = {
          'textScaling': [
            [0, 16],
          ],
        };
        await fakeExtension.register();
        await pumpEventQueue();

        expect(controller.textScale.value, isNull);
      });

      test('setTextScale asserts a finite, non-negative factor', () {
        expect(() => controller.setTextScale(double.nan), throwsAssertionError);
        expect(() => controller.setTextScale(-1.0), throwsAssertionError);
      });
    });

    group('screen reader debugger', () {
      final extension = showSemanticsDebugger.extension;
      late FakeServiceExtensionManager extensionManager;
      late FakeIsolateManager isolateManager;

      setUp(() {
        final serviceManager = serviceConnection.serviceManager;
        extensionManager =
            serviceManager.serviceExtensionManager
                as FakeServiceExtensionManager;
        isolateManager = serviceManager.isolateManager as FakeIsolateManager;
      });

      /// Registers the extension, as the binding of a debug Flutter app does,
      /// and sends the first frame.
      Future<void> register() async {
        await extensionManager.fakeAddServiceExtension(extension);
        await extensionManager.fakeFrame();
      }

      /// Exits the main isolate, as the first half of a hot restart does. The
      /// isolate that replaces it does not show the debugger.
      void exitMainIsolate() {
        // ServiceExtensionManager starts listening to the main isolate when the
        // VM service opens, so it reacts to the isolate exiting before others.
        extensionManager.fakeMainIsolateClosed();
        isolateManager.setMainIsolate(null);
        extensionManager.extensionValueOnDevice.remove(extension);
      }

      test(
        'is unavailable until the app registers the extension and renders a frame',
        () async {
          expect(controller.screenReaderAvailable.value, isFalse);

          await extensionManager.fakeAddServiceExtension(extension);
          expect(controller.screenReaderAvailable.value, isFalse);

          await extensionManager.fakeFrame();
          expect(controller.screenReaderAvailable.value, isTrue);
          expect(controller.screenReader.value, isFalse);
        },
      );

      test('shows the debugger that the app already shows', () async {
        extensionManager.extensionValueOnDevice[extension] = true;
        await register();

        expect(controller.screenReader.value, isTrue);
      });

      test('setScreenReader shows and hides the debugger of the app', () async {
        await register();

        await controller.setScreenReader(true);
        expect(extensionManager.extensionValueOnDevice[extension], isTrue);
        expect(controller.screenReader.value, isTrue);

        await controller.setScreenReader(false);
        expect(extensionManager.extensionValueOnDevice[extension], isFalse);
        expect(controller.screenReader.value, isFalse);
      });

      test(
        'follows the changes of other tools without sending them back',
        () async {
          await register();

          extensionManager.fakeServiceExtensionStateChanged(extension, 'true');
          expect(controller.screenReader.value, isTrue);
          extensionManager.fakeServiceExtensionStateChanged(extension, 'false');
          expect(controller.screenReader.value, isFalse);

          await pumpEventQueue();
          expect(
            extensionManager.extensionValueOnDevice,
            isNot(contains(extension)),
          );
        },
      );

      test(
        'setScreenReader does nothing while the app cannot show the debugger',
        () async {
          await controller.setScreenReader(true);
          expect(controller.screenReader.value, isFalse);

          // ServiceExtensionManager would otherwise turn the debugger on once
          // the app registers the extension.
          await register();
          expect(
            extensionManager.extensionValueOnDevice,
            isNot(contains(extension)),
          );
          expect(controller.screenReader.value, isFalse);
        },
      );

      test('shows the debugger again once a hot restart is over', () async {
        await register();
        await controller.setScreenReader(true);
        final stateBeforeRestart = extensionManager.getServiceExtensionState(
          extension,
        );

        exitMainIsolate();
        expect(stateBeforeRestart.value.enabled, isFalse);
        expect(stateBeforeRestart.value.value, isNull);
        expect(controller.screenReaderAvailable.value, isFalse);
        expect(controller.screenReader.value, isFalse);

        isolateManager.setMainIsolate(
          IsolateRef(id: 'restarted_isolate', name: 'main'),
        );
        expect(
          extensionManager.getServiceExtensionState(extension),
          isNot(same(stateBeforeRestart)),
        );
        expect(controller.screenReaderAvailable.value, isFalse);
        expect(controller.screenReader.value, isFalse);

        // ServiceExtensionManager turns the debugger on again when the new
        // main isolate registers the extension.
        await register();
        expect(extensionManager.extensionValueOnDevice[extension], isTrue);
        expect(controller.screenReaderAvailable.value, isTrue);
        expect(controller.screenReader.value, isTrue);

        // The controller follows the new main isolate.
        extensionManager.fakeServiceExtensionStateChanged(extension, 'false');
        expect(controller.screenReader.value, isFalse);
      });

      test(
        'waits for the isolate that registers the extension to become the main isolate',
        () async {
          await register();
          exitMainIsolate();

          // As a real app can, the new isolate registers the extension before
          // it becomes the main isolate.
          await register();
          expect(controller.screenReaderAvailable.value, isFalse);

          isolateManager.setMainIsolate(
            IsolateRef(id: 'restarted_isolate', name: 'main'),
          );
          expect(controller.screenReaderAvailable.value, isTrue);
        },
      );

      test(
        'a hot restart ends a change that the app does not answer',
        () async {
          await register();
          // The app does not answer, as while it is paused at a breakpoint.
          extensionManager.holdCalls = true;
          var done = false;
          unawaited(
            controller.setScreenReader(true).whenComplete(() => done = true),
          );
          await pumpEventQueue();
          expect(done, isFalse);

          exitMainIsolate();
          await pumpEventQueue();
          expect(done, isTrue);
          expect(controller.screenReader.value, isFalse);

          // A change for the isolate that replaces it waits for that isolate.
          isolateManager.setMainIsolate(
            IsolateRef(id: 'restarted_isolate', name: 'main'),
          );
          await register();
          done = false;
          unawaited(
            controller.setScreenReader(true).whenComplete(() => done = true),
          );
          await pumpEventQueue();
          expect(done, isFalse);
        },
      );

      test('dispose ends a change that the app does not answer', () async {
        final disposedController = AccessibilityController()..init();
        await register();
        extensionManager.holdCalls = true;
        var done = false;
        unawaited(
          disposedController
              .setScreenReader(true)
              .whenComplete(() => done = true),
        );
        await pumpEventQueue();
        expect(done, isFalse);

        disposedController.dispose();
        await pumpEventQueue();
        expect(done, isTrue);
      });

      test('setScreenReader does nothing after dispose', () async {
        final disposedController = AccessibilityController()..init();
        await register();
        disposedController.dispose();

        await disposedController.setScreenReader(true);
        expect(
          extensionManager.extensionValueOnDevice,
          isNot(contains(extension)),
        );
      });

      test(
        'does not look up extension state while there is no main isolate',
        () {
          final recordingConnection = _RecordingServiceConnectionManager();
          final recordingExtensions =
              recordingConnection.serviceManager.serviceExtensionManager
                  as _RecordingServiceExtensionManager;
          final recordingIsolates =
              recordingConnection.serviceManager.isolateManager
                  as FakeIsolateManager;
          setGlobal(ServiceConnectionManager, recordingConnection);
          recordingIsolates.setMainIsolate(null);

          final localController = AccessibilityController()..init();
          addTearDown(localController.dispose);
          expect(recordingExtensions.stateLookups, isNot(contains(extension)));

          recordingIsolates.setMainIsolate(
            IsolateRef(id: 'first_isolate', name: 'main'),
          );
          expect(recordingExtensions.stateLookups, contains(extension));

          recordingExtensions.stateLookups.clear();
          recordingExtensions.fakeMainIsolateClosed();
          recordingIsolates.setMainIsolate(null);
          expect(recordingExtensions.stateLookups, isEmpty);
        },
      );
    });
  });
}

class _RecordingServiceConnectionManager extends FakeServiceConnectionManager {
  @override
  late final serviceManager = _RecordingServiceManager();
}

// ignore: subtype_of_sealed_class, fake for testing.
class _RecordingServiceManager extends FakeServiceManager {
  @override
  _RecordingServiceExtensionManager get serviceExtensionManager =>
      _serviceExtensionManager;
  final _serviceExtensionManager = _RecordingServiceExtensionManager();

  final recordedCalls = <(String, Map<String, dynamic>?)>[];

  @override
  Future<Response> callServiceExtensionOnMainIsolate(
    String method, {
    Map<String, dynamic>? args,
  }) async {
    recordedCalls.add((method, args));
    return serviceExtensionResponses[method] ?? Response.parse({})!;
  }
}

final class _RecordingServiceExtensionManager
    extends FakeServiceExtensionManager {
  final stateLookups = <String>[];

  @override
  ValueListenable<ServiceExtensionState> getServiceExtensionState(String name) {
    stateLookups.add(name);
    return super.getServiceExtensionState(name);
  }
}

class _NullIsolateServiceConnectionManager
    extends FakeServiceConnectionManager {
  @override
  late final serviceManager = _NullIsolateServiceManager();
}

// ignore: subtype_of_sealed_class, fake for testing.
class _NullIsolateServiceManager extends FakeServiceManager {
  @override
  late final isolateManager = _NullIsolateManager();
}

base class _NullIsolateManager extends FakeIsolateManager {
  @override
  ValueListenable<IsolateRef?> get mainIsolate =>
      ValueNotifier<IsolateRef?>(null);
}

class _NeedsFrameServiceConnectionManager extends FakeServiceConnectionManager {
  _NeedsFrameServiceConnectionManager({required this.framesNeeded});

  final int framesNeeded;

  @override
  late final _NeedsFrameServiceManager serviceManager =
      _NeedsFrameServiceManager(framesNeeded);
}

// Answers like an app that has not drawn a frame with semantics yet, for the
// first [framesNeeded] requests of the tree.
// ignore: subtype_of_sealed_class, fake for testing.
class _NeedsFrameServiceManager extends FakeServiceManager {
  _NeedsFrameServiceManager(this.framesNeeded);

  final int framesNeeded;
  int treeRequests = 0;

  @override
  Future<Response> callServiceExtensionOnMainIsolate(
    String method, {
    Map<String, dynamic>? args,
  }) async {
    if (method != registrations.getIssuesAndSemanticsTree) {
      return Response.parse({})!;
    }
    return Response.parse(
      ++treeRequests <= framesNeeded
          ? {'error': 'rootSemanticsNode is null, needs a frame.'}
          : {
              'data': {
                '0': {'id': '0', 'label': 'Root'},
              },
            },
    )!;
  }
}
