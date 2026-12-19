// Copyright (c) 2022, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:devtools_app_shared/ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vm_service/vm_service.dart';

import '../../../../shared/analytics/analytics.dart' as ga;
import '../../../../shared/analytics/constants.dart' as gac;
import '../../../../shared/globals.dart';
import '../../../../shared/memory/gc_stats.dart';
import '../../../../shared/primitives/byte_utils.dart';
import '../../../../shared/primitives/flutter_widgets/linked_scroll_controller.dart';
import '../../../../shared/primitives/simple_items.dart';
import '../../../../shared/primitives/utils.dart';
import '../../../../shared/table/column_widths.dart';
import '../../../../shared/table/table.dart';
import '../../../../shared/table/table_controller.dart';
import '../../../../shared/table/table_data.dart';
import '../../../../shared/ui/common_widgets.dart';
import '../../shared/heap/class_filter.dart';
import '../../shared/primitives/memory_utils.dart';
import '../../shared/primitives/simple_elements.dart';
import '../../shared/widgets/class_filter.dart';
import '../../shared/widgets/shared_memory_widgets.dart';
import 'instances.dart';
import 'model.dart';
import 'profile_pane_controller.dart';

// TODO(bkonyi): ensure data displayed in this view is included in the full
// memory page export and is serializable/deserializable.

/// The default width for columns containing *mostly* numeric data (e.g.,
/// instances, memory).
const _defaultNumberFieldWidth = 80.0;

/// The width of the pin column in the allocation profile table.
const _pinColumnWidth = 10.0;

/// The minimum width of the first column of the GC statistics table.
const _gcHeapNameColumnMinWidth = 200.0;

/// The minimum width of the class name column in the allocation profile table.
///
/// The GC statistics table is shown above the allocation profile table, and the
/// two tables scroll horizontally together. Their numeric columns have the same
/// widths, so the tables line up when the first column of the GC statistics
/// table is as wide as the pin column, the column group spacer and the class
/// name column of the allocation profile table together. Both of these first
/// columns are the only variable width columns of their tables, so they grow
/// and shrink by the same amount with the window, and these minimum widths keep
/// them lined up when the window is narrow.
const _classNameColumnMinWidth =
    _gcHeapNameColumnMinWidth - _pinColumnWidth - columnGroupSpacingWithPadding;

@visibleForTesting
const allocationProfilePinButtonKey = Key('allocation-profile-pin-button');

class _PinColumn extends ColumnData<ProfileRecord>
    implements ColumnRenderer<ProfileRecord> {
  _PinColumn({required this.controller})
    : super(
        '',
        titleTooltip: 'Pin class to the top of the table',
        fixedWidthPx: _pinColumnWidth,
        alignment: ColumnAlignment.center,
      );

  final ProfilePaneController controller;

  @override
  bool get supportsSorting => false;

  @override
  Widget build(
    BuildContext context,
    ProfileRecord item, {
    bool isRowSelected = false,
    bool isRowHovered = false,
  }) {
    if (item.isTotal) return const SizedBox.shrink();

    final pinned = item.userPinned;
    return _HoverPinButton(
      pinned: pinned,
      onPressed: () {
        ga.select(
          gac.memory,
          '${gac.MemoryEvents.profilePinClass.name}-$pinned',
        );
        controller.togglePin(item.heapClass);
      },
    );
  }

  @override
  bool? getValue(ProfileRecord _) => null;

  @override
  int compare(ProfileRecord a, ProfileRecord b) =>
      a.userPinned.boolCompare(b.userPinned);
}

class _HoverPinButton extends StatefulWidget {
  const _HoverPinButton({required this.pinned, required this.onPressed});

  final bool pinned;
  final VoidCallback onPressed;

  @override
  State<_HoverPinButton> createState() => _HoverPinButtonState();
}

class _HoverPinButtonState extends State<_HoverPinButton> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final showIcon = widget.pinned || _hovering;

    return MouseRegion(
      key: allocationProfilePinButtonKey,
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: showIcon
          ? IconButton(
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              iconSize: 18,
              icon: Icon(
                widget.pinned ? Icons.push_pin : Icons.push_pin_outlined,
              ),
              tooltip: widget.pinned ? 'Unpin class' : 'Pin class to top',
              onPressed: widget.onPressed,
            )
          : const SizedBox(width: 32, height: 32),
    );
  }
}

