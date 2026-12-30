// Copyright (c) 2022, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:devtools_app_shared/utils.dart';
import 'package:fixnum/fixnum.dart';
import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import 'package:vm_service/vm_service.dart';
import 'package:vm_service_protos/vm_service_protos.dart';

import '../../../../shared/analytics/analytics.dart' as ga;
import '../../../../shared/analytics/constants.dart' as gac;
import '../../../../shared/analytics/metrics.dart';
import '../../../../shared/development_helpers.dart';
import '../../../../shared/globals.dart';
import '../../../../shared/primitives/byte_utils.dart';
import '../../../../shared/primitives/utils.dart';
import '../../../../shared/utils/future_work_tracker.dart';
import '../../performance_controller.dart';
import '../../performance_model.dart';
import '../../performance_utils.dart';
import '../flutter_frames/flutter_frame_model.dart';
import 'perfetto/perfetto_controller.dart';
import 'perfetto/tracing/model.dart';

final _log = Logger('timeline_events_controller');

enum EventsControllerStatus { empty, refreshing, ready }

class TimelineEventsController extends PerformanceFeatureController
    with AutoDisposeControllerMixin {
  TimelineEventsController(super.performanceController) {
    perfettoController = createPerfettoController(performanceController, this);
    addAutoDisposeListener(_refreshWorkTracker.active, () {
      final active = _refreshWorkTracker.active.value;
      if (active) {
        _status.value = EventsControllerStatus.refreshing;
      } else {
        _status.value = EventsControllerStatus.ready;
      }
    });
    traceRingBuffer = Uint8ListRingBuffer(maxSizeBytes: _traceRingBufferSize);
  }

  static const uiThreadSuffix = '.ui';
  static const rasterThreadSuffix = '.raster';
  static const platformThreadSuffix = '.platform';
  static const flutterTestThreadSuffix = '.flutter.test..ui';
  static final _refreshWorkTrackerDelay = const Duration(
    milliseconds: 500,
  ).inMicroseconds;

  /// Controller that contains business logic for the Perfetto trace viewer.
  late final PerfettoController perfettoController;

  /// The complete Perfetto timeline that DevTools has received from the VM.
  ///
  /// This returns the merged value of all the traces in [traceRingBuffer],
  /// which is periodically trimmed to preserve memory in DevTools.
  Uint8List get fullPerfettoTrace => traceRingBuffer.merged;

  /// A ring buffer containing all the Perfetto trace binaries that we have
  /// received from the VM.
  ///
  /// This ring buffer is built up by polling every [_timelinePollingInterval]
  /// and fetching new Perfetto timeline data from the VM.
  ///
  /// We use a ring buffer for this data so that the earliest entries will be
  /// removed when the total size of this queue exceeds [_traceRingBufferSize].
  /// This prevents the Performance page from causing DevTools to OOM.
  ///
  /// The bytes contained in this ring buffer are stored until the Perfetto
  /// viewer is refreshed, at which point [fullPerfettoTrace] will be called to
  /// merge all of this data into a single trace binary for the Perfetto UI to
  /// consume.
  @visibleForTesting
  late final Uint8ListRingBuffer traceRingBuffer;

  /// Size limit for [traceRingBuffer] that determines when traces should be
  /// removed from the queue.
  ///
  /// Wasm sets a size limit on byte arrays of int32 max which is specifically
  /// 1 less than 1 << 31.
  final _traceRingBufferSize = (1 << 31) - 1;

  /// Track events that we have received from the VM, but have not yet
  /// processed.
  final _unprocessedTrackEvents = <PerfettoTrackEvent>[];

  /// The collection of [TimelineEvent]s that should be linked to
  /// [FlutterFrame]s but have not yet been assigned.
  ///
  /// These timeline events are keyed by the [FlutterFrame] ID specified in the
  /// event arguments, which matches the ID for the corresponding
  /// [FlutterFrame].
  final _unassignedFlutterTimelineEvents = <int, FrameTimelineEventData>{};

  /// Stores the id of the first Flutter frame that we have timeline events for.
  int? firstWellFormedFlutterFrameId;

  /// All [PerfettoTrackDescriptorEvent]s we have received from the VM timeline.
  final _trackDescriptors = <PerfettoTrackDescriptorEvent>{};

  /// Whether the recorded timeline data is currently being processed.
  ValueListenable<EventsControllerStatus> get status => _status;
  final _status = ValueNotifier<EventsControllerStatus>(
    EventsControllerStatus.empty,
  );

  final _refreshWorkTracker = FutureWorkTracker();

  Timer? _pollingTimer;

  int _nextPollStartMicros = 0;

  /// The most recent pull of the VM timeline, if any.
  Future<void>? _latestPull;

  /// The number of requests per second that we allow for pulling the VM
  /// timeline.
  ///
  /// Passing a value of 0.5 will result in a limit of one request every two
  /// seconds.
  static const _timelinePollingRateLimit = 0.5;

  static const _timelinePollingInterval = Duration(seconds: 10);

  RateLimiter? _timelinePollingRateLimiter;

  /// Whether the connected app uses a timeline recorder, such as systrace,
  /// that does not store timeline events in the VM.
  bool _vmTimelineUnavailable = false;

  @override
  Future<void> init() async {
    perfettoController.init();

    if (!offlineDataController.showingOfflineData.value) {
      await _initForServiceConnection();
    }
  }

  @override
  void onBecomingActive() {
    perfettoController.onBecomingActive();
  }

  Future<void> _initForServiceConnection() async {
    await serviceConnection.timelineStreamManager.setDefaultTimelineStreams();

    addAutoDisposeListener(serviceConnection.serviceManager.connectedState, () {
      if (!serviceConnection.serviceManager.connectedState.value.connected) {
        _pollingTimer?.cancel();
        _timelinePollingRateLimiter?.dispose();
      }
    });

    // Load available timeline events.
    await forceRefresh();
    if (_vmTimelineUnavailable) return;

    _timelinePollingRateLimiter = RateLimiter(
      _timelinePollingRateLimit,
      _maybePullPerfettoVmTimeline,
    );

    // Poll for new timeline events.
    // We are polling here instead of listening to the timeline event stream
    // because the event stream is sending out of order and duplicate events.
    // See https://github.com/dart-lang/sdk/issues/46605.
    _pollingTimer = Timer.periodic(_timelinePollingInterval, (_) {
      _timelinePollingRateLimiter!.scheduleRequest();
    });
  }

  /// Pulls the VM timeline, unless the VM has already reported that it does
  /// not store timeline events for the connected app's recorder.
  ///
  /// The VM answers with [RPCErrorKind.kInvalidTimelineRequest] for recorders
  /// such as systrace, so that error is handled here instead of failing
  /// [init]. Any other error is rethrown.
  Future<void> _maybePullPerfettoVmTimeline() async {
    if (_vmTimelineUnavailable) return;
    try {
      await _pullPerfettoVmTimeline();
    } on RPCError catch (e) {
      if (e.code != RPCErrorKind.kInvalidTimelineRequest.code) rethrow;
      _vmTimelineUnavailable = true;
      _log.info(e.details ?? e.message);
      pushVmTimelineUnavailableWarning();
    }
  }

  /// Pulls the VM timeline events that have not been received yet.
  ///
  /// Pulls can be started by polling, [forceRefresh], and
  /// [pullLatestTimelineEvents], so each pull waits for the previous one to
  /// finish. Otherwise two pulls could request the same time range and add
  /// the same events to the trace twice.
  Future<void> _pullPerfettoVmTimeline({bool isInitialPull = false}) {
    final previousPull = _latestPull;
    return _latestPull = () async {
      if (previousPull != null) {
        // Errors from the previous pull are handled by its own caller.
        await previousPull.catchError((_) {});
      }
      await _pullPerfettoVmTimelineHelper(isInitialPull: isInitialPull);
    }();
  }

  Future<void> _pullPerfettoVmTimelineHelper({
    bool isInitialPull = false,
  }) async {
    final service = serviceConnection.serviceManager.service;
    if (service == null) return;
    final currentVmTime = await service.getVMTimelineMicros();
    debugTraceCallback(
      () => _log.info(
        '[_pullPerfettoVmTimeline] time range: '
        '($_nextPollStartMicros - ${currentVmTime.timestamp})',
      ),
    );

    late PerfettoTimeline rawPerfettoTimeline;
    if (preferences.performance.includeCpuSamplesInTimeline.value) {
      await debugTimeAsync(() async {
        await ga.timeAsync(
          gac.performance,
          gac.PerformanceEvents.getPerfettoVMTimelineWithCpuSamplesTime.name,
          asyncOperation: () async {
            rawPerfettoTimeline = await service
                .getPerfettoVMTimelineWithCpuSamplesWrapper(
                  timeOriginMicros: _nextPollStartMicros,
                  timeExtentMicros:
                      currentVmTime.timestamp! - _nextPollStartMicros,
                );
          },
        );
      }, debugName: 'VmService.getPerfettoVMTimelineWithCpuSamples');
    } else {
      await debugTimeAsync(() async {
        await ga.timeAsync(
          gac.performance,
          gac.PerformanceEvents.getPerfettoVMTimelineTime.name,
          asyncOperation: () async {
            rawPerfettoTimeline = await service.getPerfettoVMTimeline(
              timeOriginMicros: _nextPollStartMicros,
              timeExtentMicros: currentVmTime.timestamp! - _nextPollStartMicros,
            );
          },
        );
      }, debugName: 'VmService.getPerfettoVMTimeline');
    }
    _nextPollStartMicros = currentVmTime.timestamp! + 1;

    Uint8List? traceBinary;
    debugTimeSync(
      () => traceBinary = base64Decode(rawPerfettoTimeline.trace!),
      debugName: 'base64Decode perfetto trace',
    );

    _updatePerfettoTrace(traceBinary!, logWarning: isInitialPull);
  }

  void _updatePerfettoTrace(Uint8List traceBinary, {bool logWarning = true}) {
    _prepareForTraceProcessing(traceBinary, logWarning: logWarning);
    traceRingBuffer.addData(traceBinary);
  }

  void _prepareForTraceProcessing(
    Uint8List traceBinary, {
    bool logWarning = true,
  }) {
    if (!_isFlutterAppHelper()) {
      debugTraceCallback(
        () => _log.info(
          '[_prepareTraceForProcessing] not a flutter app, returning.',
        ),
      );
      return;
    }

    final trace = _traceFromBinary(traceBinary);
    final newTrackDescriptors = <PerfettoTrackDescriptorEvent>[];
    for (final packet in trace.packet) {
      if (packet.hasTrackDescriptor()) {
        final trackDescriptor = PerfettoTrackDescriptorEvent(
          packet.trackDescriptor,
        );
        final added = _trackDescriptors.add(trackDescriptor);
        if (added) {
          newTrackDescriptors.add(trackDescriptor);
        }
      }
      if (packet.hasTrackEvent()) {
        final trackEvent = PerfettoTrackEvent.fromPacket(packet);
        _unprocessedTrackEvents.add(trackEvent);
      }
    }
    updateTrackIds(newTrackDescriptors, logWarning: logWarning);
  }

  void updateTrackIds(
    List<PerfettoTrackDescriptorEvent> trackDescriptorEvents, {
    bool logWarning = false,
  }) {
    if (!_isFlutterAppHelper()) return;

    Int64? uiTrackId;
    Int64? rasterTrackId;
    Int64? flutterTestTrackId;
    for (final track in trackDescriptorEvents) {
      final name = track.name;
      final id = track.id;
      // Android: "1.ui (12652)"
      // iOS: "io.flutter.1.ui (12652)"
      // MacOS, Linux, Windows, Dream (g3): "io.flutter.ui (225695)"
      if (name.contains(uiThreadSuffix) &&
          !name.contains(flutterTestThreadSuffix)) {
        uiTrackId = id;
      }

      // Android: "1.raster (12651)"
      // iOS: "io.flutter.1.raster (12651)"
      // Linux, Windows, Dream (g3): "io.flutter.raster (12651)"
      // MacOS: Does not exist
      if (name.contains(rasterThreadSuffix)) {
        rasterTrackId = id;
      }

      // Android: "1.platform (22585)"
      // iOS: "io.flutter.1.platform (22585)"
      // MacOS, Linux, Windows, Dream (g3): "io.flutter.platform (22596)"
      // DO NOT include Flutter test thread "io.flutter.test..platform"
      if (name.contains(platformThreadSuffix) &&
          !name.contains(flutterTestThreadSuffix)) {
        // MacOS and Flutter apps with platform views do not have a .gpu
        // thread. In these cases, the "Raster" events will come on the
        // .platform thread instead.
        rasterTrackId ??= id;
      }

      if (name.contains(flutterTestThreadSuffix)) {
        flutterTestTrackId = id;
      }
    }

    if (flutterTestTrackId != null &&
        uiTrackId == null &&
        rasterTrackId == null) {
      // If the connected app is a Flutter tester device, the UI and Raster
      // events will come on the same thread / track.
      uiTrackId = flutterTestTrackId;
      rasterTrackId = flutterTestTrackId;
    }

    if (logWarning && (uiTrackId == null || rasterTrackId == null)) {
      _log.info(
        'Could not find UI track and / or Raster track from names: '
        '${trackDescriptorEvents.map((e) => e.name)}',
      );
    }
    perfettoController.processor.primeTrackIds(
      ui: uiTrackId,
      raster: rasterTrackId,
    );
  }

  Future<void> forceRefresh() async {
    await _refreshWorkTracker.track(
      _forceRefresh,
      // Await a short delay so that we can insert the refreshing message
      // overlay on top of the Perfetto UI.
      delayMicros: _refreshWorkTrackerDelay,
    );
  }

  Future<void> _forceRefresh() async {
    debugTraceCallback(() => _log.info('[forceRefresh]'));
    await _maybePullPerfettoVmTimeline();
    processTrackEvents();
    await loadPerfettoTrace();
  }

  /// Pulls any timeline events from the VM that have not been received yet.
  ///
  /// Unlike [forceRefresh], this does not reload the Perfetto trace viewer.
  Future<void> pullLatestTimelineEvents() async {
    try {
      await _pullPerfettoVmTimeline();
    } catch (e, st) {
      // Don't block the export of the data we already have.
      _log.warning('Failed to pull the latest timeline events.', e, st);
    }
  }

  void processTrackEvents() {
    if (!_isFlutterAppHelper()) {
      debugTraceCallback(
        () => _log.info('[processTrackEvents] not a flutter app, returning.'),
      );
      return;
    }

    final eventCount = _unprocessedTrackEvents.length;
    debugTraceCallback(
      () => _log.info('[processTrackEvents] count: $eventCount'),
    );

    // Process track events and time the operation for analytics.
    ga.timeSync(
      gac.performance,
      gac.PerformanceEvents.perfettoModeTraceEventProcessingTime.nameOverride!,
      syncOperation: () => perfettoController.processor.processTrackEvents(
        _unprocessedTrackEvents,
      ),
      screenMetricsProvider: () =>
          PerformanceScreenMetrics(traceEventCount: eventCount),
    );
    _unprocessedTrackEvents.clear();
  }

  Future<void> loadPerfettoTrace() async {
    await perfettoController.loadTrace(fullPerfettoTrace);
  }

  @override
  Future<void> handleSelectedFrame(FlutterFrame frame) async {
    debugTraceCallback(
      () => _log.info('[handleSelectedFrame]\n${frame.toStringVerbose()}'),
    );

    void processMoreEventsOrExitHelper({
      required FutureOr<void> Function() onProcessMore,
    }) async {
      final hasProcessedTimelineEventsForFrame = perfettoController.processor
          .hasProcessedEventsForFrame(frame.id);
      if (!hasProcessedTimelineEventsForFrame) {
        final timelineEventsUnavailable = perfettoController.processor
            .frameIsBeforeTimelineData(frame.id);
        if (timelineEventsUnavailable) {
          _maybePushNoTimelineEventsWarning();
          return;
        }
        await onProcessMore();
      }
    }

    // No need to process events again if we are in offline mode - we have
    // already processed all the available data.
    if (!offlineDataController.showingOfflineData.value) {
      processMoreEventsOrExitHelper(
        onProcessMore: () {
          debugTraceCallback(
            () => _log.info(
              '[handleSelectedFrame] no events for frame. Process all events.',
            ),
          );
          processTrackEvents();
        },
      );

      // Call this a second time to see if events for this frame have been
      // processed after calling the lighter weight [processTrackEvents] method,
      // which processes all unprocessed events that we have collected.
      processMoreEventsOrExitHelper(
        onProcessMore: () async {
          // If we still have not processed the events for this frame, force a
          // refresh to pull the latest data from the VM.
          debugTraceCallback(
            () => _log.info(
              '[handleSelectedFrame] events still not processed. Force refresh.',
            ),
          );
          await forceRefresh();

          final hasProcessedTimelineEventsForFrame = perfettoController
              .processor
              .hasProcessedEventsForFrame(frame.id);
          if (!hasProcessedTimelineEventsForFrame) {
            // At this point, we still have not processed any timeline events
            // for this Flutter frame, which means we will never have access to
            // the timeline events for [frame].
            _maybePushNoTimelineEventsWarning();
          }
        },
      );
    }

    perfettoController.scrollToTimeRange(frame.timeFromFrameTiming);
  }

  void addTimelineEvent(FlutterTimelineEvent event) {
    assert(_isFlutterAppHelper());
    _maybeAddEventToUnassignedFrame(event);
  }

  void _maybeAddEventToUnassignedFrame(FlutterTimelineEvent event) {
    final frameNumber = event.flutterFrameNumber;
    if (frameNumber != null && (event.isUiEvent || event.isRasterEvent)) {
      if (performanceController.flutterFramesController
          .hasUnassignedFlutterFrame(frameNumber)) {
        firstWellFormedFlutterFrameId = math.min(
          firstWellFormedFlutterFrameId ?? frameNumber,
          frameNumber,
        );
        performanceController.flutterFramesController.assignEventToFrame(
          frameNumber,
          event,
        );
      } else {
        final unassignedEventsForFrame = _unassignedFlutterTimelineEvents
            .putIfAbsent(frameNumber, () => FrameTimelineEventData());
        unassignedEventsForFrame.setEventFlow(event: event);
      }
    }
  }

  void maybeAddUnassignedEventsToFrame(FlutterFrame frame) {
    _maybeAddUnassignedEventToFrame(frame, TimelineEventType.ui);
    _maybeAddUnassignedEventToFrame(frame, TimelineEventType.raster);
    if (frame.isWellFormed) {
      _unassignedFlutterTimelineEvents.remove(frame.id);
    }
  }

  void _maybeAddUnassignedEventToFrame(
    FlutterFrame frame,
    TimelineEventType type,
  ) {
    final event = _unassignedFlutterTimelineEvents[frame.id]?.eventByType(type);
    if (event != null) {
      frame.setEventFlow(event);
    }
  }

  bool _isFlutterAppHelper() {
    final offlineData = performanceController.offlinePerformanceData;
    return offlineDataController.showingOfflineData.value
        ? offlineData != null && offlineData.frames.isNotEmpty
        : serviceConnection.serviceManager.connectedApp?.isFlutterAppNow ??
              false;
  }

  void _maybePushNoTimelineEventsWarning() {
    if (isActiveFeature && !_vmTimelineUnavailable) {
      pushNoTimelineEventsAvailableWarning();
    }
  }

  @override
  Future<void> setOfflineData(OfflinePerformanceData offlineData) async {
    final perfettoTraceBinary = offlineData.perfettoTraceBinary;
    if (perfettoTraceBinary != null && perfettoTraceBinary.isNotEmpty) {
      _updatePerfettoTrace(perfettoTraceBinary);
      processTrackEvents();
      await loadPerfettoTrace();
    }

    if (offlineData.selectedFrame != null) {
      perfettoController.scrollToTimeRange(
        offlineData.selectedFrame!.timeFromFrameTiming,
      );
    }
  }

  @override
  Future<void> clearData({bool partial = false}) async {
    if (partial) {
      if (traceRingBuffer.chunksLength <= 1) {
        traceRingBuffer.clear();
      } else {
        // Trim from the front so that the oldest data is removed.
        traceRingBuffer.trimToSublist(traceRingBuffer.chunksLength ~/ 2);
      }
      unawaited(loadPerfettoTrace());
    } else {
      traceRingBuffer.clear();
      _unprocessedTrackEvents.clear();
      _trackDescriptors.clear();
      _unassignedFlutterTimelineEvents.clear();
      _refreshWorkTracker.clear();
      _status.value = EventsControllerStatus.empty;
      await perfettoController.clear();
    }
  }

  @override
  void dispose() {
    _status.dispose();
    _pollingTimer?.cancel();
    _pollingTimer = null;
    _timelinePollingRateLimiter?.dispose();
    _timelinePollingRateLimiter = null;
    perfettoController.dispose();
    _refreshWorkTracker
      ..clear()
      ..dispose();
    super.dispose();
  }
}

Trace _traceFromBinary(Uint8List traceBinary) {
  late Trace trace;
  debugTimeSync(
    () => trace = Trace.fromBuffer(traceBinary),
    debugName: 'Trace.fromBuffer',
  );
  return trace;
}
