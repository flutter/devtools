// Copyright (c) 2020, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';

import '../../service/service_manager.dart';
import '../../shared/primitives/trees.dart';
import '../../shared/primitives/utils.dart';
import 'panes/flutter_frames/flutter_frame_model.dart';
import 'panes/rebuild_stats/rebuild_stats_model.dart';
import 'panes/timeline_events/perfetto/tracing/model.dart';

class OfflinePerformanceData {
  OfflinePerformanceData({
    this.perfettoTraceBinary,
    this.frames = const <FlutterFrame>[],
    this.selectedFrame,
    this.rebuildCountModel,
    this.selectedTab = 0,
    double? displayRefreshRate,
  }) : displayRefreshRate = displayRefreshRate ?? defaultRefreshRate;

  factory OfflinePerformanceData.fromJson(Map<String, Object?> json_) {
    final json = _PerformanceDataJson(json_);

    final selectedFrameId = json.selectedFrameId;
    final frames = json.frames;
    final selectedFrame = frames.firstWhereOrNull(
      (frame) => frame.id == selectedFrameId,
    );

    return OfflinePerformanceData(
      perfettoTraceBinary: json.traceBinary,
      frames: frames,
      selectedFrame: selectedFrame,
      rebuildCountModel: json.rebuildCountModel,
      displayRefreshRate: json.displayRefreshRate,
      selectedTab: json.selectedTab,
    );
  }

  /// Legacy key for the Perfetto trace, stored as a JSON array of numbers.
  ///
  /// Encoding every byte as a JSON number is extremely memory intensive for
  /// large traces (see https://github.com/flutter/devtools/issues/10010), so
  /// this key is only read for backwards compatibility with files exported by
  /// older versions of DevTools. New exports use [traceBinaryBase64Key].
  static const traceBinaryKey = 'traceBinary';

  /// Key for the Perfetto trace, stored as a base64 encoded string once the
  /// data is encoded as JSON.
  ///
  /// This is intentionally a different key than [traceBinaryKey] so that older
  /// versions of DevTools, which expect a JSON array under [traceBinaryKey],
  /// treat a new file as having no trace instead of throwing a type error.
  static const traceBinaryBase64Key = 'traceBinaryBase64';
  static const rebuildCountModelKey = 'rebuildCountModel';
  static const displayRefreshRateKey = 'displayRefreshRate';
  static const flutterFramesKey = 'flutterFrames';
  static const selectedFrameIdKey = 'selectedFrameId';
  static const selectedTabKey = 'selectedTab';

  final Uint8List? perfettoTraceBinary;

  final RebuildCountModel? rebuildCountModel;

  final double displayRefreshRate;

  /// All frames currently visible in the Performance page.
  final List<FlutterFrame> frames;

  final FlutterFrame? selectedFrame;

  /// The index of the feature tab that was selected when the data was exported.
  ///
  /// This is restored when loading offline data so the user lands on the same
  /// tab they exported from.
  final int selectedTab;

  bool get isEmpty =>
      (perfettoTraceBinary == null || perfettoTraceBinary!.isEmpty) &&
      frames.isEmpty &&
      rebuildCountModel == null;

  /// The JSON serializable form of this data.
  ///
  /// The trace is stored as a [ByteData] view of [perfettoTraceBinary] rather
  /// than being encoded here, so that this method does not copy the trace.
  /// `toEncodable` converts the [ByteData] to a base64 string when the data is
  /// encoded as JSON for export.
  Map<String, Object?> toJson() => {
    traceBinaryBase64Key: perfettoTraceBinary == null
        ? null
        : ByteData.sublistView(perfettoTraceBinary!),
    flutterFramesKey: frames.map((frame) => frame.json).toList(),
    selectedFrameIdKey: selectedFrame?.id,
    displayRefreshRateKey: displayRefreshRate,
    rebuildCountModelKey: rebuildCountModel?.toJson(),
    selectedTabKey: selectedTab,
  };
}

