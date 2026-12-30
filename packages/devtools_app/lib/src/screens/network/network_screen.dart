// Copyright (c) 2019, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:async';

import 'package:devtools_app_shared/ui.dart';
import 'package:devtools_app_shared/utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../shared/analytics/analytics.dart' as ga;
import '../../shared/analytics/constants.dart' as gac;
import '../../shared/config_specific/copy_to_clipboard/copy_to_clipboard.dart';
import '../../shared/config_specific/import_export/import_export.dart';
import '../../shared/framework/screen.dart';
import '../../shared/globals.dart';
import '../../shared/http/curl_command.dart';
import '../../shared/http/http_request_data.dart';
import '../../shared/primitives/utils.dart';
import '../../shared/table/table.dart';
import '../../shared/table/table_data.dart';
import '../../shared/ui/common_widgets.dart';
import '../../shared/ui/file_import.dart';
import '../../shared/ui/filter.dart';
import '../../shared/ui/search.dart';
import '../../shared/ui/utils.dart';
import 'network_controller.dart';
import 'network_model.dart';
import 'network_request_inspector.dart';
import 'utils/http_utils.dart';

class NetworkScreen extends Screen {
  NetworkScreen() : super.fromMetaData(ScreenMetaData.network);

  static final id = ScreenMetaData.network.id;

  @override
  String get docPageId => screenId;

  @override
  Widget buildScreenBody(BuildContext context) => const NetworkScreenBody();

  @override
  Widget buildDisconnectedScreenBody(BuildContext context) {
    return const DisconnectedNetworkScreenBody();
  }

  @override
  Widget? buildStatus(BuildContext context) {
    final connected =
        serviceConnection.serviceManager.connectedState.value.connected &&
        serviceConnection.serviceManager.connectedAppInitialized;
    if (!connected && !offlineDataController.showingOfflineData.value) {
      // Do not show status for the Network screen when showing the disconnected
      // body.
      return null;
    }

    final networkController = screenControllers.lookup<NetworkController>();
    final color = Theme.of(context).colorScheme.onPrimary;
    return MultiValueListenableBuilder(
      listenables: [networkController.requests, networkController.filteredData],
      builder: (context, values, child) {
        final networkRequests = values.first as List<NetworkRequest>;
        final filteredRequests = values.second as List<NetworkRequest>;
        final filteredCount = filteredRequests.length;
        final totalCount = networkRequests.length;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                'Showing ${nf.format(filteredCount)} of '
                '${nf.format(totalCount)} '
                '${pluralize('request', totalCount)}',
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: denseSpacing),
            child!,
          ],
        );
      },
      child: ValueListenableBuilder<bool>(
        valueListenable: networkController.recordingNotifier,
        builder: (context, recording, _) {
          return SizedBox(
            width: smallProgressSize,
            height: smallProgressSize,
            child: recording
                ? SmallCircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(color),
                  )
                : const SizedBox(),
          );
        },
      ),
    );
  }
}

class DisconnectedNetworkScreenBody extends StatelessWidget {
  const DisconnectedNetworkScreenBody({super.key});

  static const importInstructions =
      'Open a network data file that was previously saved from DevTools.';

  @override
  Widget build(BuildContext context) {
    return FileImportContainer(
      instructions: importInstructions,
      actionText: 'Load data',
      gaScreen: gac.network,
      gaSelectionImport: gac.PerformanceEvents.openDataFile.name,
      gaSelectionAction: gac.PerformanceEvents.loadDataFromFile.name,
      onAction: (jsonFile) {
        Provider.of<ImportController>(
          context,
          listen: false,
        ).importData(jsonFile, expectedScreenId: NetworkScreen.id);
      },
    );
  }
}

class NetworkScreenBody extends StatefulWidget {
  const NetworkScreenBody({super.key});

  @override
  State<StatefulWidget> createState() => _NetworkScreenBodyState();
}

class _NetworkScreenBodyState extends State<NetworkScreenBody>
    with AutoDisposeMixin {
  late NetworkController controller;

  @override
  void initState() {
    super.initState();
    ga.screen(NetworkScreen.id);
    controller = screenControllers.lookup<NetworkController>();
  }

  @override
  void dispose() {
    unawaited(controller.stopRecording());
    // TODO(kenz): this won't work well if we eventually have multiple clients
    // that want to listen to network data.
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        OfflineAwareControls(
          controlsBuilder: (offline) =>
              _NetworkProfilerControls(offline: offline),
          gaScreen: gac.network,
        ),
        const SizedBox(height: intermediateSpacing),
        const Expanded(child: _NetworkProfilerBody()),
      ],
    );
  }
}

