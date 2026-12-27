// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:async';

import 'package:devtools_app_shared/service.dart'
    show ConnectedApp, IsolateManager, ServiceExtensionManager;
import 'package:devtools_app_shared/service_extensions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vm_service/vm_service.dart';

void main() {
  group('ServiceExtensionManager.setServiceExtensionState', () {
    final extension = structuredErrors.extension;
    final isolate = IsolateRef(
      id: 'isolate-1',
      number: '1',
      name: 'main',
      isSystemIsolate: false,
    );
    final restartedIsolate = IsolateRef(
      id: 'isolate-2',
      number: '2',
      name: 'main',
      isSystemIsolate: false,
    );
    late _FakeVmService service;
    late ServiceExtensionManager manager;

    setUp(() async {
      service = _FakeVmService(extension);
      final isolateManager = IsolateManager()..vmServiceOpened(service);
      manager = ServiceExtensionManager(isolateManager)
        ..vmServiceOpened(service, _FakeConnectedApp());
      await isolateManager.init([isolate]);
      await pumpEventQueue();
      expect(manager.isServiceExtensionAvailable(extension), isTrue);
      service.calls.clear();
    });

    tearDown(() => service.isolateEvents.close());

    /// Exits [isolate], as the first half of a hot restart does.
    Future<void> exitMainIsolate() async {
      service.isolateEvents.add(
        Event(kind: EventKind.kIsolateExit, isolate: isolate, timestamp: 0),
      );
      await pumpEventQueue();
    }

    /// Starts [restartedIsolate], which replaces [isolate] in a hot restart.
    Future<void> startRestartedIsolate() async {
      service.isolateEvents.add(
        Event(
          kind: EventKind.kIsolateStart,
          isolate: restartedIsolate,
          timestamp: 0,
        ),
      );
      await pumpEventQueue();
    }

    bool enabled() => manager.getServiceExtensionState(extension).value.enabled;

    /// The arguments of the calls to the extension on [isolate], in order,
    /// which are null for the calls that read its value.
    List<Map<String, dynamic>?> argsOfCallsTo(IsolateRef isolate) => [
      for (final call in service.calls)
        if (call.isolateId == isolate.id) call.args,
    ];

    test('changes the state when the call succeeds', () async {
      await manager.setServiceExtensionState(
        extension,
        enabled: true,
        value: true,
      );
      expect(argsOfCallsTo(isolate), [
        {'enabled': true},
      ]);
      expect(enabled(), isTrue);

      // The isolate that replaces it in a hot restart gets the state too.
      await exitMainIsolate();
      await startRestartedIsolate();
      expect(argsOfCallsTo(restartedIsolate), [
        {'enabled': true},
      ]);
    });

    test('keeps the state when the call fails', () async {
      service.onSet = (_) => throw RPCError(
        'callServiceExtension',
        RPCErrorKind.kInternalError.code,
        'Failed',
      );
      await manager.setServiceExtensionState(
        extension,
        enabled: true,
        value: true,
      );
      expect(enabled(), isFalse);

      // The isolate that replaces it in a hot restart does not get the state
      // either, so the manager only reads its value.
      service.onSet = null;
      await exitMainIsolate();
      await startRestartedIsolate();
      expect(argsOfCallsTo(restartedIsolate), [null]);
    });

    test('keeps the state when a hot restart interrupts the call', () async {
      final answer = Completer<Response>();
      service.onSet = (_) => answer.future;
      final done = manager.setServiceExtensionState(
        extension,
        enabled: true,
        value: true,
      );
      await pumpEventQueue();

      await exitMainIsolate();
      answer.completeError(
        SentinelException.parse('callServiceExtension', {
          'type': 'Sentinel',
          'kind': SentinelKind.kCollected,
          'valueAsString': '<collected>',
        }),
      );
      await done;
      expect(enabled(), isFalse);

      await startRestartedIsolate();
      expect(argsOfCallsTo(restartedIsolate), [null]);
    });

    test(
      'keeps the state when the call completes after the main isolate changes',
      () async {
        final answer = Completer<Response>();
        service.onSet = (_) => answer.future;
        final done = manager.setServiceExtensionState(
          extension,
          enabled: true,
          value: true,
        );
        await pumpEventQueue();

        await exitMainIsolate();
        await startRestartedIsolate();
        // The isolate that is gone answers after the isolate that replaces it
        // has reported its own state.
        answer.complete(_FakeVmService.response(extension, enabled: true));
        await done;
        expect(enabled(), isFalse);
      },
    );

    test(
      'sets the state of an extension that is not registered yet once it is',
      () async {
        await exitMainIsolate();

        await manager.setServiceExtensionState(
          extension,
          enabled: true,
          value: true,
        );
        expect(enabled(), isTrue);

        await startRestartedIsolate();
        expect(argsOfCallsTo(restartedIsolate), [
          {'enabled': true},
        ]);
      },
    );
  });
}

/// A fake [VmService] whose isolates register [extension], which is off.
class _FakeVmService extends Fake implements VmService {
  _FakeVmService(this.extension);

  final String extension;

  final isolateEvents = StreamController<Event>.broadcast();

  /// The calls to [extension], in order.
  final calls = <({String? isolateId, Map<String, dynamic>? args})>[];

  /// Answers the calls that set [extension] instead of this fake, if not null.
  Future<Response> Function(Map<String, dynamic> args)? onSet;

  /// The answer of an app to a call of the bool [extension].
  static Response response(String extension, {required bool enabled}) {
    return Response.parse({
      'type': '_extensionType',
      'method': extension,
      'enabled': '$enabled',
    })!;
  }

  @override
  Stream<Event> get onIsolateEvent => isolateEvents.stream;

  @override
  Stream<Event> get onExtensionEvent => const Stream<Event>.empty();

  @override
  Stream<Event> get onDebugEvent => const Stream<Event>.empty();

  @override
  Future<Isolate> getIsolate(String isolateId) async => Isolate(
    id: isolateId,
    number: '1',
    name: 'main',
    extensionRPCs: [extension],
  );

  @override
  Future<Response> callServiceExtension(
    String method, {
    String? isolateId,
    Map<String, dynamic>? args,
  }) async {
    calls.add((isolateId: isolateId, args: args));
    final onSet = this.onSet;
    if (args != null && onSet != null) return onSet(args);
    return response(method, enabled: args?['enabled'] == true);
  }
}

/// A fake [ConnectedApp] that simulates a connected Flutter app.
class _FakeConnectedApp extends Fake implements ConnectedApp {
  @override
  Future<bool> get isFlutterApp async => true;
}
