// Copyright (c) 2025, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:convert';
import 'dart:io';

import 'package:benchmark_harness/benchmark_harness.dart';
import 'package:devtools_app/src/screens/profiler/cpu_profile_model.dart';
import 'package:devtools_app/src/service/service_manager.dart';
import 'package:devtools_app_shared/utils.dart';
import 'package:devtools_test/devtools_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vm_service/vm_service.dart' as vm_service;

void main() {
  final cpuSamplesFile = File(
    'test/test_infra/test_data/cpu_profiler/cpu_samples.json',
  );
  final cpuSamplesJson = jsonDecode(cpuSamplesFile.readAsStringSync());
  final cpuSamples = vm_service.CpuSamples.parse(cpuSamplesJson)!;

  setUpAll(() {
    setGlobal(
      ServiceConnectionManager,
      FakeServiceConnectionManager(
        service: FakeServiceManager.createFakeService(),
      ),
    );
  });

  test('GenerateFromCpuSamplesBenchmark Test', () async {
    final benchmark = GenerateFromCpuSamplesBenchmark(cpuSamples: cpuSamples);
    for (var i = 1; i <= 5; i++) {
      final score = await benchmark.measure();
      expect(
        score,
        lessThan(120000),
        reason: 'Exceeded benchmark for run $i: $score',
      );
    }
  });
}

class GenerateFromCpuSamplesBenchmark extends AsyncBenchmarkBase {
  GenerateFromCpuSamplesBenchmark({required this.cpuSamples})
    : super('CpuProfileData.generateFromCpuSamples');

  final vm_service.CpuSamples cpuSamples;

  @override
  Future<void> run() async {
    await CpuProfileData.generateFromCpuSamples(
      isolateId: 'test-isolate',
      cpuSamples: cpuSamples,
    );
  }
}
