// Copyright (c) 2024, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

part of '../server_api.dart';

/// A namespace for DevTools extensions server request handlers.
extension _ExtensionsApiHandler on Never {
  static Future<shelf.Response> handleServeAvailableExtensions(
    ServerApi api,
    Map<String, String> queryParams,
    ExtensionsManager extensionsManager,
    DtdInfo? dtd, {
    required bool Function(Uri uri) vmServiceUriCheck,
  }) async {
    final missingRequiredParams = ServerApi._checkRequiredParameters(
      const [ExtensionsApi.vmServiceUriPropertyName],
      queryParams: queryParams,
      api: api,
      requestName: ExtensionsApi.apiServeAvailableExtensions,
    );
    if (missingRequiredParams != null) return missingRequiredParams;

    final logs = <String>[];
    final warnings = <String>[];
    final vmServiceUriString =
        queryParams[ExtensionsApi.vmServiceUriPropertyName];
    String? rootFileUriString;
    var rootDetectionFailed = false;
    if (vmServiceUriString != null && vmServiceUriString.isNotEmpty) {
      final vmServiceUri = normalizeVmServiceUri(
        vmServiceUriString,
        uriCheck: (_) => true,
      );
      if (vmServiceUri == null) {
        return api.badRequest(
          'Cannot normalize VM service URI: $vmServiceUriString',
        );
      }

      // Enforce the server's URI policy before opening an outbound VM service
      // connection to resolve the connected app's package root, preventing
      // SSRF and untrusted package-root discovery. When a valid VM service URI
      // is disallowed (e.g. a remote or reverse-proxied session without a
      // custom `vmServiceUriCheck`), record a warning and skip runtime root
      // detection so static extensions from DTD workspace roots can still be
      // served (returning 200 with the warning even if no static extensions
      // exist).
      if (!vmServiceUriCheck(vmServiceUri)) {
        warnings.add(
          'Skipping runtime extension detection for disallowed VM service '
          'URI ($vmServiceUriString).',
        );
      } else {
        DartToolingDaemon? dartToolingDaemon;
        try {
          final dtdUri = dtd?.localUri;
          if (dtdUri != null) {
            dartToolingDaemon = await DartToolingDaemon.connect(dtdUri);
          }
          final detectRootResponse =
              await VmServiceHandler.detectRootPackageForVmService(
                vmServiceUriAsString: vmServiceUriString,
                vmServiceUri: vmServiceUri,
                connected: true,
                dtd: dartToolingDaemon,
                cacheResult: false,
              );
          if (!detectRootResponse.success) {
            rootDetectionFailed = true;
            warnings.add(
              detectRootResponse.message ??
                  'Failed to detect root package for VM service '
                      '($vmServiceUriString).',
            );
          } else {
            rootFileUriString = detectRootResponse.uri?.toString();
          }
        } catch (e) {
          rootDetectionFailed = true;
          warnings.add('$e');
        } finally {
          await dartToolingDaemon?.close();
        }
      }
    }
    final result = <String, Object?>{};

    /// Helper to return a success response with all available extensions
    /// detected by [extensionsManager].
    shelf.Response succeedWithAvailableExtensions() {
      final extensions = extensionsManager.devtoolsExtensions
          .map((p) => p.toJson())
          .toList();
      result[ExtensionsApi.extensionsResultPropertyName] = extensions;
      if (warnings.isNotEmpty) {
        result[ExtensionsApi.extensionsResultWarningPropertyName] = warnings
            .join('\n');
      }
      return ServerApi._encodeResponse(
        ServerApi._wrapWithLogs(result, logs),
        api: api,
      );
    }

    try {
      await extensionsManager.serveAvailableExtensions(
        rootFileUriString,
        logs,
        dtd,
      );
    } on ExtensionParsingException catch (e) {
      // For [ExtensionParsingException]s, we should return a success response
      // with a warning message.
      warnings.add(e.message);
    } catch (e) {
      warnings.add('$e');
      // If any extensions were successfully detected, return a success response
      // with a warning.
      if (extensionsManager.devtoolsExtensions.isNotEmpty) {
        return succeedWithAvailableExtensions();
      }
      return api.serverError(warnings.join('\n'), logs);
    }

    if (rootDetectionFailed && extensionsManager.devtoolsExtensions.isEmpty) {
      return api.serverError(warnings.join('\n'), logs);
    }

    return succeedWithAvailableExtensions();
  }