extension type _PerformanceDataJson(Map<String, Object?> json) {
  Uint8List? get traceBinary {
    final base64Trace = json[OfflinePerformanceData.traceBinaryBase64Key];
    switch (base64Trace) {
      case final String encoded:
        return base64Decode(encoded);
      case final ByteData data:
        return Uint8List.sublistView(data);
    }

    // Files exported by older versions of DevTools store the trace as a list of
    // numbers.
    final legacyTrace = json[OfflinePerformanceData.traceBinaryKey];
    return switch (legacyTrace) {
      final List<Object?> numbers => Uint8List.fromList(numbers.cast<int>()),
      _ => null,
    };
  }

  int? get selectedFrameId =>
      json[OfflinePerformanceData.selectedFrameIdKey] as int?;

  int get selectedTab =>
      json[OfflinePerformanceData.selectedTabKey] as int? ?? 0;

  List<FlutterFrame> get frames =>
      (json[OfflinePerformanceData.flutterFramesKey] as List? ?? [])
          .cast<Map>()
          .map((f) => f.cast<String, Object?>())
          .map((f) => FlutterFrame.fromJson(f))
          .toList();

  double get displayRefreshRate =>
      (json[OfflinePerformanceData.displayRefreshRateKey] as num?)
          ?.toDouble() ??
      defaultRefreshRate;

  RebuildCountModel? get rebuildCountModel {
    final raw =
        (json[OfflinePerformanceData.rebuildCountModelKey] as Map? ?? {})
            .cast<String, Object?>();
    return raw.isNotEmpty ? RebuildCountModel.fromJson(raw) : null;
  }
}

class FlutterTimelineEvent extends TreeNode<FlutterTimelineEvent> {
  factory FlutterTimelineEvent(PerfettoTrackEvent firstTrackEvent) =>
      FlutterTimelineEvent._(
        trackEvents: [firstTrackEvent],
        type: firstTrackEvent.timelineEventType,
        timeBuilder: TimeRangeBuilder(start: firstTrackEvent.timestampMicros),
      );

  FlutterTimelineEvent._({
    required this.trackEvents,
    required this.type,
    required TimeRangeBuilder timeBuilder,
  }) : _timeBuilder = timeBuilder;

  static const rasterEventName = 'Rasterizer::DoDraw';
  static const uiEventName = 'Animator::BeginFrame';

  /// Perfetto track events associated with this [FlutterTimelineEvent].
  final List<PerfettoTrackEvent> trackEvents;

  final TimelineEventType? type;

  final TimeRangeBuilder _timeBuilder;

  /// The time range of this event.
  ///
  /// Throws if [isComplete] is false.
  TimeRange get time => _timeBuilder.build();

  /// Whether this event is complete and has received an end track event.
  bool get isComplete => _timeBuilder.canBuild;

  String? get name => trackEvents.first.name;

  int? get flutterFrameNumber => trackEvents.first.flutterFrameNumber;

  bool get isUiEvent => type == TimelineEventType.ui;
  bool get isRasterEvent => type == TimelineEventType.raster;
  bool get isShaderEvent =>
      trackEvents.first.isShaderEvent || trackEvents.last.isShaderEvent;

  void addEndTrackEvent(PerfettoTrackEvent event) {
    _timeBuilder.end = event.timestampMicros;
    trackEvents.add(event);
  }

  @override
  FlutterTimelineEvent shallowCopy() => FlutterTimelineEvent._(
    trackEvents: trackEvents.toList(),
    type: type,
    timeBuilder: _timeBuilder.copy(),
  );

  @override
  String toString() {
    final buf = StringBuffer();
    format(buf, '  ');
    return buf.toString();
  }

  void writeTrackEventsToBuffer(StringBuffer buf) {
    final begin = trackEvents.first;
    final end = trackEvents.safeLast;
    buf.writeln(begin.toString());
    for (final child in children) {
      child.writeTrackEventsToBuffer(buf);
    }
    if (end != null) {
      buf.writeln(end.toString());
    }
  }

  void format(StringBuffer buf, String indent) {
    buf.write('$indent$name');
    if (isComplete) {
      buf.write(time);
    }

    buf.writeln(' ');
    for (final child in children) {
      child.format(buf, '  $indent');
    }
  }
}

enum TimelineEventType { ui, raster, other }
