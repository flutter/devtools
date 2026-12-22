// Copyright (c) 2019, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

@TestOn('vm')
library;

import 'dart:async';
import 'dart:convert';

import 'package:devtools_app/devtools_app.dart';
import 'package:devtools_app/src/shared/primitives/message_bus.dart';
import 'package:devtools_app_shared/utils.dart';
import 'package:devtools_test/devtools_test.dart';
import 'package:devtools_test/helpers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:vm_service/vm_service.dart';

void main() {
  var timestampCounter = 0;

  Event gcEvent({
    required double newTime,
    required double oldTime,
    required String isolateId,
  }) => Event.parse({
    'kind': EventKind.kGC,
    'timestamp': ++timestampCounter,
    'isolate': {
      'type': '@Isolate',
      'id': isolateId,
      'name': 'main',
      'number': '1',
    },
    'reason': 'idle',
    'new': {
      'type': 'HeapSpace',
      'name': 'new',
      'collections': 1,
      'avgCollectionPeriodMillis': 100.0,
      'used': 1024,
      'capacity': 2048,
      'external': 0,
      'time': newTime,
    },
    'old': {
      'type': 'HeapSpace',
      'name': 'old',
      'collections': 1,
      'avgCollectionPeriodMillis': 100.0,
      'used': 4096,
      'capacity': 8192,
      'external': 0,
      'time': oldTime,
    },
  })!;

  group('LoggingController', () {
    late LoggingController controller;

    void addStdoutData(String message) {
      controller.log(
        LogData(
          'stdout',
          jsonEncode({'kind': 'stdout', 'message': message}),
          0,
          summary: message,
          level: Level.INFO.value,
        ),
      );
    }

    void addStderrData(String message) {
      controller.log(
        LogData(
          'stderr',
          jsonEncode({'kind': 'stderr', 'message': message}),
          ++timestampCounter,
          summary: message,
          level: Level.SEVERE.value,
          isError: true,
        ),
      );
    }

    void addTimerData(String message, {required IsolateRef isolateRef}) {
      controller.log(
        LogData(
          EventKind.kTimerSignificantlyOverdue,
          jsonEncode({
            'kind': EventKind.kTimerSignificantlyOverdue,
            'details': message,
            'isolateRef': isolateRef.toJson(),
          }),
          ++timestampCounter,
          summary: message,
          isolateRef: isolateRef,
        ),
      );
    }

    void addGcData(String message) {
      controller.log(
        LogData(
          'gc',
          jsonEncode({'kind': 'gc', 'message': message}),
          ++timestampCounter,
          summary: message,
          level: Level.INFO.value,
        ),
      );
    }

    void addLog({
      required String kind,
      Level? level,
      String? summary,
      bool isError = false,
      IsolateRef? isolateRef,
      ZoneDescription? zone,
    }) {
      controller.log(
        LogData(
          kind,
          jsonEncode({'foo': 'test_data'}),
          ++timestampCounter,
          summary: summary,
          level: level?.value,
          isError: isError,
          isolateRef: isolateRef,
          zone: zone,
        ),
      );
    }

    void prepareTestLogs() {
      addStdoutData('abc');
      addStdoutData('def');
      addStdoutData('abc ghi');
      addStderrData('This is an abc error');
      addStderrData('This is a def error');
      addLog(kind: 'Flutter.Navigation');
      addLog(kind: 'Flutter.Error', isError: true);
      addLog(
        kind: 'stdout',
        level: Level.FINE,
        zone: (name: '_RootZone', identityHashCode: 123),
      );
      addLog(
        kind: 'stdout',
        level: Level.WARNING,
        zone: (name: '_GhiZone', identityHashCode: 456),
      );
      addLog(
        kind: 'stdout',
        isolateRef: IsolateRef(
          id: 'isolates/123',
          number: '1',
          name: 'abc-isolate',
          isSystemIsolate: false,
        ),
      );
      addTimerData(
        'timer event',
        isolateRef: IsolateRef(
          id: 'isolates/123',
          number: '1',
          name: 'abc-isolate',
          isSystemIsolate: false,
        ),
      );

      // The following logs should all be filtered by default.
      addGcData('gc1 abc');
      addGcData('gc2 ghi');
      addLog(kind: 'Flutter.FirstFrame');
      addLog(kind: 'Flutter.FrameworkInitialization');
      addLog(kind: 'Flutter.Frame');
      addLog(kind: 'Flutter.ImageSizesForFrame');
      addLog(kind: 'Flutter.ServiceExtensionStateChanged');
    }

    void disableAllFilters() {
      controller.settingFilters.first.setting.value = Level.ALL.value;
      for (final filter in controller.activeFilter.value.settingFilters.sublist(
        1,
      )) {
        filter.setting.value = false;
      }
    }

    setUp(() {
      setGlobal(ServiceConnectionManager, FakeServiceConnectionManager());
      setGlobal(MessageBus, MessageBus());
      setGlobal(PreferencesController, PreferencesController());

      controller = LoggingController()..init();
      // Ensure default filters are applied.
      for (final filter in controller.activeFilter.value.settingFilters) {
        filter.setting.value = filter.defaultValue;
      }
    });

    test('initial state', () {
      expect(controller.data, isEmpty);
      expect(controller.filteredData.value, isEmpty);
      expect(controller.activeFilter.value.isEmpty, isFalse);
    });

    test('receives data', () {
      expect(controller.data, isEmpty);

      addStdoutData('Abc.');

      expect(controller.data, isNotEmpty);
      expect(controller.filteredData.value, isNotEmpty);

      expect(controller.data.first.summary, contains('Abc'));
    });

    test('clear', () {
      addStdoutData('Abc.');

      expect(controller.data, isNotEmpty);
      expect(controller.filteredData.value, isNotEmpty);

      controller.clear();

      expect(controller.data, isEmpty);
      expect(controller.filteredData.value, isEmpty);
    });

    test('GC events track duration delta', () async {
      final fakeService =
          serviceConnection.serviceManager.service as FakeVmServiceWrapper;

      expect(controller.data, isEmpty);

      // First GC event: baseline established, no duration printed.
      fakeService.emitGCEvent(
        event: gcEvent(newTime: 0.1, oldTime: 0.2, isolateId: 'isolates/123'),
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(controller.data, hasLength(1));
      expect(
        controller.data.first.summary,
        'main • idle collection • 0.0 MB used of 0.0 MB',
      );

      // Second GC event: delta is
      // (0.15 + 0.25) - (0.1 + 0.2) = 0.4 - 0.3 = 0.1s = 100ms.
      fakeService.emitGCEvent(
        event: gcEvent(newTime: 0.15, oldTime: 0.25, isolateId: 'isolates/123'),
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(controller.data, hasLength(2));
      expect(
        controller.data[1].summary,
        'main • idle collection in 100.0 ms • 0.0 MB used of 0.0 MB',
      );

      // Third GC event on a different isolate: no baseline yet, so no duration
      // printed.
      fakeService.emitGCEvent(
        event: gcEvent(newTime: 0.05, oldTime: 0.05, isolateId: 'isolates/456'),
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(controller.data, hasLength(3));
      expect(
        controller.data[2].summary,
        'main • idle collection • 0.0 MB used of 0.0 MB',
      );

      // Fourth GC event: clock reset on isolates/123 (cumulative goes from 0.4s to 0.1s).
      // Since newCumulativeTime (0.1s) < previousGcTime (0.4s), duration delta is skipped,
      // and baseline is updated to 0.1s.
      fakeService.emitGCEvent(
        event: gcEvent(newTime: 0.05, oldTime: 0.05, isolateId: 'isolates/123'),
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(controller.data, hasLength(4));
      expect(
        controller.data[3].summary,
        'main • idle collection • 0.0 MB used of 0.0 MB',
      );

      // Fifth GC event: delta since reset baseline (0.1s) is (0.08 + 0.12) - 0.1 = 0.2 - 0.1 = 0.1s = 100ms.
      fakeService.emitGCEvent(
        event: gcEvent(newTime: 0.08, oldTime: 0.12, isolateId: 'isolates/123'),
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(controller.data, hasLength(5));
      expect(
        controller.data[4].summary,
        'main • idle collection in 100.0 ms • 0.0 MB used of 0.0 MB',
      );

      // Clear logs: resets baselines.
      controller.clear();
      expect(controller.data, isEmpty);

      // Sixth GC event (same isolate as first): baseline was cleared, so no
      // duration printed.
      fakeService.emitGCEvent(
        event: gcEvent(newTime: 0.2, oldTime: 0.3, isolateId: 'isolates/123'),
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(controller.data, hasLength(1));
      expect(
        controller.data.first.summary,
        'main • idle collection • 0.0 MB used of 0.0 MB',
      );
    });

    test('matchesForSearch - default filters', () {
      prepareTestLogs();

      expect(controller.filteredData.value, hasLength(11));
      expect(controller.matchesForSearch('abc').length, equals(5));
      expect(controller.matchesForSearch('ghi').length, equals(2));
      expect(controller.matchesForSearch('abcd').length, equals(0));
      expect(controller.matchesForSearch('Flutter*').length, equals(2));
      expect(controller.matchesForSearch('').length, equals(0));

      // Search by event kind.
      expect(controller.matchesForSearch('stdout').length, equals(6));
      expect(controller.matchesForSearch('STDOUT').length, equals(6));
      expect(controller.matchesForSearch('flutter.*').length, equals(2));

      // Search by event level.
      expect(controller.matchesForSearch('warning').length, equals(1));
      expect(controller.matchesForSearch('severe').length, equals(3));

      // Search by isolateRef name.
      expect(controller.matchesForSearch('-isolate').length, equals(2));

      // Search by zone name.
      expect(controller.matchesForSearch('root').length, equals(1));
      expect(controller.matchesForSearch('_ghi').length, equals(1));
      expect(controller.matchesForSearch('zone').length, equals(2));
    });

    test('matchesForSearch - all filters disabled', () {
      disableAllFilters();
      prepareTestLogs();

      expect(controller.filteredData.value, hasLength(18));
      expect(controller.matchesForSearch('abc').length, equals(6));
      expect(controller.matchesForSearch('ghi').length, equals(3));
      expect(controller.matchesForSearch('abcd').length, equals(0));
      expect(controller.matchesForSearch('Flutter*').length, equals(7));
      expect(controller.matchesForSearch('').length, equals(0));

      // Search by event kind.
      expect(controller.matchesForSearch('stdout').length, equals(6));
      expect(controller.matchesForSearch('STDOUT').length, equals(6));
      expect(controller.matchesForSearch('flutter.*').length, equals(7));

      // Search by event level.
      expect(controller.matchesForSearch('warning').length, equals(1));
      expect(controller.matchesForSearch('severe').length, equals(3));

      // Search by isolateRef name.
      expect(controller.matchesForSearch('-isolate').length, equals(2));

      // Search by zone name.
      expect(controller.matchesForSearch('root').length, equals(1));
      expect(controller.matchesForSearch('_ghi').length, equals(1));
      expect(controller.matchesForSearch('zone').length, equals(2));
    });

    test('matchesForSearch sets isSearchMatch property', () {
      prepareTestLogs();

      expect(controller.filteredData.value, hasLength(11));
      controller.search = 'abc';
      var matches = controller.searchMatches.value;
      expect(matches.length, equals(5));
      verifyIsSearchMatch(controller.filteredData.value, matches);

      controller.search = 'Flutter.';
      matches = controller.searchMatches.value;
      expect(matches.length, equals(2));
      verifyIsSearchMatch(controller.filteredData.value, matches);
    });

    test('filterData', () {
      prepareTestLogs();

      // At this point data is filtered by the default setting filter values.
      expect(controller.data, hasLength(18));
      expect(controller.filteredData.value, hasLength(11));

      controller.setActiveFilter(query: 'abc');
      expect(controller.data, hasLength(18));
      expect(controller.filteredData.value, hasLength(5));

      controller.setActiveFilter(query: 'def');
      expect(controller.data, hasLength(18));
      expect(controller.filteredData.value, hasLength(2));

      controller.setActiveFilter(query: 'abc def');
      expect(controller.data, hasLength(18));
      expect(controller.filteredData.value, hasLength(7));

      controller.setActiveFilter(query: 'k:stdout');
      expect(controller.data, hasLength(18));
      expect(controller.filteredData.value, hasLength(6));

      controller.setActiveFilter(query: '-k:stdout');
      expect(controller.data, hasLength(18));
      expect(controller.filteredData.value, hasLength(5));

      controller.setActiveFilter(query: 'k:stdout abc');
      expect(controller.data, hasLength(18));
      expect(controller.filteredData.value, hasLength(3));

      controller.setActiveFilter(query: 'k:stdout,flutter.navigation');
      expect(controller.data, hasLength(18));
      expect(controller.filteredData.value, hasLength(7));

      controller.setActiveFilter();
      expect(controller.data, hasLength(18));
      expect(controller.filteredData.value, hasLength(11));

      // Test setting filters.
      final minimumLogLevelFilter =
          controller.activeFilter.value.settingFilters[0];
      final verboseFlutterFrameworkFilter =
          controller.activeFilter.value.settingFilters[1];
      final verboseFlutterServiceFilter =
          controller.activeFilter.value.settingFilters[2];
      final gcFilter = controller.activeFilter.value.settingFilters[3];

      verboseFlutterFrameworkFilter.setting.value = false;
      controller.setActiveFilter();
      expect(controller.data, hasLength(18));
      expect(controller.filteredData.value, hasLength(15));

      verboseFlutterServiceFilter.setting.value = false;
      controller.setActiveFilter();
      expect(controller.data, hasLength(18));
      expect(controller.filteredData.value, hasLength(16));

      gcFilter.setting.value = false;
      controller.setActiveFilter();
      expect(controller.data, hasLength(18));
      expect(controller.filteredData.value, hasLength(18));

      minimumLogLevelFilter.setting.value = Level.SEVERE.value;
      controller.setActiveFilter();
      expect(controller.data, hasLength(18));
      expect(controller.filteredData.value, hasLength(3));
    });

    group('releaseMemory', () {
      setUp(() {
        prepareTestLogs();
      });

      test('releaseMemory - full release', () {
        expect(controller.data, isNotEmpty);
        expect(controller.filteredData.value, isNotEmpty);
        controller.releaseMemory();
        expect(controller.data, isEmpty);
        expect(controller.filteredData.value, isEmpty);
      });

      test('releaseMemory - partial release', () {
        expect(controller.data, hasLength(18));
        expect(controller.filteredData.value, hasLength(11));
        controller.releaseMemory(partial: true);
        expect(controller.data, hasLength(9));
        expect(controller.filteredData.value, hasLength(2));
      });
    });
  });

  group('LogData', () {
    test(
      'pretty prints when details are json, and returns its details otherwise.',
      () {
        final nonJson = LogData('some kind', 'Not json', 0);
        final json = LogData(
          'some kind',
          '{"firstValue": "value", "otherValue": "value2"}',
          1,
        );
        final nullDetails = LogData('some kind', null, 1);
        const prettyJson =
            '{\n'
            '  "firstValue": "value",\n'
            '  "otherValue": "value2"\n'
            '}';

        expect(json.prettyPrinted(), prettyJson);
        expect(nonJson.prettyPrinted(), 'Not json');
        expect(nullDetails.prettyPrinted(), null);
      },
    );

    test('prettyPrinted removes ANSI escape codes', () {
      final log = LogData(
        'stdout',
        'flutter: \x1B[45mComponentChanged<AuthState>\x1B[0m updated',
        0,
      );
      expect(
        log.prettyPrinted(),
        'flutter: ComponentChanged<AuthState> updated',
      );
    });

    test('prettyPrinted is not cached before details are computed', () async {
      final completer = Completer<String>();
      final log = LogData(
        'log',
        'preview',
        0,
        detailsComputer: () => completer.future,
      );
      expect(log.prettyPrinted(), 'preview');

      completer.complete('\x1B[32mfull details\x1B[0m');
      await log.detailsComputed.future;
      expect(log.prettyPrinted(), 'full details');
    });

    test('prettyPrinted removes ANSI escape codes from json details', () {
      final log = LogData(
        'log',
        jsonEncode({'message': '\x1B[45mComponentChanged<AuthState>\x1B[0m'}),
        0,
      );
      expect(
        log.prettyPrinted(),
        '{\n'
        '  "message": "ComponentChanged<AuthState>"\n'
        '}',
      );
    });

    test('computeDeveloperLogDetailsJson keeps structured details', () async {
      const truncatedPreview = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.';
      const fullMessage =
          'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.'
          'eyJzdWIiOiIxMjM0NTY3ODkwIiwibmFtZSI6IkpvaG4gRG9lIn0.'
          'signature-padding-to-make-this-longer-than-vm-preview';

      final eventJson = <String, dynamic>{
        'type': 'Event',
        'kind': 'Logging',
        'logRecord': {
          'type': 'LogRecord',
          'level': 800,
          'message': {
            'type': '@Instance',
            'kind': 'String',
            'valueAsString': truncatedPreview,
            'valueAsStringIsTruncated': true,
            'length': fullMessage.length,
          },
          'error': {'type': '@Instance', 'kind': 'Null'},
          'stackTrace': {'type': '@Instance', 'kind': 'Null'},
        },
      };

      final details = computeDeveloperLogDetailsJson(
        eventJson,
        fullMessage: fullMessage,
      );
      final log = LogData('log', details, 1);
      await log.compute();

      final decoded = jsonDecode(log.details!) as Map<String, dynamic>;
      expect(decoded['kind'], 'Logging');
      expect(decoded['logRecord'], isA<Map>());

      final message =
          (decoded['logRecord'] as Map)['message'] as Map<String, dynamic>;
      expect(message['valueAsString'], fullMessage);
      expect(message['valueAsStringIsTruncated'], false);
      expect(message['length'], fullMessage.length);
      expect(jsonDecode(log.encodedDetails), isA<Map>());
    });

    test('computeDeveloperLogDetailsJson updates error and stackTrace', () {
      final eventJson = <String, dynamic>{
        'type': 'Event',
        'kind': 'Logging',
        'logRecord': {
          'message': {
            'valueAsString': 'short',
            'valueAsStringIsTruncated': false,
            'length': 5,
          },
          'error': {
            'valueAsString': 'err...',
            'valueAsStringIsTruncated': true,
            'length': 20,
          },
          'stackTrace': {
            'valueAsString': '#0 foo',
            'valueAsStringIsTruncated': false,
            'length': 6,
          },
        },
      };

      final details = computeDeveloperLogDetailsJson(
        eventJson,
        fullMessage: 'short',
        fullError: 'error-full-message',
        fullStackTrace: '#0 foo\n#1 bar',
      );
      final decoded = jsonDecode(details) as Map<String, dynamic>;
      final logRecord = decoded['logRecord'] as Map<String, dynamic>;

      expect(
        (logRecord['error'] as Map)['valueAsString'],
        'error-full-message',
      );
      expect((logRecord['error'] as Map)['valueAsStringIsTruncated'], false);
      expect(
        (logRecord['stackTrace'] as Map)['valueAsString'],
        '#0 foo\n#1 bar',
      );
    });
  });

  group('StdoutEventHandler', () {
    late LoggingController controller;
    late StdoutEventHandler stdoutHandler;

    Event stdoutEvent(String message, {int? timestamp}) {
      return Event(
        bytes: base64Encode(utf8.encode(message)),
        timestamp: timestamp ?? ++timestampCounter,
      );
    }

    setUp(() {
      setGlobal(ServiceConnectionManager, FakeServiceConnectionManager());
      setGlobal(MessageBus, MessageBus());
      setGlobal(PreferencesController, PreferencesController());

      controller = LoggingController()..init();
      stdoutHandler = StdoutEventHandler(controller, 'stdout');
    });

    test('combines newline-terminated continuation into one log', () async {
      stdoutHandler.handle(stdoutEvent('line1\n'));
      stdoutHandler.handle(stdoutEvent('line2'));

      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(controller.data, hasLength(1));
      expect(controller.data.single.kind, 'stdout');
      expect(controller.data.single.details, 'line1\nline2');
    });

    test('still combines message followed by lone newline', () {
      stdoutHandler.handle(stdoutEvent('line1'));
      stdoutHandler.handle(stdoutEvent('\n'));

      expect(controller.data, hasLength(1));
      expect(controller.data.single.details, 'line1\n');
    });

    test('keeps separate entries for distinct non-newline chunks', () async {
      stdoutHandler.handle(stdoutEvent('line1'));
      stdoutHandler.handle(stdoutEvent('line2'));

      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(controller.data, hasLength(2));
      expect(controller.data[0].details, 'line1');
      expect(controller.data[1].details, 'line2');
    });
  });
}