class _FieldClassNameColumn extends ColumnData<ProfileRecord>
    implements
        ColumnRenderer<ProfileRecord>,
        ColumnHeaderRenderer<ProfileRecord> {
  const _FieldClassNameColumn(this.classFilterData)
    : super.wide('Class', minWidthPx: _classNameColumnMinWidth);

  @override
  String? getValue(ProfileRecord dataObject) => dataObject.heapClass.className;

  // We are removing the tooltip, because it is provided by [HeapClassView].
  @override
  String getTooltip(ProfileRecord dataObject) => '';

  final ClassFilterData classFilterData;

  @override
  Widget? build(
    BuildContext context,
    ProfileRecord data, {
    bool isRowSelected = false,
    bool isRowHovered = false,
  }) {
    if (data.isTotal) return null;

    return HeapClassView(
      theClass: data.heapClass,
      showCopyButton: isRowSelected,
      copyGaItem: gac.MemoryEvents.diffClassSingleCopy.name,
      rootPackage: serviceConnection.serviceManager
          .rootInfoNow()
          .rootPackagePrefix,
    );
  }

  @override
  Widget? buildHeader(
    BuildContext context,
    Widget Function() defaultHeaderRenderer,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(child: defaultHeaderRenderer()),
        ClassFilterButton(classFilterData),
      ],
    );
  }
}

/// For more information on the Dart GC implementation, see:
/// https://medium.com/flutter/flutter-dont-fear-the-garbage-collector-d69b3ff1ca30
enum HeapGeneration {
  newSpace,
  oldSpace,
  total;

  @override
  String toString() {
    switch (this) {
      case HeapGeneration.newSpace:
        return 'New Space';
      case HeapGeneration.oldSpace:
        return 'Old Space';
      case HeapGeneration.total:
        return 'Total';
    }
  }
}

class _FieldInstanceCountColumn extends ColumnData<ProfileRecord>
    implements ColumnRenderer<ProfileRecord> {
  const _FieldInstanceCountColumn({required this.heap})
    : super(
        'Instances',
        titleTooltip: 'The number of instances of the class in the heap',
        alignment: ColumnAlignment.right,
        fixedWidthPx: _defaultNumberFieldWidth,
      );

  final HeapGeneration heap;

  @override
  int? getValue(ProfileRecord dataObject) {
    switch (heap) {
      case HeapGeneration.newSpace:
        return dataObject.newSpaceInstances;
      case HeapGeneration.oldSpace:
        return dataObject.oldSpaceInstances;
      case HeapGeneration.total:
        return dataObject.totalInstances;
    }
  }

  @override
  bool get numeric => true;

  @override
  Widget? build(
    BuildContext context,
    ProfileRecord data, {
    bool isRowSelected = false,
    bool isRowHovered = false,
  }) {
    return ProfileInstanceTableCell(
      data.heapClass,
      gac.MemoryAreas.profile,
      isSelected: isRowSelected,
      count: data.totalInstances ?? 0,
    );
  }
}

class _FieldExternalSizeColumn extends _FieldSizeColumn {
  const _FieldExternalSizeColumn({required super.heap})
    : super(
        title: 'External',
        titleTooltip:
            'Non-Dart heap allocated memory associated with a Dart object',
      );

  @override
  int? getValue(ProfileRecord dataObject) {
    switch (heap) {
      case HeapGeneration.newSpace:
        return dataObject.newSpaceExternalSize;
      case HeapGeneration.oldSpace:
        return dataObject.oldSpaceExternalSize;
      case HeapGeneration.total:
        return dataObject.totalExternalSize;
    }
  }
}

class _FieldDartHeapSizeColumn extends _FieldSizeColumn {
  _FieldDartHeapSizeColumn({required super.heap})
    : super(title: 'Dart Heap', titleTooltip: SizeType.shallow.description);

