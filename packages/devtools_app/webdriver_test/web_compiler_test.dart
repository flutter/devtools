// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:async';
import 'dart:io';

import 'package:devtools_shared/devtools_test_utils.dart';
import 'package:devtools_test/helpers.dart';
import 'package:devtools_test/integration_test.dart';
import 'package:test/test.dart';
import 'package:webdriver/async_io.dart';

import '../integration_test/test_infra/run/run_test.dart';

void main() {
  ChromeDriver? chromedriver;
  Process? devtoolsProcess;
  WebDriver? driver;
  late String devToolsServerAddress;

  const serverStartupTimeout = Duration(minutes: 1);

  Future<void> cleanUp() async {
    // Close the browser session (ignore errors if it already crashed).
    try {
      await driver?.quit();
    } catch (e) {
      // ignore: avoid_print, this is test code.
      print('Warning: Failed to quit WebDriver cleanly: $e');
    }

    // Stop background processes.
    devtoolsProcess?.kill();
    try {
      await chromedriver?.stop(debugLogging: true);
    } catch (e) {
      // ignore: avoid_print, this is test code.
      print('Warning: Failed to stop chromedriver cleanly: $e');
    }

    // Reset state.
    driver = null;
    devtoolsProcess = null;
    chromedriver = null;
  }

  setUpAll(() async {
    try {
      chromedriver = ChromeDriver();
      await chromedriver!.start(debugLogging: true);

      // TODO(https://github.com/flutter/devtools/issues/9197): Launch the
      // DevTools server from source.
      // For now, this test uses the version of DevTools bundled in the Dart SDK
      // because building and running from source is too prohibitive until
      // DevTools is moved into the Dart SDK. See issue for details.
      final startedDevToolsProcess = await startDevToolsServer();
      devtoolsProcess = startedDevToolsProcess;
      devToolsServerAddress = await listenForDevToolsAddress(
        startedDevToolsProcess,
        timeout: serverStartupTimeout,
      );

      driver = await createDriver(
        uri: Uri.parse('http://127.0.0.1:${ChromeDriver.port}'),
        desired: {
          ...Capabilities.chrome,
          Capabilities.chromeOptions: {
            'binary': ?Platform.environment['CHROME_EXECUTABLE'],
            'args': [
              '--headless',
              // Apparently, on Ubuntu 24.04+, AppArmor restricts unprivileged user
              // namespaces, so this Chrome must be run with '--no-sandbox'.
              // Flutter's `ChromiumLauncher.launch` similarly adds '--no-sandbox'
              // when headless.
              if (Platform.isLinux) '--no-sandbox',
              // Explicitly enable SwiftShader on headless Linux and Windows VMs
              // without a hardware GPU so WebGL is available for the skwasm
              // renderer. See https://github.com/flutter/devtools/issues/10032.
              if (Platform.isLinux || Platform.isWindows) ...[
                '--use-gl=angle',
                '--use-angle=swiftshader',
                '--enable-unsafe-swiftshader',
                '--disable-gpu-sandbox',
              ],
            ],
          },
        },
      );
    } catch (_) {
      await cleanUp();
      rethrow;
    }
  });

  tearDownAll(() async {
    await cleanUp();
  });

  /// Reads the "flt-renderer" attribute on the body element.
  ///
  /// This can be used to determine whether the render is canvaskit or skwasm:
  /// https://github.com/flutter/devtools/pull/9406#pullrequestreview-3142210823
  Future<String?> readRendererAttribute() => retryAsync<String?>(
    () async {
      final body = await driver!.findElement(const By.tagName('body'));
      return body.attributes['flt-renderer'];
    },
    condition: (result) => result != null,
    onRetry: () => Future.delayed(const Duration(milliseconds: 250)),
  );

  test(
    'compiler query param determines skwasm/canvaskit renderer',
    timeout: longTimeout,
    () async {
      // Open the DevTools URL with ?compiler=wasm.
      await driver!.get(
        _addQueryParam(devToolsServerAddress, param: 'compiler', value: 'wasm'),
      );

      // Verify we are using the skwasm renderer.
      expect(await readRendererAttribute(), equals('skwasm'));

      // Open the DevTools URL with ?compiler=js.
      await driver!.get(
        _addQueryParam(devToolsServerAddress, param: 'compiler', value: 'js'),
      );

      // Verify we are using the canvaskit renderer.
      expect(await readRendererAttribute(), equals('canvaskit'));
    },
  );
}

String _addQueryParam(
  String url, {
  required String param,
  required String value,
}) {
  final uri = Uri.parse(url);
  final newQueryParameters = Map<String, dynamic>.of(uri.queryParameters);
  newQueryParameters[param] = value;
  return uri.replace(queryParameters: newQueryParameters).toString();
}
