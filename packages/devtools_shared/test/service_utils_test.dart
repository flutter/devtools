// Copyright 2022 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file or at https://developers.google.com/open-source/licenses/bsd.

import 'package:devtools_shared/src/service_utils.dart';
import 'package:test/test.dart';
import 'package:vm_service/vm_service.dart';

void main() {
  group('isLoopbackHost', () {
    test('accepts loopback hosts', () {
      for (final host in const [
        'localhost',
        'LOCALHOST',
        'LocalHost',
        '127.0.0.1',
        '127.0.0.2',
        '127.255.255.254',
        '::1',
        '0:0:0:0:0:0:0:1',
        '0000:0000:0000:0000:0000:0000:0000:0001',
      ]) {
        expect(
          isLoopbackHost(host),
          isTrue,
          reason: 'Expected "$host" to be recognized as loopback',
        );
      }
    });

    test('rejects non-loopback and malformed hosts', () {
      for (final host in const [
        '',
        'evil.com',
        'localhost.evil.com',
        'localhost.',
        '127.0.0.1.evil.com',
        '127.0.0.1 ',
        '0127.0.0.1',
        '127.0.0.01',
        '127.256.0.1',
        '192.168.1.1',
        '10.0.0.1',
        '0.0.0.0',
        '::',
        '::2',
        '::ffff:127.0.0.1',
        '[::1]',
        '::1%lo0',
      ]) {
        expect(
          isLoopbackHost(host),
          isFalse,
          reason: 'Expected "$host" to be rejected as non-loopback',
        );
      }
    });
  });

  group('normalizeVmServiceUri', () {
    test('normalizes simple URIs', () {
      expect(
        normalizeVmServiceUri('http://127.0.0.1:60667/72K34Xmq0X0=').toString(),
        equals('http://127.0.0.1:60667/72K34Xmq0X0='),
      );
      expect(
        normalizeVmServiceUri(
          'http://127.0.0.1:60667/72K34Xmq0X0=/   ',
        ).toString(),
        equals('http://127.0.0.1:60667/72K34Xmq0X0=/'),
      );
      expect(
        normalizeVmServiceUri('http://127.0.0.1:60667').toString(),
        equals('http://127.0.0.1:60667'),
      );
      expect(
        normalizeVmServiceUri('http://127.0.0.1:60667/').toString(),
        equals('http://127.0.0.1:60667/'),
      );
    });

    test('properly strips leading whitespace and trailing URI fragments', () {
      expect(
        normalizeVmServiceUri(
          '  http://127.0.0.1:60667/72K34Xmq0X0=/#/vm',
        ).toString(),
        equals('http://127.0.0.1:60667/72K34Xmq0X0=/'),
      );
      expect(
        normalizeVmServiceUri(
          '  http://127.0.0.1:60667/72K34Xmq0X0=/#/vm  ',
        ).toString(),
        equals('http://127.0.0.1:60667/72K34Xmq0X0=/'),
      );
    });

    test('properly handles encoded urls', () {
      expect(
        normalizeVmServiceUri(
          'http%3A%2F%2F127.0.0.1%3A58824%2FCnvgRrQJG7w%3D',
        ).toString(),
        equals('http://127.0.0.1:58824/CnvgRrQJG7w='),
      );

      expect(
        normalizeVmServiceUri(
          'http%3A%2F%2F127.0.0.1%3A58824%2FCnvgRrQJG7w%3D  ',
        ).toString(),
        equals('http://127.0.0.1:58824/CnvgRrQJG7w='),
      );

      expect(
        normalizeVmServiceUri(
          '  http%3A%2F%2F127.0.0.1%3A58824%2FCnvgRrQJG7w%3D   ',
        ).toString(),
        equals('http://127.0.0.1:58824/CnvgRrQJG7w='),
      );
    });

    test('handles prefixed devtools server uris', () {
      expect(
        normalizeVmServiceUri(
          'http://127.0.0.1:9101?uri=http%3A%2F%2F127.0.0.1%3A56142%2FHOwgrxalK00%3D%2F',
        ).toString(),
        equals('http://127.0.0.1:56142/HOwgrxalK00=/'),
      );
    });

    test('Returns null when given a non-absolute url', () {
      expect(normalizeVmServiceUri('my/page'), null);
    });

    test('allows valid loopback URIs with allowed schemes', () {
      expect(
        normalizeVmServiceUri('http://127.0.0.1:8181').toString(),
        equals('http://127.0.0.1:8181'),
      );
      expect(
        normalizeVmServiceUri('ws://localhost:8181/ws').toString(),
        equals('ws://localhost:8181/ws'),
      );
      expect(
        normalizeVmServiceUri('http://[::1]:8181').toString(),
        equals('http://[::1]:8181'),
      );
      expect(
        normalizeVmServiceUri('https://127.0.0.1:8181').toString(),
        equals('https://127.0.0.1:8181'),
      );
      expect(
        normalizeVmServiceUri('sse://127.0.0.1:8181').toString(),
        equals('sse://127.0.0.1:8181'),
      );
      expect(
        normalizeVmServiceUri('wss://localhost:8181/ws').toString(),
        equals('wss://localhost:8181/ws'),
      );
      expect(
        normalizeVmServiceUri('sses://127.0.0.2:8181/sse').toString(),
        equals('sses://127.0.0.2:8181/sse'),
      );
    });

    test('returns null for non-loopback hosts by default', () {
      expect(normalizeVmServiceUri('ws://attacker.evil/fake'), isNull);
      expect(normalizeVmServiceUri('http://192.168.1.1:8181'), isNull);
      expect(normalizeVmServiceUri('http://10.0.0.1:8181'), isNull);
      expect(normalizeVmServiceUri('http://127.256.0.1:8181'), isNull);
      expect(normalizeVmServiceUri('http://[::2]:8181'), isNull);
      expect(
        normalizeVmServiceUri(
          r'sses://b2607.proxy.example.com/lKlD4qaB4Go=/$debugHandler',
        ),
        isNull,
      );
      expect(
        normalizeVmServiceUri(
          'http://127.0.0.1:9101/?uri=ws%3A%2F%2Fattacker.evil%2Fws',
        ),
        isNull,
      );
    });

    test('supports custom uriCheck predicates for non-loopback URIs', () {
      bool allowAny(Uri _) => true;

      expect(
        normalizeVmServiceUri(
          r'sses://b2607.proxy.example.com/lKlD4qaB4Go=/$debugHandler',
          uriCheck: allowAny,
        ).toString(),
        equals(r'sses://b2607.proxy.example.com/lKlD4qaB4Go=/$debugHandler'),
      );
      expect(
        normalizeVmServiceUri(
          '?uri=sses%3A%2F%2Fb2607.proxy.example.com%2FlKlD4qaB4Go%3D%2F%24debugHandler',
          uriCheck: allowAny,
        ).toString(),
        equals(r'sses://b2607.proxy.example.com/lKlD4qaB4Go=/$debugHandler'),
      );
      expect(
        normalizeVmServiceUri(
          'https://a1234.proxy.example.com/?uri=sses%3A%2F%2Fb2607.proxy.example.com%2FlKlD4qaB4Go%3D%2F%24debugHandler',
          uriCheck: allowAny,
        ).toString(),
        equals(r'sses://b2607.proxy.example.com/lKlD4qaB4Go=/$debugHandler'),
      );
      expect(
        normalizeVmServiceUri(
          'http://127.0.0.1:9101/?uri=ws%3A%2F%2Fremote.example.com%3A8181%2Fws',
          uriCheck: allowAny,
        ).toString(),
        equals('ws://remote.example.com:8181/ws'),
      );
      expect(
        normalizeVmServiceUri(
          'http://192.168.1.1:8181',
          uriCheck: allowAny,
        ).toString(),
        equals('http://192.168.1.1:8181'),
      );
      expect(
        normalizeVmServiceUri(
          'http://10.0.0.1:8181',
          uriCheck: allowAny,
        ).toString(),
        equals('http://10.0.0.1:8181'),
      );
      expect(
        normalizeVmServiceUri(
          'http://[::2]:8181',
          uriCheck: allowAny,
        ).toString(),
        equals('http://[::2]:8181'),
      );
      expect(
        normalizeVmServiceUri(
          'wss://remote.example.com:8181/ws',
          uriCheck: allowAny,
        ).toString(),
        equals('wss://remote.example.com:8181/ws'),
      );

      bool allowSecureProxy(Uri uri) =>
          isLoopbackUri(uri) ||
          (uri.isScheme('sses') && uri.host.endsWith('.proxy.example.com'));
      expect(
        normalizeVmServiceUri(
          r'sses://b2607.proxy.example.com/lKlD4qaB4Go=/$debugHandler',
          uriCheck: allowSecureProxy,
        ).toString(),
        equals(r'sses://b2607.proxy.example.com/lKlD4qaB4Go=/$debugHandler'),
      );
      expect(
        normalizeVmServiceUri(
          'http://b2607.proxy.example.com:8181',
          uriCheck: allowSecureProxy,
        ),
        isNull,
      );
      expect(
        normalizeVmServiceUri(
          'http://127.0.0.1:9101/?uri=ws%3A%2F%2Fattacker.evil%2Fws',
          uriCheck: allowSecureProxy,
        ),
        isNull,
      );

      bool allowSpecificPort(Uri uri) => uri.port == 8181;
      expect(
        normalizeVmServiceUri(
          'wss://remote.example.com:8181/ws',
          uriCheck: allowSpecificPort,
        ).toString(),
        equals('wss://remote.example.com:8181/ws'),
      );
      expect(
        normalizeVmServiceUri(
          'wss://remote.example.com:9999/ws',
          uriCheck: allowSpecificPort,
        ),
        isNull,
      );
    });

    test(
      'returns null for disallowed schemes, userInfo, or empty/malformed hosts',
      () {
        for (final invalidUri in const [
          'file:///etc/passwd',
          'javascript:alert(1)',
          'ftp://127.0.0.1:8181/',
          'data:text/plain;base64,SGVsbG8=',
          'http:///path',
          'ws://',
          'http://:8181',
          'http://user:pass@127.0.0.1:8181/',
          'http://127.0.0.1@attacker.evil:8181/',
          'http%3A%2F%2F127.0.0.1%ZZ',
        ]) {
          expect(
            normalizeVmServiceUri(invalidUri),
            isNull,
            reason: 'Expected $invalidUri to be rejected by default',
          );
          expect(
            normalizeVmServiceUri(invalidUri, uriCheck: (_) => true),
            isNull,
            reason: 'Expected $invalidUri to be rejected with permissive check',
          );
        }
      },
    );
  });

  group('VmServicePackageRootExtension', () {
    test('fetches full string when packageConfigLocation is truncated', () async {
      final longPackageRoot =
          'file:///Users/developer/${List.filled(6, 'very_long_directory_name').join('/')}/my_app';
      final fullPackageConfigUri =
          '$longPackageRoot/.dart_tool/package_config.json';
      expect(fullPackageConfigUri.length, greaterThan(128));

      final fakeVmService = _FakeVmServiceForTestTarget(
        fullPackageConfigUri: fullPackageConfigUri,
      );

      final rootDir = await fakeVmService.rootPackageDirectoryForMainIsolate();
      expect(rootDir, equals(longPackageRoot));
      expect(fakeVmService.requestedFullStringOffset, equals(0));
      expect(
        fakeVmService.requestedFullStringCount,
        equals(fullPackageConfigUri.length),
      );
    });

    test('returns null when test target package root lookup fails', () async {
      final fakeVmService = _FakeVmServiceForTestTarget(
        fullPackageConfigUri: null,
      );

      final rootDir = await fakeVmService.rootPackageDirectoryForMainIsolate();
      expect(rootDir, isNull);
    });

    test(
      'skips isolates that throw SentinelException during getIsolate',
      () async {
        final fakeVmService = _FakeVmServiceWithIsolates(
          isolateRefs: [
            IsolateRef(id: 'isolates/exited', name: 'exited'),
            IsolateRef(id: 'isolates/main', name: 'main'),
          ],
          isolatesById: {
            'isolates/main': Isolate(
              id: 'isolates/main',
              name: 'main',
              rootLib: LibraryRef(
                id: 'libraries/1',
                uri: 'file:///Users/developer/my_app/lib/main.dart',
              ),
            ),
          },
        );

        final rootDir = await fakeVmService
            .rootPackageDirectoryForMainIsolate();
        expect(rootDir, equals('file:///Users/developer/my_app'));
      },
    );

    test('returns null when all isolates throw SentinelException', () async {
      final fakeVmService = _FakeVmServiceWithIsolates(
        isolateRefs: [IsolateRef(id: 'isolates/exited', name: 'exited')],
        isolatesById: const {},
      );

      final rootDir = await fakeVmService.rootPackageDirectoryForMainIsolate();
      expect(rootDir, isNull);
    });

    test('handles isolates with null name without throwing', () async {
      final fakeVmService = _FakeVmServiceWithIsolates(
        isolateRefs: [IsolateRef(id: 'isolates/unnamed')],
        isolatesById: {
          'isolates/unnamed': Isolate(
            id: 'isolates/unnamed',
            rootLib: LibraryRef(
              id: 'libraries/1',
              uri: 'file:///Users/developer/my_app/lib/main.dart',
            ),
          ),
        },
      );

      final rootDir = await fakeVmService.rootPackageDirectoryForMainIsolate();
      expect(rootDir, equals('file:///Users/developer/my_app'));
    });
  });
}