  @override
  int? getValue(ProfileRecord dataObject) {
    switch (heap) {
      case HeapGeneration.newSpace:
        return dataObject.newSpaceDartHeapSize;
      case HeapGeneration.oldSpace:
        return dataObject.oldSpaceDartHeapSize;
      case HeapGeneration.total:
        return dataObject.totalDartHeapSize;
    }
  }
}

class _FieldSizeColumn extends ColumnData<ProfileRecord> {
  const _FieldSizeColumn({
    String title = 'Total Size',
    String titleTooltip =
        "The sum of the type's total shallow memory "
        'consumption in the Dart heap and associated external (e.g., '
        'non-Dart heap) allocations',
    required this.heap,
  }) : super(
         title,
         titleTooltip: titleTooltip,
         alignment: ColumnAlignment.right,
         fixedWidthPx: _defaultNumberFieldWidth,
       );

  final HeapGeneration heap;

  @override
  int? getValue(ProfileRecord dataObject) {
    switch (heap) {
      case HeapGeneration.newSpace:
        return dataObject.newSpaceSize;
      case HeapGeneration.oldSpace:
        return dataObject.oldSpaceSize;
      case HeapGeneration.total:
        return dataObject.totalSize;
    }
  }

  @override
  String getDisplayValue(ProfileRecord dataObject) =>
      prettyPrintBytes(getValue(dataObject), includeUnit: true) ?? '';

  @override
  String getTooltip(ProfileRecord dataObject) => '${getValue(dataObject)} B';

  @override
  bool get numeric => true;
}

abstract class _GCHeapStatsColumn extends ColumnData<AdaptedProfile> {
  const _GCHeapStatsColumn(
    super.title, {
    required this.generation,
    required super.fixedWidthPx,
    super.titleTooltip,
    super.alignment,
  });

  final HeapGeneration generation;

  GCStats getGCStats(AdaptedProfile profile) {
    switch (generation) {
      case HeapGeneration.newSpace:
        return profile.newSpaceGCStats;
      case HeapGeneration.oldSpace:
        return profile.oldSpaceGCStats;
      case HeapGeneration.total:
        return profile.totalGCStats;
    }
  }
}

class _GCHeapNameColumn extends ColumnData<AdaptedProfile> {
  const _GCHeapNameColumn()
    : super.wide('', minWidthPx: _gcHeapNameColumnMinWidth);

  @override
  String? getValue(AdaptedProfile dataObject) {
    return 'GC Statistics';
  }

  @override
  bool get supportsSorting => false;
}

class _GCHeapUsageColumn extends _GCHeapStatsColumn {
  _GCHeapUsageColumn({required super.generation})
    : super(
        'Usage',
        titleTooltip: 'The current amount of memory allocated from the heap',
        alignment: ColumnAlignment.right,
        fixedWidthPx: _defaultNumberFieldWidth,
      );

  @override
  int? getValue(AdaptedProfile dataObject) {
    return getGCStats(dataObject).usage;
  }

  @override
  String getDisplayValue(AdaptedProfile dataObject) {
    return prettyPrintBytes(getValue(dataObject), includeUnit: true)!;
  }

  @override
  bool get numeric => true;
}

class _GCHeapCapacityColumn extends _GCHeapStatsColumn {
  _GCHeapCapacityColumn({required super.generation})
    : super(
        'Capacity',
        titleTooltip:
            'The current size of the heap, including unallocated memory',
        alignment: ColumnAlignment.right,
        fixedWidthPx: _defaultNumberFieldWidth,
      );

  @override
  int? getValue(AdaptedProfile dataObject) {
    return getGCStats(dataObject).capacity;
  }

  @override
  String getDisplayValue(AdaptedProfile dataObject) {
    return prettyPrintBytes(getValue(dataObject), includeUnit: true)!;
  }

  @override
  bool get numeric => true;
}

class _GCCountColumn extends _GCHeapStatsColumn {
  _GCCountColumn({required super.generation})
    : super(
        'Collections',
        titleTooltip: 'The number of garbage collections run on the heap',
        alignment: ColumnAlignment.right,
        fixedWidthPx: _defaultNumberFieldWidth,
      );

  @override
  int? getValue(AdaptedProfile dataObject) {
    return getGCStats(dataObject).collections;
  }

  @override
  bool get numeric => true;
}

