// Copyright (c) 2022, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:collection/collection.dart';
import 'package:dtd/dtd.dart';
import 'package:path/path.dart' as p;
import 'package:vm_service/vm_service.dart';

import 'utils/file_utils.dart';

class RegisteredService {
  const RegisteredService({required this.service, required this.title});

  final String service;
  final String title;
}

/// Flutter memory service registered by Flutter Tools.
///
/// We call this service to get version information about the Flutter Android
/// memory info using Android's ADB.
const flutterMemory = RegisteredService(
  service: 'flutterMemoryInfo',
  title: 'Flutter Memory Info',
);

const flutterListViews = '_flutter.listViews';

/// Flutter engine returns estimate how much memory is used by layer/picture
/// raster cache entries in bytes.
const flutterEngineRasterCache = '_flutter.estimateRasterCacheMemory';

/// Allowed URI schemes for VM service connections.
const _allowedVmServiceSchemes = {'http', 'https', 'ws', 'wss', 'sse', 'sses'};

/// Canonical 16-byte representation of the IPv6 loopback address (`::1`).
const _ipv6LoopbackBytes = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1];

/// First octet of IPv4 loopback addresses (`127.0.0.0/8`).
const _ipv4LoopbackFirstOctet = 127;

/// Returns whether [host] is a loopback host (`localhost`, an IPv4 address in
/// `127.0.0.0/8`, or the IPv6 loopback address `::1`).
///
/// This implementation is web-safe and uses [Uri.parseIPv4Address] and
/// [Uri.parseIPv6Address] so it can be shared across server, app, and extension
/// code without depending on `dart:io`.
bool isLoopbackHost(String host) {
  final normalizedHost = host.toLowerCase();
  if (normalizedHost == 'localhost') return true;
  if (normalizedHost.isEmpty) return false;

  if (normalizedHost.contains(':')) {
    try {
      final bytes = Uri.parseIPv6Address(normalizedHost);
      return const ListEquality<int>().equals(bytes, _ipv6LoopbackBytes);
    } on FormatException {
      return false;
    }
  }

  try {
    final bytes = Uri.parseIPv4Address(normalizedHost);
    // Require canonical decimal formatting to reject leading zeros (e.g.
    // `0127.0.0.1`), which Dart SDKs prior to 3.10 accept and OS resolvers may
    // interpret as octal.
    return bytes[0] == _ipv4LoopbackFirstOctet &&
        bytes.join('.') == normalizedHost;
  } on FormatException {
    return false;
  }
}

/// Returns whether [uri] targets a loopback host (see [isLoopbackHost]).
bool isLoopbackUri(Uri uri) => isLoopbackHost(uri.host);

/// Returns a normalized VM service URI, or `null` if [value] is invalid.
///
/// Removes leading/trailing whitespace, strips DevTools server `?uri=`
/// prefixes and URL fragments, and decodes percent-encoded URLs.
///
/// For example, given a [value] of `http://127.0.0.1:60667/72K34Xmq0X0=/#/vm`,
/// this method returns the URI `http://127.0.0.1:60667/72K34Xmq0X0=/`.
///
/// Always validates that the parsed [Uri] is [Uri.isAbsolute], has a non-empty
/// [Uri.host], has no [Uri.userInfo], and uses an allowed VM service scheme
/// (`http`, `https`, `ws`, `wss`, `sse`, `sses`).
///
/// By default, [uriCheck] enforces [isLoopbackUri] (fail-closed) to protect
/// callers against server-side request forgery (SSRF) and untrusted targets.
/// Callers that intentionally support non-loopback VM services (such as
/// reverse-proxied or remote debugging workflows) can pass a custom [uriCheck]
/// predicate to allow specific hosts, ports, or schemes (or `(_) => true` for
/// browser clients).
Uri? normalizeVmServiceUri(
  String value, {
  bool Function(Uri uri) uriCheck = isLoopbackUri,
}) {
  value = value.trim();

  // Clean up urls that have a devtools server's prefix, aka:
  // http://127.0.0.1:9101?uri=http%3A%2F%2F127.0.0.1%3A56142%2FHOwgrxalK00%3D%2F
  const uriParamToken = '?uri=';
  if (value.contains(uriParamToken)) {
    value = value.substring(
      value.indexOf(uriParamToken) + uriParamToken.length,
    );
  }

  // Cleanup encoded urls likely copied from the uri of an existing running
  // DevTools app.
  if (value.contains('%3A%2F%2F')) {
    try {
      value = Uri.decodeFull(value);
    } on ArgumentError {
      return null;
    }
  }
  final uri = Uri.tryParse(value.trim())?.removeFragment();
  if (uri == null ||
      !uri.isAbsolute ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty) {
    return null;
  }
  if (!_allowedVmServiceSchemes.contains(uri.scheme)) {
    return null;
  }
  if (!uriCheck(uri)) {
    return null;
  }
  if (uri.path.endsWith('/')) return uri;
  return uri.replace(path: uri.path);
}

