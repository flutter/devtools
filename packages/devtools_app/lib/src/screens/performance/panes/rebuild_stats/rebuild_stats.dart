// Copyright (c) 2022, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:devtools_app_shared/service.dart';
import 'package:devtools_app_shared/ui.dart';
import 'package:devtools_app_shared/utils.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../service/service_extension_widgets.dart';
import '../../../../service/service_extensions.dart' as extensions;
import '../../../../service/vm_service_wrapper.dart';
import '../../../../shared/analytics/constants.dart' as gac;
import '../../../../shared/globals.dart';
import '../../../../shared/primitives/utils.dart';
import '../../../../shared/table/table.dart';
import '../../../../shared/table/table_data.dart';
import '../../../../shared/ui/common_widgets.dart';
import '../flutter_frames/flutter_frame_model.dart';
import 'rebuild_stats_model.dart';

@visibleForTesting
const debugModeOnlyMessage =
    'Rebuild information is not available for this frame.\n'
    'Widget rebuild counts are only available when running '
    'an app in debug mode.';

class RebuildStatsView extends StatefulWidget {
  const RebuildStatsView({
    super.key,
    required this.model,
    required this.selectedFrame,
  });

  final RebuildCountModel model;
  final ValueListenable<FlutterFrame?> selectedFrame;

  @override
  State<RebuildStatsView> createState() => _RebuildStatsViewState();
}

