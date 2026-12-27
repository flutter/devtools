// Copyright (c) 2019, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.
import 'package:devtools_app/devtools_app.dart';
import 'package:devtools_app_shared/service.dart';
import 'package:devtools_app_shared/ui.dart';
import 'package:devtools_app_shared/utils.dart';
import 'package:devtools_test/devtools_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';

// TODO(kenz): add better test coverage for [PerformanceController].

void main() {
  late PerformanceController controller;
  late MockServiceConnectionManager mockServiceConnection;

  group('$PerformanceController', () {
    setUp(() {
      setGlobal(IdeTheme, IdeTheme());
      setGlobal(OfflineDataController, OfflineDataController());
      setGlobal(
        DevToolsEnvironmentParameters,
        ExternalDevToolsEnvironmentParameters(),
      );
      setGlobal(PreferencesController, PreferencesController());
      mockServiceConnection = createMockServiceConnectionWithDefaults();
      final mockServiceManager =
          mockServiceConnection.serviceManager as MockServiceManager;
      final connectedApp = MockConnectedApp();
      mockConnectedApp(connectedApp);
      when(mockServiceManager.connectedApp).thenReturn(connectedApp);
      when(
        mockServiceManager.connectedState,
      ).thenReturn(ValueNotifier(const ConnectedState(true)));
      setGlobal(ServiceConnectionManager, mockServiceConnection);
      offlineDataController.startShowingOfflineData(
        offlineApp: serviceConnection.serviceManager.connectedApp!,
      );
      controller = PerformanceController()..init();
    });

    test('setActiveFeature', () async {
      expect(controller.flutterFramesController.isActiveFeature, isFalse);
      expect(controller.timelineEventsController.isActiveFeature, isFalse);

      await controller.setActiveFeature(controller.timelineEventsController);
      expect(controller.flutterFramesController.isActiveFeature, isTrue);
      expect(controller.timelineEventsController.isActiveFeature, isTrue);
    });

    test('fetchFullDataBeforeExport does not pull timeline events when showing '
        'offline data', () async {
      final mockServiceManager =
          mockServiceConnection.serviceManager as MockServiceManager;
      clearInteractions(mockServiceManager);

      await controller.fetchFullDataBeforeExport();

      verifyNever(mockServiceManager.service);
      expect(controller.timelineEventsController.fullPerfettoTrace, isEmpty);
    });
  });
}