/// Extension methods on [VmService] for detecting the package root directory of
/// the connected application.
extension VmServicePackageRootExtension on VmService {
  /// Returns the package root directory file URI string for the main isolate,
  /// or `null` if it cannot be determined.
  ///
  /// This should be the directory up the tree from the debugging target that
  /// contains the `.dart_tool/package_config.json` file.
  ///
  /// This method contains special logic for detecting the package root for
  /// test targets (i.e., a VM service connection spawned from `dart test` or
  /// `flutter test`). This is because the main isolate for test targets is
  /// running the test runner, and not the test library itself, so extra work
  /// is needed to find the package root of the test target.
  Future<String?> rootPackageDirectoryForMainIsolate({
    DartToolingDaemon? dtd,
  }) async {
    final mainIsolate = await _detectMainIsolate;
    final rootLib = mainIsolate?.rootLib;
    final rootLibUri = rootLib?.uri;
    if (mainIsolate == null || rootLibUri == null) return null;

    final fileUriString = (await lookupResolvedPackageUris(mainIsolate.id!, [
      rootLibUri,
    ])).uris?.first;
    if (fileUriString == null) return null;

    String? packageRootUriString = await packageRootFromFileUriString(
      fileUriString,
      dtd: dtd,
    );

    // If a Dart library URI was returned, this may be a test target (i.e. a
    // VM service connection spawned from `dart test` or `flutter test`).
    if (packageRootUriString.endsWith('.dart')) {
      final rootLibId = rootLib?.id;
      packageRootUriString = rootLibId != null
          ? await _lookupTestTargetPackageRoot(
              isolateId: mainIsolate.id!,
              rootLibraryId: rootLibId,
              dtd: dtd,
            )
          : null;
    }

    return packageRootUriString;
  }

  Future<String?> _lookupTestTargetPackageRoot({
    required String isolateId,
    required String rootLibraryId,
    required DartToolingDaemon? dtd,
  }) async {
    try {
      final obj = await getObject(isolateId, rootLibraryId);
      if (obj is! Library) return null;

      try {
        final evalResult = await evaluate(
          isolateId,
          rootLibraryId,
          'packageConfigLocation',
        );
        if (evalResult is InstanceRef) {
          var packageConfig = evalResult.valueAsString;
          if (evalResult.valueAsStringIsTruncated == true &&
              evalResult.id != null) {
            final fullStringObj = await getObject(
              isolateId,
              evalResult.id!,
              offset: 0,
              count: evalResult.length,
            );
            if (fullStringObj is Instance) {
              packageConfig = fullStringObj.valueAsString;
            }
          }
          final packageConfigSuffix = p.posix.join(
            '.dart_tool',
            'package_config.json',
          );
          if (packageConfig != null &&
              packageConfig.endsWith(packageConfigSuffix)) {
            return p.posix.dirname(p.posix.dirname(packageConfig));
          }
        }
      } catch (_) {
        // Older versions of package:test don't define `packageConfigLocation`;
        // fall back to checking the `test` import prefix below.
      }

      final testTargetUri = (obj.dependencies ?? <LibraryDependency>[])
          .firstWhereOrNull((dep) => dep.prefix == 'test')
          ?.target
          ?.uri;
      if (testTargetUri != null) {
        final resolvedTargetUri = (await lookupResolvedPackageUris(isolateId, [
          testTargetUri,
        ])).uris?.first;
        if (resolvedTargetUri != null) {
          return await packageRootFromFileUriString(
            resolvedTargetUri,
            dtd: dtd,
          );
        }
      }
    } catch (_) {
      // Ignore errors and return null.
    }
    return null;
  }

  /// Uses heuristics to detect the main isolate.
  ///
  /// Assumes an isolate is the main isolate if it meets any of the criteria in
  /// the following order:
  ///
  /// 1. The isolate is the main Flutter isolate.
  /// 2. The isolate has ':main(' in its name.
  /// 3. The isolate is the first in the list of isolates on the VM.
  Future<Isolate?> get _detectMainIsolate async {
    final isolateRefs = (await getVM()).isolates;
    if (isolateRefs == null || isolateRefs.isEmpty) return null;
    final isolateCandidates = (await isolateRefs.map((ref) async {
      final id = ref.id;
      if (id == null) return null;
      try {
        return (ref: ref, isolate: await getIsolate(id));
      } on SentinelException {
        // An isolate may exit between `getVM()` and `getIsolate()`.
        return null;
      }
    }).wait).nonNulls.toList();
    if (isolateCandidates.isEmpty) return null;

    Isolate? mainIsolate;
    for (final isolate in isolateCandidates) {
      final isFlutterIsolate = (isolate.isolate.extensionRPCs ?? []).any(
        (ext) => ext.startsWith('ext.flutter'),
      );
      if (isFlutterIsolate) {
        mainIsolate = isolate.isolate;
        break;
      }
    }
    mainIsolate ??= isolateCandidates
        .firstWhereOrNull(
          (isolate) => isolate.ref.name?.contains(':main(') ?? false,
        )
        ?.isolate;

    // Fallback to selecting the first isolate in the list.
    mainIsolate ??= isolateCandidates.first.isolate;

    return mainIsolate;
  }
}
