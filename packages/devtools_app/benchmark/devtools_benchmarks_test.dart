// Copyright 2023 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file or at https://developers.google.com/open-source/licenses/bsd.

// Note: this test was modeled after the example test from Flutter Gallery:
// https://github.com/flutter/gallery/blob/master/test_benchmarks/benchmarks_test.dart

import 'dart:io';

import 'package:collection/collection.dart';
import 'package:devtools_app/src/shared/primitives/utils.dart';
import 'package:devtools_test/helpers.dart';
import 'package:test/test.dart';
import 'package:web_benchmarks/metrics.dart';
import 'package:web_benchmarks/server.dart';

import 'test_infra/common.dart';
import 'test_infra/project_root_directory.dart';

const _isWasmScore = 'isWasm';

const _extraScores = [totalUiFrameAverage, _isWasmScore];

late StringBuffer _exceededThresholds;

/// Tests that the DevTools web benchmarks are run and reported correctly.
///
/// To run locally:
///
/// flutter test benchmark/devtools_benchmarks_test.dart
void main() {
  setUp(() {
    _exceededThresholds = StringBuffer();
  });

  tearDown(() {
    _exceededThresholds.clear();
  });

  for (final useWasm in [true, false]) {
    test(
      'Can run web benchmarks with ${useWasm ? 'WASM' : 'JS'}',
      () async {
        await _runBenchmarks(useWasm: useWasm);
      },
      timeout: const Timeout(Duration(minutes: 15)),
      retry: 0,
    );
  }
}

Future<void> _runBenchmarks({bool useWasm = false}) async {
  stdout.writeln('Starting web benchmark tests ...');

  var benchmarkPort = await _findAvailablePort(startingAt: 9999);
  var chromePort = await _findAvailablePort(startingAt: benchmarkPort + 1);

  // TODO(elliette): Retry logic can likely be removed after
  // https://github.com/flutter/flutter/issues/183335 is resolved.
  final taskResult = await retryAsync<BenchmarkResults?>(
    () async {
      try {
        logStatus(
          'Serving benchmarks (server port: $benchmarkPort, chrome port: $chromePort)',
        );
        return await serveWebBenchmark(
          benchmarkAppDirectory: projectRootDirectory(),
          entryPoint: generateBenchmarkEntryPoint(useWasm: useWasm),
          compilationOptions: useWasm
              ? const CompilationOptions.wasm()
              : const CompilationOptions.js(),
          treeShakeIcons: false,
          benchmarkPath: benchmarkPath(useWasm: useWasm),
          benchmarkServerPort: benchmarkPort,
          chromeDebugPort: chromePort,
        );
      } catch (e) {
        logStatus('Serving benchmarks failed with error: $e');
        return null;
      }
    },
    condition: (result) => result != null,
    onRetry: () async {
      logStatus('Retrying with new ports...');
      benchmarkPort = await _findAvailablePort(startingAt: chromePort + 1);
      chromePort = await _findAvailablePort(startingAt: benchmarkPort + 1);
    },
  );
  if (taskResult == null) {
    throw Exception('Failed to serve benchmarks after retries.');
  }

  stdout.writeln('Web benchmark tests finished.');

  expect(prettyPrintJson(taskResult.toJson()), isA<String>());
  expect(taskResult.scores.keys, hasLength(DevToolsBenchmark.values.length));

  for (final devToolsBenchmark in DevToolsBenchmark.values) {
    final benchmarkName = devToolsBenchmark.id;
    final expectedMetrics = expectedBenchmarkMetrics();
    const expectedComputations = BenchmarkMetricComputation.values;
    final scores = taskResult.scores[benchmarkName] ?? [];
    expect(
      scores,
      hasLength(
        expectedMetrics.length * expectedComputations.length +
            _extraScores.length,
      ),
    );

    for (final metric in expectedMetrics) {
      for (final computation in expectedComputations) {
        expect(
          scores.where(
            (score) => score.metric == _generateScoreName(metric, computation),
          ),
          hasLength(1),
        );
      }
    }

    expect(
      scores.where((score) => score.metric == totalUiFrameAverage),
      hasLength(1),
    );

    final isWasmScore = scores.firstWhereOrNull(
      (BenchmarkScore score) => score.metric == _isWasmScore,
    );
    expect(isWasmScore, isNotNull);
    expect(isWasmScore!.value, useWasm ? 1 : 0);

    _verifyScoresAgainstThresholds(devToolsBenchmark, scores, useWasm: useWasm);
  }

  final exceededThresholdsAsString = _exceededThresholds.toString();
  expect(
    exceededThresholdsAsString,
    isEmpty,
    reason:
        '[${useWasm ? 'WASM' : 'JS'} Benchmarks] The following benchmark '
        'scores exceeded their expected thresholds:'
        '\n\n$exceededThresholdsAsString',
  );
}