class _GCLatencyColumn extends _GCHeapStatsColumn {
  _GCLatencyColumn({required super.generation})
    : super(
        'Latency',
        titleTooltip:
            'The average time taken to perform a garbage collection on the heap (ms)',
        alignment: ColumnAlignment.right,
        fixedWidthPx: _defaultNumberFieldWidth,
      );

  @override
  double? getValue(AdaptedProfile dataObject) {
    final stats = getGCStats(dataObject);
    if (stats.averageCollectionTime.isNaN) {
      return 0;
    }
    return getGCStats(dataObject).averageCollectionTime;
  }

  @override
  String getDisplayValue(AdaptedProfile dataObject) {
    return durationText(
      Duration(milliseconds: getValue(dataObject)!.toInt()),
      fractionDigits: 2,
    );
  }

  @override
  bool get numeric => true;
}

class _GCStatsTable extends StatelessWidget {
  const _GCStatsTable({
    required this.controller,
    required this.horizontalScrollControllerGroup,
  });

  static final _columnGroup = [
    ColumnGroup.fromText(title: '', range: const Range(0, 1)),
    ColumnGroup.fromText(
      title: HeapGeneration.total.toString(),
      range: const Range(1, 5),
    ),
    ColumnGroup.fromText(
      title: HeapGeneration.newSpace.toString(),
      range: const Range(5, 9),
    ),
    ColumnGroup.fromText(
      title: HeapGeneration.oldSpace.toString(),
      range: const Range(9, 13),
    ),
  ];

  static final _columns = [
    const _GCHeapNameColumn(),
    for (final generation in [
      HeapGeneration.total,
      HeapGeneration.newSpace,
      HeapGeneration.oldSpace,
    ]) ...[
      _GCHeapUsageColumn(generation: generation),
      _GCHeapCapacityColumn(generation: generation),
      _GCCountColumn(generation: generation),
      _GCLatencyColumn(generation: generation),
    ],
  ];

  final ProfilePaneController controller;

  /// Keeps this table horizontally in sync with the allocation profile table.
  final LinkedScrollControllerGroup horizontalScrollControllerGroup;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AdaptedProfile?>(
      valueListenable: controller.currentAllocationProfile,
      builder: (context, profile, _) {
        if (profile == null) {
          return const CenteredCircularProgressIndicator();
        }
        return OutlineDecoration.onlyTop(
          child: FlatTable<AdaptedProfile>(
            keyFactory: (element) => Key(element.hashCode.toString()),
            data: [profile],
            dataKey: 'gc-stats',
            columnGroups: _columnGroup,
            columns: _columns,
            defaultSortColumn: _columns.first,
            defaultSortDirection: SortDirection.ascending,
            horizontalScrollControllerGroup: horizontalScrollControllerGroup,
          ),
        );
      },
    );
  }
}

/// Displays data from an [AllocationProfile] in a tabular format, with support
/// for refreshing the data on a garbage collection (GC) event and exporting
/// [AllocationProfile]'s to a CSV formatted file.
class AllocationProfileTableView extends StatefulWidget {
  const AllocationProfileTableView({super.key, required this.controller});

  @override
  State<AllocationProfileTableView> createState() =>
      AllocationProfileTableViewState();

  final ProfilePaneController controller;
}

class AllocationProfileTableViewState
    extends State<AllocationProfileTableView> {
  static const _scrollbarHeight = 10.0;

  /// Links the horizontal scrolling of the GC statistics table and the
  /// allocation profile table, which are shown one above the other.
  final _horizontalScrollControllerGroup = LinkedScrollControllerGroup();

  @override
  void initState() {
    super.initState();
    widget.controller.init();
  }

  @override
  void didUpdateWidget(AllocationProfileTableView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      widget.controller.init();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(denseSpacing),
          child: _AllocationProfileTableControls(controller: widget.controller),
        ),
        ValueListenableBuilder<bool>(
          valueListenable: preferences.advancedDeveloperModeEnabled,
          builder: (context, advancedDeveloperModeEnabled, _) {
            if (!advancedDeveloperModeEnabled) return const SizedBox.shrink();
            return Column(
              children: [
                SizedBox(
                  // _GCStatsTable is a table with two header rows (column groups
                  // and columns) and one data row. We add a slight padding to
                  // ensure the underlying scrollable area has enough space to not
                  // display a scroll bar.
                  height:
                      defaultRowHeight +
                      defaultHeaderHeight * 2 +
                      _scrollbarHeight,
                  child: _GCStatsTable(
                    controller: widget.controller,
                    horizontalScrollControllerGroup:
                        _horizontalScrollControllerGroup,
                  ),
                ),
                const ThickDivider(),
              ],
            );
          },
        ),
        Expanded(
          child: _AllocationProfileTable(
            controller: widget.controller,
            horizontalScrollControllerGroup: _horizontalScrollControllerGroup,
          ),
        ),
      ],
    );
  }
}

