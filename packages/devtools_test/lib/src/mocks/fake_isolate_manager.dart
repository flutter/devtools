// Copyright (c) 2019, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

// ignore_for_file: invalid_use_of_visible_for_testing_member, devtools_test is only used in test code.

import 'dart:async';

import 'package:devtools_app_shared/service.dart';
// ignore: implementation_imports, intentional import from src/
import 'package:devtools_app_shared/src/service/isolate_manager.dart';
import 'package:flutter/foundation.dart';
import 'package:mockito/mockito.dart';
import 'package:vm_service/vm_service.dart';

import 'generated.mocks.dart';

base class FakeIsolateManager extends Fake with TestIsolateManager {
  FakeIsolateManager({this.rootLibrary = 'package:my_app/main.dart'});

  final String? rootLibrary;

  @override
  ValueListenable<IsolateRef?> get selectedIsolate => _selectedIsolate;
  final _selectedIsolate = ValueNotifier(
    IsolateRef.parse({'id': 'fake_isolate_id', 'name': 'selected-isolate'}),
  );

  @override
  ValueListenable<IsolateRef?> get mainIsolate => _mainIsolate;
  final _mainIsolate = ValueNotifier(
    IsolateRef.parse({'id': 'fake_main_isolate_id'}),
  );

  final _isolateCreatedController = StreamController<IsolateRef?>.broadcast();

  @override
  Stream<IsolateRef?> get onIsolateCreated => _isolateCreatedController.stream;

  /// Notifies listeners that a new isolate was created.
  ///
  /// This can be used in tests to simulate a hot restart spawning a new
  /// isolate.
  @visibleForTesting
  void notifyIsolateCreated(IsolateRef isolate) {
    _isolateCreatedController.add(isolate);
  }

  /// Changes the main isolate, as [IsolateManager] does during a hot restart.
  @visibleForTesting
  void setMainIsolate(IsolateRef? isolate) {
    _mainIsolate.value = isolate;
  }

  @override
  ValueNotifier<List<IsolateRef>> get isolates {
    return _isolates ??= ValueNotifier([?_selectedIsolate.value]);
  }

  final _pausedState = ValueNotifier<bool>(false);

  @visibleForTesting
  void setMainIsolatePausedState(bool paused) {
    _pausedState.value = paused;
  }

  @override
  IsolateState? get mainIsolateState => isolateState(null);

  ValueNotifier<List<IsolateRef>>? _isolates;

  @override
  IsolateState isolateState(IsolateRef? isolate) {
    final state = MockIsolateState();
    final mockIsolate = MockIsolate();
    final rootLib = LibraryRef(id: '0', uri: rootLibrary);
    when(
      mockIsolate.libraries,
    ).thenReturn([rootLib, LibraryRef(id: '1', uri: 'dart:io')]);
    when(mockIsolate.rootLib).thenReturn(rootLib);
    when(mockIsolate.id).thenReturn('mock-isolate-id');
    when(state.isolateNow).thenReturn(mockIsolate);
    when(state.isPaused).thenReturn(_pausedState);
    when(state.isolate).thenAnswer((_) => Future.value(mockIsolate));
    return state;
  }
}