void _verifyScoresAgainstThresholds(
  DevToolsBenchmark devToolsBenchmark,
  List<BenchmarkScore> scores, {
  required bool useWasm,
}) {
  final identifier = '${devToolsBenchmark.id}.${useWasm ? 'wasm' : 'js'}';
  stdout.writeln('Verifying $identifier scores against expected thresholds.');
  final benchmarkThresholds = _benchmarkThresholds(/*useWasm*/);
  expect(
    benchmarkThresholds.containsKey(devToolsBenchmark),
    isTrue,
    reason: 'Missing expected thresholds for ${devToolsBenchmark.id}.',
  );
  final expectedThresholds = benchmarkThresholds[devToolsBenchmark]!;

  final scoresAsMap = Map.fromEntries([
    for (final score in scores) MapEntry(score.metric, score),
  ]);

  String exceededThresholdLine({
    required String scoreName,
    required num actualScore,
    required num threshold,
  }) {
    return '[$identifier] $scoreName was $actualScore μs, which '
        'exceeded the expected threshold, $threshold μs.';
  }

  for (final metric in [
    BenchmarkMetric.flutterFrameTotalTime,
    BenchmarkMetric.flutterFrameBuildTime,
    BenchmarkMetric.flutterFrameRasterTime,
  ]) {
    for (final computation in [
      BenchmarkMetricComputation.average,
      BenchmarkMetricComputation.p50,
      BenchmarkMetricComputation.p90,
    ]) {
      final scoreName = _generateScoreName(metric, computation);
      final score = scoresAsMap[scoreName]!.value;
      final threshold = expectedThresholds[scoreName]!;
      stdout.writeln('  $scoreName: $score μs (threshold: $threshold μs)');
      if (score > threshold) {
        _exceededThresholds.writeln(
          exceededThresholdLine(
            scoreName: scoreName,
            actualScore: score,
            threshold: threshold,
          ),
        );
      }
    }
  }
}

const _frameTimeFor60FPSInMicros = 16666.6;
// 1.5x the 60 FPS frame budget (~25 ms / 40 FPS) for total_time.p90 on the
// heavier offline screens.
const _relaxedP90FrameTimeInMicros = _frameTimeFor60FPSInMicros * 1.5;

/// Creates the expected [DevToolsBenchmark] thresholds.
///
/// Average, p50, and build/raster p90 frame times are held to the 60 FPS budget
/// ([_frameTimeFor60FPSInMicros]). Total frame time p90 on the heavier offline
/// screens uses [_relaxedP90FrameTimeInMicros] to absorb occasional tail-latency
/// jitter on CI runners without masking average/median or build/raster
/// regressions.
Map<DevToolsBenchmark, Map<String, num>> _benchmarkThresholds(
  /*bool isWasm*/
) => {
  DevToolsBenchmark.navigateThroughOfflineScreens: {
    ..._valuesForMetric(
      BenchmarkMetric.flutterFrameTotalTime,
      avg: _frameTimeFor60FPSInMicros,
      p50: _frameTimeFor60FPSInMicros,
      p90: _frameTimeFor60FPSInMicros,
    ),
    ..._valuesForMetric(
      BenchmarkMetric.flutterFrameBuildTime,
      avg: _frameTimeFor60FPSInMicros,
      p50: _frameTimeFor60FPSInMicros,
      p90: _frameTimeFor60FPSInMicros,
    ),
    ..._valuesForMetric(
      BenchmarkMetric.flutterFrameRasterTime,
      avg: _frameTimeFor60FPSInMicros,
      p50: _frameTimeFor60FPSInMicros,
      p90: _frameTimeFor60FPSInMicros,
    ),
  },
  DevToolsBenchmark.offlineCpuProfilerScreen: {
    ..._valuesForMetric(
      BenchmarkMetric.flutterFrameTotalTime,
      avg: _frameTimeFor60FPSInMicros,
      p50: _frameTimeFor60FPSInMicros,
      p90: _relaxedP90FrameTimeInMicros,
    ),
    ..._valuesForMetric(
      BenchmarkMetric.flutterFrameBuildTime,
      avg: _frameTimeFor60FPSInMicros,
      p50: _frameTimeFor60FPSInMicros,
      p90: _frameTimeFor60FPSInMicros,
    ),
    ..._valuesForMetric(
      BenchmarkMetric.flutterFrameRasterTime,
      avg: _frameTimeFor60FPSInMicros,
      p50: _frameTimeFor60FPSInMicros,
      p90: _frameTimeFor60FPSInMicros,
    ),
  },
  DevToolsBenchmark.offlinePerformanceScreen: {
    ..._valuesForMetric(
      BenchmarkMetric.flutterFrameTotalTime,
      avg: _frameTimeFor60FPSInMicros,
      p50: _frameTimeFor60FPSInMicros,
      p90: _relaxedP90FrameTimeInMicros,
    ),
    ..._valuesForMetric(
      BenchmarkMetric.flutterFrameBuildTime,
      avg: _frameTimeFor60FPSInMicros,
      p50: _frameTimeFor60FPSInMicros,
      p90: _frameTimeFor60FPSInMicros,
    ),
    ..._valuesForMetric(
      BenchmarkMetric.flutterFrameRasterTime,
      avg: _frameTimeFor60FPSInMicros,
      p50: _frameTimeFor60FPSInMicros,
      p90: _frameTimeFor60FPSInMicros,
    ),
  },
};

/// Returns a Map of benchmark score names to their expected value in micros.
Map<String, num> _valuesForMetric(
  BenchmarkMetric metric, {
  required num avg,
  required num p50,
  required num p90,
}) => {
  _generateScoreName(metric, BenchmarkMetricComputation.average): avg,
  _generateScoreName(metric, BenchmarkMetricComputation.p50): p50,
  _generateScoreName(metric, BenchmarkMetricComputation.p90): p90,
};

String _generateScoreName(
  BenchmarkMetric metric,
  BenchmarkMetricComputation computation,
) => '${metric.label}.${computation.name}';

Future<int> _findAvailablePort({required int startingAt}) async {
  int port = startingAt;
  while (!await _isPortAvailable(port)) {
    port++;
  }
  return port;
}

Future<bool> _isPortAvailable(int port) async {
  try {
    final socket = await RawSocket.connect('localhost', port);
    socket.shutdown(SocketDirection.both);
    await socket.close();
    return false;
  } on SocketException {
    return true;
  }
}
