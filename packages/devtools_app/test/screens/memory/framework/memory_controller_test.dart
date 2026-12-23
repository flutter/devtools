// Copyright (c) 2024, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:convert';
import 'dart:io';

import 'package:devtools_app/devtools_app.dart';
import 'package:devtools_app/src/screens/memory/panes/diff/controller/snapshot_item.dart';
import 'package:devtools_app/src/screens/memory/shared/heap/class_filter.dart';
import 'package:devtools_app_shared/service.dart' show RootInfo;
import 'package:devtools_app_shared/utils.dart';
import 'package:devtools_test/devtools_test.dart';
import 'package:devtools_test/helpers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mockito/mockito.dart';
import 'package:vm_service/vm_service.dart';

import '../../../test_infra/scenes/memory/default.dart';

final _filter1 = ClassFilter(
  except: 'filter1',
  filterType: ClassFilterType.except,
  only: 'filter1',
);

final _filter2 = ClassFilter(
  except: 'filter2',
  filterType: ClassFilterType.except,
  only: 'filter2',
);

final classList = ClassList(
  classes: [
    ClassRef(id: 'cls/1', name: 'ClassA'),
    ClassRef(id: 'cls/2', name: 'ClassB'),
    ClassRef(id: 'cls/3', name: 'ClassC'),
    ClassRef(id: 'cls/4', name: 'Foo'),
  ],
);

Future<void> _pumpScene(WidgetTester tester, MemoryDefaultScene scene) async {
  await scene.pump(tester);
  await scene.goToDiffTab(tester);
}

// Set a wide enough screen width that we do not run into overflow.
const _windowSize = Size(2225.0, 1000.0);

void _verifyFiltersAreEqual(MemoryDefaultScene scene, [ClassFilter? filter]) {
  expect(
    scene.controller.diff.core.classFilter.value,
    equals(scene.controller.profile!.classFilter.value),
  );

  if (filter != null) {
    expect(scene.controller.diff.core.classFilter.value, equals(filter));
  }
}