class _RebuildStatsViewState extends State<RebuildStatsView>
    with AutoDisposeMixin {
  var metricNames = const <String>[];
  var metrics = const <RebuildLocationStats>[];

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void didUpdateWidget(covariant RebuildStatsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.model != widget.model ||
        oldWidget.selectedFrame != widget.selectedFrame) {
      cancelListeners();
      _init();
    }
  }

  void _init() {
    addAutoDisposeListener(widget.model.locationStats, computeMetrics);
    addAutoDisposeListener(widget.selectedFrame, computeMetrics);
    computeMetrics();
  }

  void computeMetrics() {
    final names = <String>[];
    final data = <List<RebuildLocation>>[];
    final selectedFrame = widget.selectedFrame.value;

    List<RebuildLocation>? rebuildsForFrame;
    if (selectedFrame != null) {
      rebuildsForFrame = widget.model.rebuildsForFrame(selectedFrame.id);
    }
    if (rebuildsForFrame != null) {
      names.add('Selected frame');
      data.add(rebuildsForFrame);
    } else if (selectedFrame == null) {
      final rebuildsForLastFrame = widget.model.rebuildsForLastFrame;
      if (rebuildsForLastFrame != null) {
        names.add('Latest frame');
        data.add(rebuildsForLastFrame);
      }
    }

    names.add('Overall');
    data.add(widget.model.locationStats.value);

    setState(() {
      metrics = combineStats(data);
      metricNames = names;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isProfileBuild =
        serviceConnection.serviceManager.connectedApp?.isProfileBuildNow ??
        false;
    if (isProfileBuild) {
      return const CenteredMessage(message: debugModeOnlyMessage);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OutlineDecoration.onlyBottom(
          child: Padding(
            padding: const EdgeInsets.all(denseSpacing),
            child: Row(
              children: [
                ClearButton(
                  gaScreen: gac.performance,
                  gaSelection: gac.PerformanceEvents.clearRebuildStats.name,
                  onPressed: widget.model.clearAllCounts,
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: denseSpacing,
                    ),
                    child: ServiceExtensionCheckbox(
                      serviceExtension: extensions.countWidgetBuilds,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: ValueListenableBuilder<ServiceExtensionState>(
            valueListenable: serviceConnection
                .serviceManager
                .serviceExtensionManager
                .getServiceExtensionState(
                  extensions.countWidgetBuilds.extension,
                ),
            builder: (context, state, _) {
              if (metrics.isEmpty && !state.enabled) {
                return const Center(
                  child: Text(
                    'Count widget builds must be enabled to see data.',
                  ),
                );
              }
              if (metrics.isEmpty) {
                return const Center(
                  child: Text('Interact with the app to trigger rebuilds.'),
                ); // No data to display but there should be data soon.
              }
              return RebuildTable(
                key: const Key('Rebuild Table'),
                metricNames: metricNames,
                metrics: metrics,
                includeBorder: false,
              );
            },
          ),
        ),
      ],
    );
  }
}

class RebuildTable extends StatefulWidget {
  const RebuildTable({
    super.key,
    required this.metricNames,
    required this.metrics,
    this.includeBorder = true,
  });

  final List<String> metricNames;
  final List<RebuildLocationStats> metrics;
  final bool includeBorder;

  @override
  State<RebuildTable> createState() => _RebuildTableState();
}

class _RebuildTableState extends State<RebuildTable> {
  SortDirection sortDirection = SortDirection.descending;

  /// Cache of columns so we don't confuse the Table by returning different
  /// column objects for the same column.
  final _columnCache = <String, _RebuildCountColumn>{};

  VmServiceWrapper? get _service => serviceConnection.serviceManager.service;

  List<_RebuildCountColumn> get _metricsColumns {
    final columns = <_RebuildCountColumn>[];
    for (var i = 0; i < widget.metricNames.length; i++) {
      final name = widget.metricNames[i];
      var cached = _columnCache[name];
      if (cached == null || cached.metricIndex != i) {
        cached = _RebuildCountColumn(name, i);
        _columnCache[name] = cached;
      }
      columns.add(cached);
    }
    return columns;
  }

  static const _widgetColumn = _WidgetColumn();
  static const _locationColumn = _LocationColumn();

  List<ColumnData<RebuildLocationStats>> get _columns => [
    _widgetColumn,
    ..._metricsColumns,
    _locationColumn,
  ];

  @override
  Widget build(BuildContext context) {
    final table = FlatTable<RebuildLocationStats>(
      dataKey: 'RebuildMetricsTable',
      columns: _columns,
      data: widget.metrics,
      keyFactory: (RebuildLocationStats location) =>
          ValueKey<String?>('${location.location.id}'),
      defaultSortColumn: _metricsColumns.first,
      defaultSortDirection: sortDirection,
      onItemSelected: (item) async {
        final location = item?.location;
        if (location?.fileUriString != null) {
          await _service?.navigateToCode(
            fileUriString: location?.fileUriString ?? '',
            line: location?.line ?? 0,
            column: location?.column ?? 0,
            source: 'devtools.rebuildStats',
          );
        }
      },
    );
    return widget.includeBorder ? OutlineDecoration(child: table) : table;
  }
}

class _WidgetColumn extends ColumnData<RebuildLocationStats> {
  const _WidgetColumn() : super('Widget', fixedWidthPx: 200);

  @override
  String getValue(RebuildLocationStats dataObject) {
    return dataObject.location.name ?? '<unknown>';
  }
}

class _LocationColumn extends ColumnData<RebuildLocationStats> {
  const _LocationColumn() : super.wide('Location');

  @override
  String getValue(RebuildLocationStats dataObject) {
    final fileUriString = dataObject.location.fileUriString;
    if (fileUriString == null) {
      return '<resolving location>';
    }

    return '${fileNameFromUri(fileUriString)}:${dataObject.location.line}';
  }

  @override
  String getTooltip(RebuildLocationStats dataObject) {
    if (dataObject.location.fileUriString == null) {
      return '<resolving location>';
    }

    return '${dataObject.location.fileUriString}:${dataObject.location.line}';
  }
}

class _RebuildCountColumn extends ColumnData<RebuildLocationStats> {
  _RebuildCountColumn(super.name, this.metricIndex) : super(fixedWidthPx: 130);

  final int metricIndex;

  @override
  bool get numeric => true;

  @override
  int getValue(RebuildLocationStats dataObject) =>
      dataObject.buildCounts[metricIndex];
}