class _AllocationProfileTable extends StatefulWidget {
  const _AllocationProfileTable({
    required this.controller,
    required this.horizontalScrollControllerGroup,
  });

  final ProfilePaneController controller;

  /// Keeps this table horizontally in sync with the GC statistics table.
  final LinkedScrollControllerGroup horizontalScrollControllerGroup;

  @override
  State<_AllocationProfileTable> createState() =>
      _AllocationProfileTableState();
}

class _AllocationProfileTableState extends State<_AllocationProfileTable> {
  /// List of columns displayed in advanced developer mode state.
  static final _vmModeColumnGroups = [
    ColumnGroup.fromText(title: '', range: const Range(0, 1)),
    ColumnGroup.fromText(title: '', range: const Range(1, 2)),
    ColumnGroup.fromText(
      title: HeapGeneration.total.toString(),
      range: const Range(2, 6),
    ),
    ColumnGroup.fromText(
      title: HeapGeneration.newSpace.toString(),
      range: const Range(6, 10),
    ),
    ColumnGroup.fromText(
      title: HeapGeneration.oldSpace.toString(),
      range: const Range(10, 14),
    ),
  ];

  static const _fieldSizeColumn = _FieldSizeColumn(heap: HeapGeneration.total);

  late _PinColumn _pinColumn;
  late List<ColumnData<ProfileRecord>> _columns;

  late final _advancedDeveloperModeColumns = [
    const _FieldExternalSizeColumn(heap: HeapGeneration.total),
    const _FieldInstanceCountColumn(heap: HeapGeneration.newSpace),
    const _FieldSizeColumn(heap: HeapGeneration.newSpace),
    _FieldDartHeapSizeColumn(heap: HeapGeneration.newSpace),
    const _FieldExternalSizeColumn(heap: HeapGeneration.newSpace),
    const _FieldInstanceCountColumn(heap: HeapGeneration.oldSpace),
    const _FieldSizeColumn(heap: HeapGeneration.oldSpace),
    _FieldDartHeapSizeColumn(heap: HeapGeneration.oldSpace),
    const _FieldExternalSizeColumn(heap: HeapGeneration.oldSpace),
  ];

  @override
  void initState() {
    super.initState();
    _initColumns();
  }

  @override
  void didUpdateWidget(covariant _AllocationProfileTable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _initColumns();
    }
  }

  void _initColumns() {
    _pinColumn = _PinColumn(controller: widget.controller);
    _columns = <ColumnData<ProfileRecord>>[
      _pinColumn,
      _FieldClassNameColumn(
        ClassFilterData(
          filter: widget.controller.classFilter,
          onChanged: widget.controller.setFilter,
          rootPackage: widget.controller.rootPackage,
        ),
      ),
      const _FieldInstanceCountColumn(heap: HeapGeneration.total),
      _fieldSizeColumn,
      _FieldDartHeapSizeColumn(heap: HeapGeneration.total),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AdaptedProfile?>(
      valueListenable: widget.controller.currentAllocationProfile,
      builder: (context, profile, _) {
        // TODO(bkonyi): make this an overlay so the table doesn't
        // disappear when we're retrieving new data, especially since the
        // spinner animation freezes when retrieving the profile.
        if (profile == null) {
          return const CenteredCircularProgressIndicator();
        }
        return ValueListenableBuilder<bool>(
          valueListenable: preferences.advancedDeveloperModeEnabled,
          builder: (context, advancedDeveloperModeEnabled, _) {
            return FlatTable<ProfileRecord>(
              keyFactory: (element) => Key(element.heapClass.fullName),
              data: profile.records,
              dataKey: 'allocation-profile',
              columnGroups: advancedDeveloperModeEnabled
                  ? _AllocationProfileTableState._vmModeColumnGroups
                  : null,
              columns: [
                ..._columns,
                if (advancedDeveloperModeEnabled)
                  ..._advancedDeveloperModeColumns,
              ],
              defaultSortColumn: _AllocationProfileTableState._fieldSizeColumn,
              defaultSortDirection: SortDirection.descending,
              pinBehavior: FlatTablePinBehavior.pinOriginalToTop,
              includeColumnGroupHeaders: false,
              selectionNotifier: widget.controller.selection,
              horizontalScrollControllerGroup:
                  widget.horizontalScrollControllerGroup,
            );
          },
        );
      },
    );
  }
}

