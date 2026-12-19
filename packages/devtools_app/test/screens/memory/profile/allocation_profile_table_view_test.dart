// Copyright (c) 2022, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:devtools_app/src/screens/memory/framework/memory_tabs.dart';
import 'package:devtools_app/src/screens/memory/panes/profile/model.dart';
import 'package:devtools_app/src/screens/memory/panes/profile/profile_pane_controller.dart';
import 'package:devtools_app/src/screens/memory/panes/profile/profile_view.dart';
import 'package:devtools_app/src/shared/globals.dart';
import 'package:devtools_app/src/shared/memory/gc_stats.dart';
import 'package:devtools_app/src/shared/primitives/byte_utils.dart';
import 'package:devtools_app/src/shared/primitives/utils.dart';
import 'package:devtools_app/src/shared/table/table.dart';
import 'package:devtools_test/devtools_test.dart';
import 'package:devtools_test/helpers.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../test_infra/scenes/memory/default.dart';

void main() {
  late MemoryDefaultScene scene;

  setUp(() async {
    scene = MemoryDefaultScene();
    await scene.setUp();
  });

  // Set a wide enough screen width that we do not run into overflow.
  const windowSize = Size(2225.0, 1200.0);
  //setGlobal(NotificationService, NotificationService());

  group('Allocation Profile Table', () {
    Future<void> navigateToAllocationProfile(
      WidgetTester tester,
      ProfilePaneController allocationProfileController,
    ) async {
      await tester.tap(find.byKey(MemoryScreenKeys.profileTab));
      await tester.pumpAndSettle();

      // We should have requested an allocation profile by navigating to the tab.
      expect(
        allocationProfileController.currentAllocationProfile.value,
        isNotNull,
      );
    }

    testWidgetsWithWindowSize(
      'respects Advanced Developer Mode setting',
      windowSize,
      (WidgetTester tester) async {
        await scene.pump(tester);

        final allocationProfileController = scene.controller.profile!;

        preferences.toggleAdvancedDeveloperMode(false);
        await navigateToAllocationProfile(tester, allocationProfileController);

        // Only "total" statistics are shown when Advanced Developer Mode is
        // disabled.
        expect(preferences.advancedDeveloperModeEnabled.value, isFalse);
        expect(find.text('Class'), findsOneWidget);
        expect(find.text('Instances'), findsOneWidget);
        expect(find.text('Total Size'), findsOneWidget);
        expect(find.text('Dart Heap'), findsOneWidget);
        expect(find.text('External'), findsNothing);
        expect(find.text('Old Space'), findsNothing);
        expect(find.text('New Space'), findsNothing);
        expect(find.text('Usage'), findsNothing);
        expect(find.text('Capacity'), findsNothing);
        expect(find.text('Collections'), findsNothing);
        expect(find.text('Latency'), findsNothing);

        // Enable Advanced Developer Mode to display new/old space column groups
        // as well as GC statistics.
        preferences.toggleAdvancedDeveloperMode(true);
        await tester.pumpAndSettle();

        expect(preferences.advancedDeveloperModeEnabled.value, isTrue);
        expect(find.text('Class'), findsOneWidget);
        expect(find.text('Instances'), findsNWidgets(3));
        expect(find.text('Total Size'), findsNWidgets(3));
        expect(find.text('Dart Heap'), findsNWidgets(3));
        expect(find.text('External'), findsNWidgets(3));
        expect(find.text('Total'), findsOneWidget);
        expect(find.text('Old Space'), findsOneWidget);
        expect(find.text('New Space'), findsOneWidget);
        expect(find.text('Usage'), findsNWidgets(3));
        expect(find.text('Capacity'), findsNWidgets(3));
        expect(find.text('Collections'), findsNWidgets(3));
        expect(find.text('Latency'), findsNWidgets(3));
        final currentProfile =
            allocationProfileController.currentAllocationProfile.value!;

        void checkGCStats(GCStats stats) {
          // Usage
          expect(
            find.text(
              prettyPrintBytes(stats.usage, includeUnit: true)!,
              findRichText: true,
            ),
            findsWidgets,
          );

          // Capacity
          expect(
            find.text(
              prettyPrintBytes(stats.capacity, includeUnit: true)!,
              findRichText: true,
            ),
            findsWidgets,
          );

          // Average collection time
          expect(
            find.text(
              durationText(
                Duration(milliseconds: stats.averageCollectionTime.toInt()),
                fractionDigits: 2,
              ),
              findRichText: true,
            ),
            findsWidgets,
          );

          // # of collections
          expect(
            find.text(stats.collections.toString(), findRichText: true),
            findsWidgets,
          );
        }

        checkGCStats(currentProfile.newSpaceGCStats);
        checkGCStats(currentProfile.oldSpaceGCStats);
        checkGCStats(currentProfile.totalGCStats);
      },
    );

    testWidgetsWithWindowSize('manually refreshes', windowSize, (
      WidgetTester tester,
    ) async {
      await scene.pump(tester);

      final allocationProfileController = scene.controller.profile!;
      await navigateToAllocationProfile(tester, allocationProfileController);

      // We'll clear it for now so we can tell when it's refreshed.
      allocationProfileController.clearCurrentProfile();
      await tester.pump();

      // Refresh the profile.
      await tester.tap(find.byIcon(Icons.refresh).first);
      await tester.pumpAndSettle();

      // Ensure that we have populated the current allocation profile.
      expect(
        allocationProfileController.currentAllocationProfile.value,
        isNotNull,
      );

      expect(find.text('Class'), findsOneWidget);
    });

    testWidgetsWithWindowSize('refreshes on GC', windowSize, (
      WidgetTester tester,
    ) async {
      await scene.pump(tester);

      final allocationProfileController = scene.controller.profile!;

      await navigateToAllocationProfile(tester, allocationProfileController);

      // We'll clear it for now so we can tell when it's refreshed.
      allocationProfileController.clearCurrentProfile();
      await tester.pump();

      // Emit a GC event and confirm we don't perform a refresh.
      final fakeService =
          scene.fakeServiceConnection.serviceManager.service
              as FakeVmServiceWrapper;
      fakeService.emitGCEvent();
      expect(
        allocationProfileController.currentAllocationProfile.value,
        isNull,
      );

      // Enable "Refresh on GC" functionality.
      await tester.tap(find.text('Refresh on GC').first);
      await tester.pump();

      // Emit a GC event to trigger a refresh.
      fakeService.emitGCEvent();
      // Time to refresh.
      await tester.runAsync(() => Future.delayed(const Duration(seconds: 1)));
      await tester.pumpAndSettle();

      // Ensure that we have populated the current allocation profile.
      expect(
        allocationProfileController.currentAllocationProfile.value,
        isNotNull,
      );
    });

    // Regression test for https://github.com/flutter/devtools/issues/4484.
    testWidgetsWithWindowSize('sorts correctly', windowSize, (
      WidgetTester tester,
    ) async {
      await scene.pump(tester);

      final table = find.byType(FlatTable<ProfileRecord>);
      expect(table, findsOneWidget);

      final cls = find.text('Class');
      final instances = find.text('Instances');
      final size = find.text('Total Size');
      final dartHeap = find.text('Dart Heap');

      final columns = <Finder>[cls, instances, size, dartHeap];

      for (final columnFinder in columns) {
        expect(columnFinder, findsOneWidget);
      }

      final state = tester.state<FlatTableState<ProfileRecord>>(table.first);
      var data = state.tableController.tableData.value.data;

      // Initial state should be sorted by size, largest to smallest.
      int lastValue = data.first.totalDartHeapSize;
      for (final element in data) {
        expect(element.totalDartHeapSize <= lastValue, isTrue);
        lastValue = element.totalDartHeapSize;
      }

      // Sort by size, smallest to largest.
      await tester.tap(size);
      await tester.pumpAndSettle();

      data = state.tableController.tableData.value.data;

      lastValue = data.first.totalDartHeapSize;
      for (final element in data) {
        expect(element.totalDartHeapSize >= lastValue, isTrue);
        lastValue = element.totalDartHeapSize;
      }

      // Sort by class name, alphabetically
      await tester.tap(cls);
      await tester.pumpAndSettle();

      data = state.tableController.tableData.value.data;

      String lastClassName = data.first.heapClass.className;
      for (final element in data) {
        final name = element.heapClass.className;
        expect(name.compareTo(lastClassName) >= 0, isTrue);
        lastClassName = name;
      }

      // Sort by class name, reverse alphabetical order
      await tester.tap(cls);
      await tester.pumpAndSettle();

      data = state.tableController.tableData.value.data;

      lastClassName = data.first.heapClass.className;
      for (final element in data) {
        final name = element.heapClass.className;
        expect(name.compareTo(lastClassName) <= 0, isTrue);
        lastClassName = name;
      }

      // Sort by instance count, largest to smallest.
      await tester.tap(instances);
      await tester.pumpAndSettle();

      data = state.tableController.tableData.value.data;

      lastValue = data.first.totalInstances!;
      for (final element in data) {
        if (element.isTotal) continue;
        expect(element.totalInstances! <= lastValue, isTrue);
        lastValue = element.totalInstances!;
      }

      // Sort by instance count, smallest to largest.
      await tester.tap(instances);
      await tester.pumpAndSettle();

      data = state.tableController.tableData.value.data;

      lastValue = data.first.totalInstances!;
      for (final element in data) {
        expect(element.totalInstances! >= lastValue, isTrue);
        lastValue = element.totalInstances!;
      }

      // Sort by dart heap size, largest to smallest.
      await tester.tap(dartHeap);
      await tester.pumpAndSettle();

      data = state.tableController.tableData.value.data;

      lastValue = data.first.totalDartHeapSize;
      for (final element in data) {
        final internalSize = element.totalDartHeapSize;
        expect(internalSize <= lastValue, isTrue);
        lastValue = internalSize;
      }

      // Sort by dart heap size, smallest to largest.
      await tester.tap(dartHeap);
      await tester.pumpAndSettle();

      data = state.tableController.tableData.value.data;

      lastValue = data.first.totalDartHeapSize;
      for (final element in data) {
        final internalSize = element.totalDartHeapSize;
        expect(internalSize >= lastValue, isTrue);
        lastValue = internalSize;
      }
    });

    testWidgetsWithWindowSize('pins class to top of table', windowSize, (
      WidgetTester tester,
    ) async {
      await scene.pump(tester);

      final allocationProfileController = scene.controller.profile!;
      await navigateToAllocationProfile(tester, allocationProfileController);

      final table = find.byType(FlatTable<ProfileRecord>);
      expect(table, findsOneWidget);

      final state = tester.state<FlatTableState<ProfileRecord>>(table.first);

      // "All Classes" is always pinned via [ProfileRecord.isTotal].
      expect(state.tableController.pinnedData, isNotEmpty);
      expect(
        state.tableController.pinnedData.every((record) => !record.userPinned),
        isTrue,
      );

      // Pin icons are hidden until the cell is hovered.
      final pinTargets = find.byKey(allocationProfilePinButtonKey);
      expect(pinTargets, findsWidgets);

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await tester.pump();

      await gesture.moveTo(tester.getCenter(pinTargets.first));
      await tester.pumpAndSettle();

      final pinButtons = find.byIcon(Icons.push_pin_outlined);
      expect(pinButtons, findsWidgets);

      await tester.tap(pinButtons.first);
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.push_pin), findsWidgets);
      expect(
        state.tableController.pinnedData.any((record) => record.userPinned),
        isTrue,
      );

      // Pinned class stays at the top after sorting by class name.
      await tester.tap(find.text('Class'));
      await tester.pumpAndSettle();

      final pinnedData = state.tableController.pinnedData;
      expect(pinnedData.any((record) => record.userPinned), isTrue);
    });

    // Narrow enough that both tables scroll horizontally.
    const narrowWindowSize = Size(1000.0, 1200.0);

    testWidgetsWithWindowSize(
      'GC statistics and allocation profile tables scroll horizontally together',
      narrowWindowSize,
      (WidgetTester tester) async {
        await scene.pump(tester);

        final allocationProfileController = scene.controller.profile!;
        // Start with Advanced Developer Mode off, so that turning it on below
        // changes the columns of the allocation profile table.
        preferences.toggleAdvancedDeveloperMode(false);
        await navigateToAllocationProfile(tester, allocationProfileController);
        preferences.toggleAdvancedDeveloperMode(true);
        await tester.pumpAndSettle();

        Future<void> scrollHorizontally<T>(double delta) async {
          await tester.sendEventToBinding(
            PointerScrollEvent(
              position: tester.getCenter(find.byType(FlatTable<T>)),
              scrollDelta: Offset(delta, 0),
            ),
          );
          await tester.pumpAndSettle();
        }

        ScrollPosition horizontalPosition<T>() {
          final scrollView = tester.widget<SingleChildScrollView>(
            find.descendant(
              of: find.byType(FlatTable<T>),
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is SingleChildScrollView &&
                    widget.scrollDirection == Axis.horizontal,
              ),
            ),
          );
          return scrollView.controller!.position;
        }

        final gcStatsPosition = horizontalPosition<AdaptedProfile>();
        final allocationsPosition = horizontalPosition<ProfileRecord>();
        expect(gcStatsPosition.maxScrollExtent, greaterThan(0));
        // The tables are the same width, so neither one scrolls past its end.
        expect(
          allocationsPosition.maxScrollExtent,
          gcStatsPosition.maxScrollExtent,
        );
        expect(gcStatsPosition.pixels, 0);
        expect(allocationsPosition.pixels, 0);

        // Scrolling the GC statistics table scrolls the allocation profile
        // table by the same amount.
        await scrollHorizontally<AdaptedProfile>(200);
        expect(gcStatsPosition.pixels, greaterThan(0));
        expect(allocationsPosition.pixels, gcStatsPosition.pixels);

        // And the other way around.
        final offsetBeforeScrollingBack = allocationsPosition.pixels;
        await scrollHorizontally<ProfileRecord>(-100);
        expect(allocationsPosition.pixels, lessThan(offsetBeforeScrollingBack));
        expect(gcStatsPosition.pixels, allocationsPosition.pixels);

        // The tables stay the same width when the window is resized.
        for (final width in [900.0, 1100.0]) {
          await tester.binding.setSurfaceSize(Size(width, 1200.0));
          tester.view.physicalSize = Size(width, 1200.0);
          // Wait for the debounced column resizing.
          await tester.pump(const Duration(seconds: 1));
          await tester.pumpAndSettle();
          expect(
            allocationsPosition.maxScrollExtent,
            gcStatsPosition.maxScrollExtent,
          );
        }
      },
    );
  });
}
