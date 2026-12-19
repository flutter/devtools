// Copyright (c) 2022, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:convert';

import 'package:devtools_app/devtools_app.dart';
import 'package:devtools_app/src/screens/network/network_request_inspector.dart';
import 'package:devtools_app/src/screens/network/network_request_inspector_views.dart';
import 'package:devtools_app_shared/ui.dart';
import 'package:devtools_app_shared/utils.dart';
import 'package:devtools_test/devtools_test.dart';
import 'package:devtools_test/helpers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vm_service/vm_service.dart';

import '../../test_infra/test_data/network.dart';
import '../../test_infra/utils/test_utils.dart';

void main() {
  group('NetworkRequestInspector', () {
    late FakeServiceConnectionManager fakeServiceConnection;
    final httpRequest = HttpProfileRequest.parse(httpPostJson);
    String clipboardContents = '';

    setUp(() {
      setGlobal(IdeTheme, IdeTheme());
      setGlobal(
        DevToolsEnvironmentParameters,
        ExternalDevToolsEnvironmentParameters(),
      );
      setGlobal(PreferencesController, PreferencesController());
      clipboardContents = '';
      fakeServiceConnection = FakeServiceConnectionManager(
        service: FakeServiceManager.createFakeService(
          httpProfile: HttpProfile(
            requests: [httpRequest!],
            timestamp: DateTime.fromMicrosecondsSinceEpoch(0),
          ),
        ),
      );
      setGlobal(ServiceConnectionManager, fakeServiceConnection);
      setGlobal(NotificationService, NotificationService());
      setGlobal(OfflineDataController, OfflineDataController());
      setupClipboardCopyListener(
        clipboardContentsCallback: (contents) {
          clipboardContents = contents ?? '';
        },
      );
    });

    tearDown(() {
      screenControllers.disposeConnectedControllers();
    });

    testWidgets('copy request body', (tester) async {
      await tester.pumpWidget(
        wrapWithControllers(
          const NetworkRequestInspector(),
          network: NetworkController(),
          debugger: createMockDebuggerControllerWithDefaults(),
        ),
      );
      final controller = screenControllers.lookup<NetworkController>();
      await controller.startRecording();

      // Load the network request.
      await controller.networkService.refreshNetworkData();
      expect(controller.requests.value.length, 1);

      // Select the request in the network request list.
      final networkRequest = controller.requests.value.first;
      controller.selectedRequest.value = networkRequest;
      await tester.pumpAndSettle();
      await tester.tap(find.text('Request'));
      await tester.pumpAndSettle();

      // Tap the requestBody copy button.
      expect(clipboardContents, isEmpty);
      await tester.tap(find.byType(CopyToClipboardControl));
      final expectedResponseBody = jsonDecode(
        utf8.decode(httpRequest!.requestBody!.toList()),
      );

      // Check that the contents were copied to clipboard.
      expect(clipboardContents, isNotEmpty);
      expect(jsonDecode(clipboardContents), equals(expectedResponseBody));

      await controller.stopRecording();

      // pumpAndSettle so residual http timers can clear.
      await tester.pumpAndSettle(const Duration(seconds: 1));
    });

    testWidgets('copy response body', (tester) async {
      await tester.pumpWidget(
        wrapWithControllers(
          const NetworkRequestInspector(),
          network: NetworkController(),
          debugger: createMockDebuggerControllerWithDefaults(),
        ),
      );
      final controller = screenControllers.lookup<NetworkController>();
      await controller.startRecording();

      // Load the network request.
      await controller.networkService.refreshNetworkData();
      expect(controller.requests.value.length, 1);

      // Select the request in the network request list.
      final networkRequest = controller.requests.value.first;
      controller.selectedRequest.value = networkRequest;
      await tester.pumpAndSettle();
      await tester.tap(find.text('Response'));
      await tester.pumpAndSettle();

      // Tap the responseBody copy button.
      expect(clipboardContents, isEmpty);
      await tester.tap(find.byType(CopyToClipboardControl));
      final expectedResponseBody = jsonDecode(
        utf8.decode(httpRequest!.responseBody!.toList()),
      );

      // Check that the contents were copied to clipboard.
      expect(clipboardContents, isNotEmpty);
      expect(jsonDecode(clipboardContents), equals(expectedResponseBody));

      await controller.stopRecording();

      // pumpAndSettle so residual http timers can clear.
      await tester.pumpAndSettle(const Duration(seconds: 1));
    });

    group('HttpResponseTrailingDropDown', () {
      testWidgets(
        'drop down value should update when response view type changes',
        (tester) async {
          NetworkResponseViewType? getCurrentDropDownValue() {
            final dropDownWidget =
                find
                        .byType(RoundedDropDownButton<NetworkResponseViewType>)
                        .evaluate()
                        .first
                        .widget
                    as RoundedDropDownButton<NetworkResponseViewType>;
            return dropDownWidget.value;
          }

          final currentResponseViewType =
              ValueNotifier<NetworkResponseViewType>(
                NetworkResponseViewType.auto,
              );

          // Matches Drop Down value with currentResponseViewType
          void checkDropDownValue() {
            final currentDropDownValue = getCurrentDropDownValue();
            expect(currentDropDownValue, equals(currentResponseViewType.value));
          }

          await tester.pumpWidget(
            wrapWithControllers(
              HttpResponseTrailingDropDown(
                httpGet,
                currentResponseViewType: currentResponseViewType,
                onChanged: (value) {
                  currentResponseViewType.value = value;
                },
              ),
              network: NetworkController(),
              debugger: createMockDebuggerControllerWithDefaults(),
            ),
          );

          await tester.pumpAndSettle();
          checkDropDownValue();

          currentResponseViewType.value = NetworkResponseViewType.text;
          await tester.pumpAndSettle();
          checkDropDownValue();

          currentResponseViewType.value = NetworkResponseViewType.auto;
          await tester.pumpAndSettle();
          checkDropDownValue();

          // pumpAndSettle so residual http timers can clear.
          await tester.pumpAndSettle(const Duration(seconds: 1));
        },
      );

      testWidgets(
        'onChanged handler should trigger when changing drop down value',
        (tester) async {
          final currentResponseViewType =
              ValueNotifier<NetworkResponseViewType>(
                NetworkResponseViewType.auto,
              );
          String initial = 'Not changed';
          const afterOnChanged = 'changed';

          await tester.pumpWidget(
            wrapWithControllers(
              HttpResponseTrailingDropDown(
                httpGet,
                currentResponseViewType: currentResponseViewType,
                onChanged: (value) {
                  initial = afterOnChanged;
                },
              ),
              network: NetworkController(),
              debugger: createMockDebuggerControllerWithDefaults(),
            ),
          );

          final dropDownFinder = find.byType(
            RoundedDropDownButton<NetworkResponseViewType>,
          );

          await tester.tap(dropDownFinder);
          await tester.pumpAndSettle();

          // Select Json from drop down
          await tester.tap(find.text(NetworkResponseViewType.json.toString()));

          await tester.pumpAndSettle();

          expect(initial, afterOnChanged);

          // pumpAndSettle so residual http timers can clear.
          await tester.pumpAndSettle(const Duration(seconds: 1));
        },
      );
    });

    testWidgets(
      'should update response view display when drop down value changes',
      (tester) async {
        final currentResponseNotifier = ValueNotifier<NetworkResponseViewType>(
          NetworkResponseViewType.auto,
        );
        const contentType = 'application/json';
        final responseBody = httpGet.requestBody ?? '{}';
        const textStyle = TextStyle();

        await tester.pumpWidget(
          wrapWithControllers(
            Column(
              children: [
                HttpTextResponseViewer(
                  contentType: contentType,
                  responseBody: responseBody,
                  currentResponseNotifier: currentResponseNotifier,
                  textStyle: textStyle,
                ),
                HttpResponseTrailingDropDown(
                  httpGet,
                  currentResponseViewType: currentResponseNotifier,
                  onChanged: (value) {},
                ),
              ],
            ),
            network: NetworkController(),
            debugger: createMockDebuggerControllerWithDefaults(),
          ),
        );

        await tester.pumpAndSettle();

        currentResponseNotifier.value = NetworkResponseViewType.json;

        await tester.pumpAndSettle();

        // Check that Json viewer is visible
        Finder jsonViewer = find.byType(JsonViewer);
        expect(jsonViewer, findsOneWidget);

        currentResponseNotifier.value = NetworkResponseViewType.text;

        await tester.pumpAndSettle();

        // Check that Json viewer is not visible
        jsonViewer = find.byType(JsonViewer);
        expect(jsonViewer, findsNothing);

        // pumpAndSettle so residual http timers can clear.
        await tester.pumpAndSettle(const Duration(seconds: 1));
      },
    );
    testWidgetsWithWindowSize(
      'WebSocket inspector shows Frames',
      const Size(1200, 800),
      (tester) async {
        final connection = WebSocketConnection(
          isolateId: 'isolate-1',
          id: '42',
          uri: Uri.parse('wss://example.com/socket'),
          state: 'open',
          protocol: 'chat',
          connectTimestamp: DateTime.utc(2026, 8, 18, 10),
          openTimestamp: DateTime.utc(2026, 8, 18, 10, 0, 1),
          bytesSent: 100,
          bytesReceived: 200,
          framesSent: 10,
          framesReceived: 20,
          pingCount: 3,
          pongCount: 3,
          lastUpdated: DateTime.utc(2026, 8, 18, 10, 0, 2),
          events: [
            WebSocketEvent(
              event: 'WebSocket.Send',
              timestamp: DateTime.utc(2026, 8, 18, 10, 0, 1),
              frameNumber: 1,
              direction: 'out',
              opcode: 'text',
              payloadSize: 25,
            ),
            WebSocketEvent(
              event: 'WebSocket.Receive',
              timestamp: DateTime.utc(2026, 8, 18, 10, 0, 2),
              frameNumber: 2,
              direction: 'in',
              opcode: 'text',
              payloadSize: 40,
            ),
          ],
        );

        final webSocket = WebSocket(connection);

        await tester.pumpWidget(
          wrapWithControllers(
            const NetworkRequestInspector(),
            network: NetworkController(),
            debugger: createMockDebuggerControllerWithDefaults(),
          ),
        );

        final controller = screenControllers.lookup<NetworkController>();
        controller.selectedRequest.value = webSocket;

        await tester.pumpAndSettle();

        // The Frames tab should exist for a WebSocket.
        expect(find.text('Frames'), findsOneWidget);

        // Switch to the Frames tab.
        await tester.tap(find.text('Frames'));
        await tester.pumpAndSettle();

        // The Frames view should now be visible.
        expect(find.byType(WebSocketFramesView), findsWidgets);

        // Stop polling before disposing the test.
        await controller.stopRecording();
        await tester.pumpAndSettle(const Duration(seconds: 1));
      },
    );

    testWidgets('cookie HttpOnly and Secure columns match the cookie', (
      tester,
    ) async {
      final cookieJson = Map<String, Object?>.of(httpGetJson)
        ..['response'] = {
          ...httpGetJson['response'] as Map<String, Object?>,
          'cookies': ['sid=1; HttpOnly'],
        };
      final cookieRequest = DartIOHttpRequestData(
        HttpProfileRequest.parse(cookieJson)!,
        requestFullDataFromVmService: false,
      );

      await tester.pumpWidget(wrap(HttpRequestCookiesView(cookieRequest)));

      // The cookie is HttpOnly but not Secure.
      final cells = find.descendant(
        of: find.byKey(HttpRequestCookiesView.responseCookiesKey),
        matching: find.byType(Icon),
      );
      final icons = tester.widgetList<Icon>(cells).map((icon) => icon.icon);
      expect(icons, [Icons.check, Icons.close]);
    });
  });
}