class _FakeVmServiceForTestTarget extends VmService {
  _FakeVmServiceForTestTarget({required this.fullPackageConfigUri})
    : super(const Stream.empty(), (_) {});

  final String? fullPackageConfigUri;
  int? requestedFullStringOffset;
  int? requestedFullStringCount;

  static const _isolateId = 'isolates/1';
  static const _rootLibId = 'libraries/1';
  static const _packageConfigStringId = 'objects/package_config_string';

  @override
  Future<VM> getVM() async => VM(
    isolates: [IsolateRef(id: _isolateId, name: 'main')],
  );

  @override
  Future<Isolate> getIsolate(String isolateId) async => Isolate(
    id: _isolateId,
    name: 'main',
    rootLib: LibraryRef(
      id: _rootLibId,
      uri: 'file:///tmp/test_runner/main.dart',
    ),
  );

  @override
  Future<UriList> lookupResolvedPackageUris(
    String isolateId,
    List<String> uris, {
    bool? local,
  }) async => UriList(uris: uris);

  @override
  Future<Response> evaluate(
    String isolateId,
    String targetId,
    String expression, {
    Map<String, String>? scope,
    bool? disableBreakpoints,
    String? idZoneId,
  }) async {
    expect(expression, equals('packageConfigLocation'));
    final uri = fullPackageConfigUri;
    if (uri == null) {
      throw RPCError('evaluate', 113, 'Expression compilation error');
    }
    return InstanceRef(
      id: _packageConfigStringId,
      kind: InstanceKind.kString,
      valueAsString: uri.substring(0, 128),
      valueAsStringIsTruncated: true,
      length: uri.length,
    );
  }