/// The row of controls that control the Network profiler (e.g., record, pause,
/// clear, search, filter, etc.).
class _NetworkProfilerControls extends StatefulWidget {
  const _NetworkProfilerControls({required this.offline});

  static const _includeTextWidth = 810.0;

  final bool offline;

  @override
  State<_NetworkProfilerControls> createState() =>
      _NetworkProfilerControlsState();
}

class _NetworkProfilerControlsState extends State<_NetworkProfilerControls>
    with AutoDisposeMixin {
  late NetworkController controller;

  bool _recording = false;

  // The search and filter fields move between rows as the screen width
  // crosses the responsive breakpoints below. The stable keys keep each
  // field's state (text, selection, and focus) attached to the field when it
  // is reparented to a different row in the same frame.
  final _searchFieldKey = GlobalKey(debugLabel: 'networkSearchField');
  final _filterFieldKey = GlobalKey(debugLabel: 'networkFilterField');

  @override
  void initState() {
    super.initState();
    controller = screenControllers.lookup<NetworkController>();
    _recording = controller.recordingNotifier.value;
    addAutoDisposeListener(controller.recordingNotifier, () {
      setState(() {
        _recording = controller.recordingNotifier.value;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.offline) {
      return const SizedBox.shrink();
    }

    final screenWidth = ScreenSize(context).width;
    // The search field's navigation controls and the filter field's prefix and
    // suffix controls need more width than is left beside the other controls
    // on narrow screens. Below [MediaSize.s] the filter field moves to its own
    // row, and below [MediaSize.xs] the search field does too. The threshold
    // for the filter row is [MediaSize.s] because the filter field's suffix
    // controls overflowed by 16 pixels at a 600 pixel width.
    final searchOnOwnRow = screenWidth <= MediaSize.xs;
    final filterOnOwnRow = screenWidth <= MediaSize.s;
    final searchField = SearchField<NetworkController>(
      key: _searchFieldKey,
      searchController: controller,
      searchFieldWidth: screenWidth <= MediaSize.xs
          ? defaultSearchFieldWidth
          : wideSearchFieldWidth,
    );
    final filterField = StandaloneFilterField<NetworkRequest>(
      key: _filterFieldKey,
      controller: controller,
      filteredItem: 'request',
    );
    return Column(
      children: [
        Row(
          children: [
            StartStopRecordingButton(
              recording: _recording,
              onPressed: () async =>
                  await controller.togglePolling(!_recording),
              tooltipOverride: _recording
                  ? 'Stop recording network traffic'
                  : 'Resume recording network traffic',
              minScreenWidthForText: double.infinity,
              gaScreen: gac.network,
              gaSelection: _recording ? gac.pause : gac.resume,
            ),
            const SizedBox(width: denseSpacing),
            ClearButton(
              minScreenWidthForText: _NetworkProfilerControls._includeTextWidth,
              gaScreen: gac.network,
              gaSelection: gac.clear,
              onPressed: controller.clear,
            ),
            const SizedBox(width: denseSpacing),
            // TODO(kenz): fix focus issue when state is refreshed
            if (searchOnOwnRow)
              const Spacer()
            else
              Expanded(child: searchField),
            if (!filterOnOwnRow) ...[
              const SizedBox(width: denseSpacing),
              Expanded(child: filterField),
            ],
            const SizedBox(width: denseSpacing),
            OpenSaveButtonGroup(
              screenId: ScreenMetaData.network.id,
              saveFormats: const [SaveFormat.devtools, SaveFormat.har],
              gaItemForSaveFormatSelection: (SaveFormat format) =>
                  switch (format) {
                    SaveFormat.devtools => gac.saveFile,
                    SaveFormat.har => gac.NetworkEvent.downloadAsHar.name,
                  },
              onSave: (SaveFormat format) async {
                switch (format) {
                  case SaveFormat.devtools:
                    await controller.fetchFullDataBeforeExport();
                    controller.exportData();
                  case SaveFormat.har:
                    await controller.exportAsHarFile();
                }
              },
            ),
          ],
        ),
        // On narrow screens, place the search and filter fields on their own
        // rows so that each has enough space for its navigation, prefix, and
        // suffix controls without overflowing.
        if (searchOnOwnRow)
          Padding(
            padding: const EdgeInsets.only(top: denseSpacing),
            child: Row(children: [Expanded(child: searchField)]),
          ),
        if (filterOnOwnRow)
          Padding(
            padding: const EdgeInsets.only(top: denseSpacing),
            child: filterField,
          ),
        if (!_recording)
          const Padding(
            padding: EdgeInsets.only(top: intermediateSpacing),
            child: _RecordingPausedBanner(),
          ),
      ],
    );
  }
}

class _RecordingPausedBanner extends StatelessWidget {
  const _RecordingPausedBanner();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: densePadding,
          horizontal: denseSpacing,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Network traffic recording is paused. Click the resume button '
                'to continue.',
                style: theme.regularTextStyle.copyWith(
                  color: theme.colorScheme.onSecondaryContainer,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NetworkProfilerBody extends StatelessWidget {
  const _NetworkProfilerBody();

  @override
  Widget build(BuildContext context) {
    final controller = screenControllers.lookup<NetworkController>();
    final splitAxis = SplitPane.axisFor(context, 1.0);
    return SplitPane(
      initialFractions: splitAxis == Axis.horizontal ? [0.6, 0.4] : [0.5, 0.5],
      minSizes: const [200, 200],
      axis: splitAxis,
      children: [
        ValueListenableBuilder<List<NetworkRequest>>(
          valueListenable: controller.filteredData,
          builder: (context, filteredRequests, _) {
            return NetworkRequestsTable(requests: filteredRequests);
          },
        ),
        const NetworkRequestInspector(),
      ],
    );
  }
}

class NetworkRequestsTable extends StatelessWidget {
  const NetworkRequestsTable({super.key, required this.requests});

  static const methodColumn = MethodColumn();
  static final addressColumn = AddressColumn();
  static const statusColumn = StatusColumn();
  static const typeColumn = TypeColumn();
  static const durationColumn = DurationColumn();
  static const responseSizeColumn = ResponseSizeColumn();
  static final timestampColumn = TimestampColumn();
  static const actionsColumn = ActionsColumn();
  static final columns = <ColumnData<NetworkRequest>>[
    methodColumn,
    addressColumn,
    statusColumn,
    typeColumn,
    durationColumn,
    responseSizeColumn,
    timestampColumn,
    actionsColumn,
  ];

  final List<NetworkRequest> requests;

  @override
  Widget build(BuildContext context) {
    final networkController = screenControllers.lookup<NetworkController>();
    return RoundedOutlinedBorder(
      clip: true,
      child: SearchableFlatTable<NetworkRequest>(
        searchController: networkController,
        keyFactory: (NetworkRequest data) => ValueKey<NetworkRequest>(data),
        data: requests,
        dataKey: 'network-requests',
        autoScrollContent: true,
        columns: columns,
        selectionNotifier: networkController.selectedRequest,
        defaultSortColumn: timestampColumn,
        defaultSortDirection: SortDirection.ascending,
        onItemSelected: (item) {
          if (item is DartIOHttpRequestData) {
            unawaited(item.getFullRequestData());
            networkController.resetDropDown();
          }
        },
      ),
    );
  }
}

class ResponseSizeColumn extends ColumnData<NetworkRequest> {
  const ResponseSizeColumn()
    : super('Size', alignment: ColumnAlignment.right, fixedWidthPx: 90);

  @override
  int? getValue(NetworkRequest dataObject) => dataObject.responseBytes;

  @override
  String getDisplayValue(NetworkRequest dataObject) {
    final bytes = dataObject.responseBytes;
    return bytes != null ? formatBytes(bytes) : '-';
  }
}

class AddressColumn extends ColumnData<NetworkRequest>
    implements ColumnRenderer<NetworkRequest> {
  AddressColumn()
    : super.wide(
        'Address',
        minWidthPx: isEmbedded() ? 100 : 150.0,
        showTooltip: true,
      );

  @override
  String getValue(NetworkRequest dataObject) {
    return dataObject.uri;
  }

  @override
  Widget build(
    BuildContext context,
    NetworkRequest data, {
    bool isRowSelected = false,
    bool isRowHovered = false,
  }) {
    final value = getDisplayValue(data);
    return Text(
      value,
      maxLines: 1,
      style: const TextStyle(overflow: TextOverflow.ellipsis),
    );
  }
}

class MethodColumn extends ColumnData<NetworkRequest> {
  const MethodColumn() : super('Method', fixedWidthPx: 60);

  @override
  String getValue(NetworkRequest dataObject) {
    return dataObject.method;
  }
}

class ActionsColumn extends ColumnData<NetworkRequest>
    implements ColumnRenderer<NetworkRequest> {
  const ActionsColumn()
    : super('', fixedWidthPx: 32, alignment: ColumnAlignment.right);

  @override
  bool get supportsSorting => false;

  @override
  bool get includeHeader => false;

  @override
  String getValue(NetworkRequest dataObject) {
    return '';
  }

  @override
  Widget build(
    BuildContext context,
    NetworkRequest data, {
    bool isRowSelected = false,
    bool isRowHovered = false,
  }) {
    // Only show the actions button when there are options and the row is
    // currently selected.
    if (data is! DartIOHttpRequestData || !isRowSelected) {
      return const SizedBox.shrink();
    }

    return ContextMenuButton(
      menuChildren: [
        MenuItemButton(
          child: const Text('Copy as URL'),
          onPressed: () {
            unawaited(
              copyToClipboard(
                data.uri,
                successMessage: 'Copied the URL to the clipboard',
              ),
            );
          },
        ),
        MenuItemButton(
          child: const Text('Copy as cURL'),
          onPressed: () {
            unawaited(_copyAsCurl(data));
          },
        ),
      ],
    );
  }

  Future<void> _copyAsCurl(DartIOHttpRequestData data) async {
    try {
      await data.getFullRequestData();
    } catch (_) {
      // Ignore errors fetching full data so we can still attempt to copy
      // the partial request data we already have.
    }
    await copyToClipboard(
      CurlCommand.from(data).toString(),
      successMessage: 'Copied the cURL command to the clipboard',
    );
  }
}

class StatusColumn extends ColumnData<NetworkRequest>
    implements ColumnRenderer<NetworkRequest> {
  const StatusColumn()
    : super(
        'Status',
        alignment: ColumnAlignment.right,
        headerAlignment: TextAlign.right,
        fixedWidthPx: 50,
      );

  @override
  String? getValue(NetworkRequest dataObject) {
    return dataObject.status;
  }

  @override
  String getDisplayValue(NetworkRequest dataObject) {
    return dataObject.status == null ? '--' : dataObject.status.toString();
  }

  @override
  Widget build(
    BuildContext context,
    NetworkRequest data, {
    bool isRowSelected = false,
    bool isRowHovered = false,
  }) {
    final theme = Theme.of(context);
    return Text(
      getDisplayValue(data),
      style: data.didFail
          ? TextStyle(color: theme.colorScheme.error)
          : theme.regularTextStyle,
    );
  }
}

class TypeColumn extends ColumnData<NetworkRequest> {
  const TypeColumn()
    : super(
        'Type',
        alignment: ColumnAlignment.right,
        headerAlignment: TextAlign.right,
        fixedWidthPx: 50,
      );

  @override
  String getValue(NetworkRequest dataObject) {
    return dataObject.type;
  }

  @override
  String getDisplayValue(NetworkRequest dataObject) {
    return dataObject.type;
  }
}

class DurationColumn extends ColumnData<NetworkRequest> {
  const DurationColumn()
    : super(
        'Duration',
        alignment: ColumnAlignment.right,
        headerAlignment: TextAlign.right,
        fixedWidthPx: 75,
      );

  @override
  int? getValue(NetworkRequest dataObject) {
    return dataObject.duration?.inMilliseconds;
  }

  @override
  String getDisplayValue(NetworkRequest dataObject) {
    final ms = getValue(dataObject);
    return ms == null
        ? 'Pending'
        : durationText(Duration(milliseconds: ms), fractionDigits: 0);
  }
}

class TimestampColumn extends ColumnData<NetworkRequest> {
  TimestampColumn()
    : super(
        'Timestamp',
        alignment: ColumnAlignment.right,
        headerAlignment: TextAlign.right,
        fixedWidthPx: 115,
      );

  @override
  DateTime? getValue(NetworkRequest dataObject) {
    return dataObject.startTimestamp;
  }

  @override
  String getDisplayValue(NetworkRequest dataObject) {
    return formatDateTime(dataObject.startTimestamp!);
  }
}