class _AllocationProfileTableControls extends StatelessWidget {
  const _AllocationProfileTableControls({required this.controller});

  final ProfilePaneController controller;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _ExportAllocationProfileButton(allocationProfileController: controller),
        if (!offlineDataController.showingOfflineData.value) ...[
          const SizedBox(width: denseSpacing),
          RefreshButton(
            gaScreen: gac.memory,
            gaSelection: gac.MemoryEvents.profileRefreshManual.name,
            onPressed: controller.refresh,
          ),
          const SizedBox(width: denseSpacing),
          _RefreshOnGCToggleButton(allocationProfileController: controller),
        ],
        const SizedBox(width: denseSpacing),
        const _ProfileHelpLink(),
      ],
    );
  }
}

class _ExportAllocationProfileButton extends StatelessWidget {
  const _ExportAllocationProfileButton({
    required this.allocationProfileController,
  });

  final ProfilePaneController allocationProfileController;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AdaptedProfile?>(
      valueListenable: allocationProfileController.currentAllocationProfile,
      builder: (context, currentAllocationProfile, _) {
        return DownloadButton(
          gaScreen: gac.memory,
          gaSelection: gac.MemoryEvents.profileDownloadCsv.name,
          minScreenWidthForText: memoryControlsMinVerboseWidth,
          tooltip: 'Download allocation profile data in CSV format',
          label: 'CSV',
          onPressed: currentAllocationProfile == null
              ? null
              : () => allocationProfileController.downloadMemoryTableCsv(
                  currentAllocationProfile,
                ),
        );
      },
    );
  }
}

class _RefreshOnGCToggleButton extends StatelessWidget {
  const _RefreshOnGCToggleButton({required this.allocationProfileController});

  final ProfilePaneController allocationProfileController;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: allocationProfileController.refreshOnGc,
      builder: (context, refreshOnGc, _) {
        return DevToolsToggleButton(
          message: 'Auto-refresh on garbage collection',
          label: 'Refresh on GC',
          icon: Icons.autorenew_outlined,
          isSelected: refreshOnGc,
          onPressed: () {
            allocationProfileController.toggleRefreshOnGc();
            ga.select(
              gac.memory,
              '${gac.MemoryEvents.profileRefreshOnGc.name}-$refreshOnGc',
            );
          },
        );
      },
    );
  }
}

class _ProfileHelpLink extends StatelessWidget {
  const _ProfileHelpLink();

  @override
  Widget build(BuildContext context) {
    return HelpButtonWithDialog(
      gaScreen: gac.memory,
      gaSelection: gac.topicDocumentationButton(
        gac.MemoryEvents.profileHelp.name,
      ),
      dialogTitle: 'Memory Allocation Profile Help',
      actions: [
        MoreInfoLink(
          url: DocLinks.profile.value,
          gaScreenName: '',
          gaSelectedItemDescription: gac.topicDocumentationLink(
            gac.MemoryEvents.profileHelp.name,
          ),
        ),
      ],
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            'The allocation profile tab displays information about\n'
            'allocated objects in the Dart heap of the selected\n'
            'isolate.',
          ),
          SizedBox(height: denseSpacing),
          ClassTypeLegend(),
        ],
      ),
    );
  }
}
