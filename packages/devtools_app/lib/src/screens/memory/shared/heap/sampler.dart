// Copyright (c) 2023, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:collection/collection.dart';
import 'package:vm_service/vm_service.dart';

import '../../../../shared/analytics/analytics.dart' as ga;
import '../../../../shared/analytics/constants.dart' as gac;
import '../../../../shared/globals.dart';
import '../../../../shared/memory/class_name.dart';
import '../../../../shared/memory/classes.dart';
import '../../../../shared/memory/heap_data.dart';
import '../../../../shared/memory/heap_object.dart';
import '../../../../shared/utils/vm_utils.dart';
import '../primitives/memory_utils.dart';

class _HeapObjects {
  _HeapObjects(this.objects, this.heap);

  final ObjectSet objects;
  final HeapData heap;

  /// A set of identity hash codes for the objects in the heap.
  ///
  /// CPU and memory heavy to calculate,
  /// so avoid calling this member unless necessary.
  late final codes = Set<int>.of(
    objects.indexes
        .map((index) => heap.graph.objects[index].identityHashCode)
        .where((code) => code > 0),
  );
}

class LiveClassSampler {
  LiveClassSampler(this.heapClass, {ObjectSet? objects, HeapData? heap})
    : assert(objects?.indexes.isNotEmpty ?? true),
      assert((objects == null) == (heap == null)),
      _objects = objects == null ? null : _HeapObjects(objects, heap!);

  final HeapClassName heapClass;
  final _HeapObjects? _objects;

  IsolateRef get _mainIsolateRef =>
      serviceConnection.serviceManager.isolateManager.mainIsolate.value!;

  Future<InstanceRef?> _liveInstance() async {
    try {
      final isolateId = _mainIsolateRef.id!;

      final theClass = await findClass(isolateId, heapClass);
      if (theClass == null) return null;

      final object =
          (await serviceConnection.serviceManager.service!.getInstances(
            isolateId,
            theClass.id!,
            1,
          )).instances?[0];

      if (object is InstanceRef) return object;
      return null;
    } catch (error, trace) {
      _outputError(error, trace);
      return null;
    }
  }

  Future<InstanceSet?> _liveInstances() async {
    try {
      final isolateId = _mainIsolateRef.id!;

      final theClass = await findClass(isolateId, heapClass);
      if (theClass == null) return null;

      return await serviceConnection.serviceManager.service!.getInstances(
        isolateId,
        theClass.id!,
        preferences.memory.refLimit.value,
      );
    } catch (error, trace) {
      _outputError(error, trace);
      return null;
    }
  }

  Future<InstanceRef?> _liveInstancesAsList() async {
    try {
      final isolateId = _mainIsolateRef.id!;

      final theClass = await findClass(isolateId, heapClass);
      if (theClass == null) return null;

      return await serviceConnection.serviceManager.service!.getInstancesAsList(
        isolateId,
        theClass.id!,
      );
    } catch (error, trace) {
      _outputError(error, trace);
      return null;
    }
  }

  void _outputError(Object error, StackTrace trace) {
    serviceConnection.consoleService.appendStdio('$error\n$trace');
  }

  bool get isEvalEnabled =>
      heapClass.classType(
        serviceConnection.serviceManager.rootInfoNow().rootPackagePrefix,
      ) !=
      ClassType.runtime;

  Future<void> allLiveToConsole({
    required bool includeSubclasses,
    required bool includeImplementers,
  }) async {
    ga.select(
      gac.memory,
      gac.MemoryEvents.dropAllLiveToConsole(
        includeImplementers: includeImplementers,
        includeSubclasses: includeSubclasses,
      ),
    );

    final list = await _liveInstancesAsList();

    if (list == null) {
      serviceConnection.consoleService.appendStdio(
        'Unable to select instances for the class ${heapClass.fullName}.',
      );
      return;
    }

    final selection = _objects;

    // drop to console
    await serviceConnection.consoleService.appendBrowsableInstance(
      instanceRef: list,
      isolateRef: _mainIsolateRef,
      heapSelection: selection == null
          ? null
          : HeapObject(selection.heap, index: null),
    );
  }

  Future<void> oneLiveToConsole({required String sourceFeature}) async {
    ga.select(
      gac.memory,
      gac.MemoryEvents.dropOneLiveVariable(sourceFeature: sourceFeature),
    );

    // drop to console
    await serviceConnection.consoleService.appendBrowsableInstance(
      instanceRef: await _liveInstance(),
      isolateRef: _mainIsolateRef,
      heapSelection: null,
    );
  }
}

class SnapshotClassSampler extends LiveClassSampler {
  SnapshotClassSampler(super.heapClass, ObjectSet objects, HeapData heap)
    : super(heap: heap, objects: objects);

  Future<void> oneLiveStaticToConsole({required String sourceFeature}) async {
    ga.select(
      gac.memory,
      gac.MemoryEvents.dropOneLiveVariable(sourceFeature: sourceFeature),
    );

    final heapObjects = _objects!;
    final instances = (await _liveInstances())?.instances;

    final instanceRef =
        instances?.firstWhereOrNull(
              (objRef) =>
                  objRef is InstanceRef &&
                  heapObjects.codes.contains(objRef.identityHashCode),
            )
            as InstanceRef?;

    if (instanceRef == null) {
      serviceConnection.consoleService.appendStdio(
        'Unable to select instance that exist in snapshot and still alive in application.\n'
        'You may want to increase "${preferences.memory.refLimitTitle}" in memory settings.',
      );
      return;
    }

    final heapSelection = HeapObject(
      heapObjects.heap,
      index: heapObjects.heap.indexByCode[instanceRef.identityHashCode!],
    );

    // drop to console
    await serviceConnection.consoleService.appendBrowsableInstance(
      instanceRef: instanceRef,
      isolateRef: _mainIsolateRef,
      heapSelection: heapSelection,
    );
  }

  Future<void> oneStaticToConsole({required String sourceFeature}) async {
    final heapObjects = _objects!;
    ga.select(
      gac.memory,
      gac.MemoryEvents.dropOneStaticVariable(sourceFeature: sourceFeature),
    );

    final index = heapObjects.objects.indexes.first;
    final heapObject = HeapObject(heapObjects.heap, index: index);

    // drop to console
    await serviceConnection.consoleService.appendBrowsableInstance(
      instanceRef: null,
      isolateRef: _mainIsolateRef,
      heapSelection: heapObject,
    );
  }
}