void main() {
  late MemoryDefaultScene scene;
  late final CpuSamples allocationTracingProfile;

  setUpAll(() {
    final rawProfile = File(
      'test/test_infra/test_data/memory/allocation_tracing/allocation_trace.json',
    ).readAsStringSync();
    allocationTracingProfile = CpuSamples.parse(jsonDecode(rawProfile))!;
  });

  setUp(() async {
    scene = MemoryDefaultScene();
    await scene.setUp(classList: classList);
    mockConnectedApp(scene.fakeServiceConnection.serviceManager.connectedApp!);

    final mockScriptManager = MockScriptManager();
    when(
      mockScriptManager.sortedScripts,
    ).thenReturn(ValueNotifier<List<ScriptRef>>([]));
    when(
      mockScriptManager.scriptRefForUri(any),
    ).thenReturn(ScriptRef(uri: 'package:test/script.dart', id: 'script.dart'));
    setGlobal(ScriptManager, mockScriptManager);
  });

  tearDown(() {
    scene.tearDown();
  });

  testWidgetsWithWindowSize(
    '$ClassFilter is shared between diff and profile.',
    _windowSize,
    (WidgetTester tester) async {
      await _pumpScene(tester, scene);
      await scene.takeSnapshot(tester);

      _verifyFiltersAreEqual(scene);

      scene.controller.diff.derived.applyFilter(_filter1);
      _verifyFiltersAreEqual(scene, _filter1);

      scene.controller.profile!.setFilter(_filter2);
      _verifyFiltersAreEqual(scene, _filter2);
    },
  );

  testWidgetsWithWindowSize(
    'data for reviewing history does not share disposable objects',
    _windowSize,
    (WidgetTester tester) async {
      await _pumpScene(tester, scene);
      await scene.takeSnapshot(tester);

      final controller = scene.controller;
      final snapshot =
          controller.diff.core.snapshots.value.last as SnapshotDataItem;
      final offlineData = MemoryController.createOfflineData(
        controller.prepareOfflineScreenData().data,
      );
      addTearDown(() {
        offlineData.diff.dispose();
        offlineData.profile?.dispose();
        offlineData.chart.dispose();
        offlineData.trace?.dispose();
      });
      final offlineSnapshot =
          offlineData.diff.core.snapshots.value.last as SnapshotDataItem;

      expect(offlineData.diff, isNot(same(controller.diff)));
      expect(offlineData.profile, isNot(same(controller.profile)));
      expect(offlineData.chart, isNot(same(controller.chart.data)));
      expect(offlineData.trace, isNot(same(controller.trace)));
      expect(offlineSnapshot, isNot(same(snapshot)));

      // Heap graphs are not disposable, so they are passed without copying.
      await tester.runAsync(() => offlineSnapshot.process);
      expect(offlineSnapshot.heap!.graph, same(snapshot.heap!.graph));
    },
  );

  group('release memory', () {
    testWidgetsWithWindowSize('full release', _windowSize, (
      WidgetTester tester,
    ) async {
      await _pumpScene(tester, scene);

      // Add some data to the Diff view.
      await scene.takeSnapshot(tester);
      await scene.takeSnapshot(tester);

      // Add some data to the Trace view.
      await scene.goToTraceTab(tester);

      // Enable allocation tracing for one of them.
      await tester.tap(find.byType(Checkbox).first);
      await tester.pumpAndSettle();

      final tracingState = scene.controller.trace!.selection.value;
      final selectedTrace = tracingState.filteredClassList.value.firstWhere(
        (e) => e.traceAllocations,
      );
      final traceElement = find.byKey(Key(selectedTrace.clazz.id!));
      expect(traceElement, findsOneWidget);

      // Select the list item for the traced class and refresh to fetch data.
      await tester.tap(traceElement);
      await tester.pumpAndSettle();

      // Set fake sample data and refresh to populate the trace view.
      final fakeService =
          serviceConnection.serviceManager.service as FakeVmServiceWrapper;
      fakeService.allocationSamples = allocationTracingProfile;
      await tester.tap(find.text('Refresh'));
      await tester.pumpAndSettle();

      expect(scene.controller.diff.hasSnapshots, true);
      expect(scene.controller.trace!.selection.value.profiles, isNotEmpty);
      await scene.controller.releaseMemory();
      expect(scene.controller.diff.hasSnapshots, false);
      expect(scene.controller.trace!.selection.value.profiles, isEmpty);
    });

    testWidgetsWithWindowSize('partial release', _windowSize, (
      WidgetTester tester,
    ) async {
      await _pumpScene(tester, scene);

      // Add some data to the Diff view.
      await scene.takeSnapshot(tester);
      await scene.takeSnapshot(tester);
      await scene.takeSnapshot(tester);
      await scene.takeSnapshot(tester);

      // Full and partial releases are identical for the tracing functionality,
      // so we only need to check the diff behavior in this test case.
      expect(scene.controller.diff.hasSnapshots, true);
      expect(scene.controller.diff.core.snapshots.value.length, 5);
      await scene.controller.releaseMemory(partial: true);
      expect(scene.controller.diff.hasSnapshots, true);
      expect(scene.controller.diff.core.snapshots.value.length, 3);
    });

    testWidgetsWithWindowSize('succeeds with no snapshots', _windowSize, (
      WidgetTester tester,
    ) async {
      await _pumpScene(tester, scene);
      expect(scene.controller.diff.hasSnapshots, false);
      expect(scene.controller.diff.core.snapshots.value.length, 1);
      await scene.controller.releaseMemory();
      expect(scene.controller.diff.hasSnapshots, false);
      expect(scene.controller.diff.core.snapshots.value.length, 1);
    });
  });

  group('root package', () {
    for (final (rootLibrary, expectedRootPackage) in const [
      ('package:my_app/main.dart', 'package:my_app'),
      // The root library of a Dart CLI app started with `dart run` is a `file:`
      // URI, not a `package:` URI.
      ('file:///app/bin/main.dart', 'file:'),
    ]) {
      testWidgets(
        'is $expectedRootPackage when the root library is $rootLibrary',
        (WidgetTester tester) async {
          scene = MemoryDefaultScene();
          await scene.setUp(
            classList: classList,
            rootInfo: RootInfo(rootLibrary),
          );

          expect(scene.controller.trace!.rootPackage, expectedRootPackage);
        },
      );
    }
  });
}