  @override
  Future<Obj> getObject(
    String isolateId,
    String objectId, {
    int? offset,
    int? count,
    String? idZoneId,
  }) async {
    if (objectId == _rootLibId) {
      return Library(id: _rootLibId, dependencies: const []);
    }
    if (objectId == _packageConfigStringId) {
      requestedFullStringOffset = offset;
      requestedFullStringCount = count;
      return Instance(
        id: _packageConfigStringId,
        kind: InstanceKind.kString,
        valueAsString: fullPackageConfigUri,
        valueAsStringIsTruncated: false,
        length: fullPackageConfigUri!.length,
      );
    }
    throw UnimplementedError('Unexpected getObject($objectId)');
  }
}

class _FakeVmServiceWithIsolates extends VmService {
  _FakeVmServiceWithIsolates({
    required this.isolateRefs,
    required this.isolatesById,
  }) : super(const Stream.empty(), (_) {});

  final List<IsolateRef> isolateRefs;
  final Map<String, Isolate> isolatesById;

  @override
  Future<VM> getVM() async => VM(isolates: isolateRefs);

  @override
  Future<Isolate> getIsolate(String isolateId) async {
    final isolate = isolatesById[isolateId];
    if (isolate == null) {
      throw SentinelException.parse('getIsolate', {
        'type': 'Sentinel',
        'kind': SentinelKind.kCollected,
        'valueAsString': '<collected>',
      });
    }
    return isolate;
  }

  @override
  Future<UriList> lookupResolvedPackageUris(
    String isolateId,
    List<String> uris, {
    bool? local,
  }) async => UriList(uris: uris);
}