  static shelf.Response handleExtensionEnabledState(
    ServerApi api,
    Map<String, String> queryParams,
    ExtensionsManager extensionsManager,
  ) {
    final missingRequiredParams = ServerApi._checkRequiredParameters(
      [
        ExtensionsApi.devtoolsOptionsUriPropertyName,
        ExtensionsApi.extensionNamePropertyName,
      ],
      queryParams: queryParams,
      api: api,
      requestName: ExtensionsApi.apiExtensionEnabledState,
    );
    if (missingRequiredParams != null) return missingRequiredParams;

    final devtoolsOptionsFileUriString =
        queryParams[ExtensionsApi.devtoolsOptionsUriPropertyName]!;
    final devtoolsOptionsFileUri = Uri.parse(devtoolsOptionsFileUriString);

    // Validate that the URI is a local file URI whose file name is exactly
    // 'devtools_options.yaml'. Accepting arbitrary URIs from the query string
    // would allow an untrusted caller to create or overwrite any file writable
    // by the DevTools server process. Resolving the name through
    // `Uri.toFilePath()` + `p.basename` handles both '/' and '\' path
    // separators, so the check holds for Windows file URIs as well. Requiring
    // an empty host rejects UNC paths (e.g. `file://server/share/...`) and
    // keeps `toFilePath()` from throwing on a non-local authority.
    final isFileUri = isValidLocalFileUri(devtoolsOptionsFileUri);
    final fileName = isFileUri
        ? p.basename(devtoolsOptionsFileUri.toFilePath())
        : '';
    if (!isFileUri || fileName != devtoolsOptionsFileName) {
      return api.badRequest(
        'Invalid devtoolsOptionsUri: must be a file: URI named '
        "'$devtoolsOptionsFileName'.",
      );
    }

    final requestedOptionsPath = _resolveOptionsFilePath(
      devtoolsOptionsFileUri,
    );

    // Make sure that this extension's `devtools_options.yaml` file is
    // being served by [ExtensionsManager].
    //
    // This prevents DevTools from creating missing directories on disk when
    // this path points outside of the extension directory.
    final isServedExtensionOptionsFile =
        requestedOptionsPath != null &&
        extensionsManager.devtoolsExtensions.any((ext) {
          final uri = Uri.tryParse(ext.devtoolsOptionsUri);
          if (uri == null) return false;
          if (isValidLocalFileUri(uri)) {
            // If these are equal, there's no need to call
            // _resolveOptionsFilePath again, so return early.
            final servedPathUnresolved = p.normalize(uri.toFilePath());
            if (p.equals(servedPathUnresolved, requestedOptionsPath)) {
              return true;
            }
          }
          final servedPath = _resolveOptionsFilePath(uri);
          return servedPath != null &&
              p.equals(servedPath, requestedOptionsPath);
        });

    if (!isServedExtensionOptionsFile) {
      return api.badRequest(
        'Invalid devtoolsOptionsUri: must belong to a currently served '
        'DevTools extension.',
      );
    }

    final optionsFileUri = Uri.file(requestedOptionsPath);
    final extensionName = queryParams[ExtensionsApi.extensionNamePropertyName]!;
    final extensionPackage =
        queryParams[ExtensionsApi.extensionPackagePropertyName];

    final activate = queryParams[ExtensionsApi.enabledStatePropertyName];
    if (activate != null) {
      final newState = ServerApi._devToolsOptions.setExtensionEnabledState(
        devtoolsOptionsUri: optionsFileUri,
        extensionName: extensionName,
        packageName: extensionPackage,
        enable: bool.parse(activate),
      );
      return ServerApi._encodeResponse(newState.name, api: api);
    }
    final activationState = ServerApi._devToolsOptions
        .lookupExtensionEnabledState(
          devtoolsOptionsUri: optionsFileUri,
          extensionName: extensionName,
          packageName: extensionPackage,
        );
    return ServerApi._encodeResponse(activationState.name, api: api);
  }

  /// Resolves symbolic links on the parent directory of [uri] to return the
  /// absolute path to `devtools_options.yaml`.
  ///
  /// Returns the actual file path to `devtools_options.yaml`, or `null` if
  /// [uri] is not a local `file:` URI, its parent directory does not exist, or
  /// the `devtools_options.yaml` file itself is a symbolic link.
  static String? _resolveOptionsFilePath(Uri uri) {
    if (!isValidLocalFileUri(uri)) return null;

    final filePath = p.normalize(uri.toFilePath());
    if (p.basename(filePath) != devtoolsOptionsFileName) return null;

    final parentDir = Directory(p.dirname(filePath));
    if (!parentDir.existsSync()) return null;

    try {
      final resolvedParent = p.normalize(parentDir.resolveSymbolicLinksSync());
      final resolvedFilePath = p.join(resolvedParent, devtoolsOptionsFileName);
      if (FileSystemEntity.isLinkSync(resolvedFilePath)) return null;
      return resolvedFilePath;
    } on FileSystemException {
      return null;
    }
  }
}
