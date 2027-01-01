// Copyright (c) 2023, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:async';
import 'dart:js_interop';

import 'package:devtools_app_shared/ui.dart';
import 'package:devtools_app_shared/utils.dart';
import 'package:devtools_app_shared/web_utils.dart';
import 'package:devtools_extensions/api.dart';
import 'package:devtools_extensions/utils.dart';
import 'package:devtools_shared/devtools_shared.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart';

import '../../shared/config_specific/copy_to_clipboard/copy_to_clipboard.dart';
import '../../shared/globals.dart';
import '../../shared/managers/banner_messages.dart';
import '../../shared/ui/common_widgets.dart';
import '../../shared/utils/utils.dart';
import '../extension_screen.dart';
import '_controller_web.dart';
import 'controller.dart';

final _log = Logger('devtools_app/embedded_extension');

class EmbeddedExtension extends StatefulWidget {
  const EmbeddedExtension({super.key, required this.controller});

  final EmbeddedExtensionController controller;

  @override
  State<EmbeddedExtension> createState() => _EmbeddedExtensionState();
}

class _EmbeddedExtensionState extends State<EmbeddedExtension>
    with AutoDisposeMixin {
  late final EmbeddedExtensionControllerImpl _embeddedExtensionController;
  late final ExtensionIFrameController iFrameController;

  @override
  void initState() {
    super.initState();
    _embeddedExtensionController =
        widget.controller as EmbeddedExtensionControllerImpl;
    iFrameController = ExtensionIFrameController(_embeddedExtensionController)
      ..init();
  }

  @override
  void dispose() {
    _embeddedExtensionController.dispose();
    iFrameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: ValueListenableBuilder<bool>(
        valueListenable: extensionService.refreshInProgress,
        builder: (context, refreshing, _) {
          if (refreshing) {
            return const CenteredCircularProgressIndicator();
          }
          return HtmlElementView(viewType: _embeddedExtensionController.viewId);
        },
      ),
    );
  }
}

@visibleForTesting
class ExtensionIFrameController extends DisposableController
    with AutoDisposeControllerMixin
    implements DevToolsExtensionHostInterface {
  ExtensionIFrameController(this.embeddedExtensionController);

  final EmbeddedExtensionControllerImpl embeddedExtensionController;

  /// Completes when the extension iFrame has received the first event on the
  /// 'onLoad' stream.
  late final Completer<void> _iFrameReady;

  /// Completes when the extension's postMessage handler is ready.
  ///
  /// We know this handler is ready when we receive a
  /// [DevToolsExtensionEventType.pong] event from the
  /// extension, which it will send in response to a
  /// [DevToolsExtensionEventType.ping] event sent from DevTools.
  late final Completer<void> _extensionHandlerReady;

  /// Timer that will poll until [_extensionHandlerReady] is complete or until
  /// [_pollUntilReadyTimeout] has passed.
  Timer? _pollForExtensionHandlerReady;

  static const _pollUntilReadyTimeout = Duration(seconds: 10);

  /// The listener that is added to DevTools' [Window] to receive messages
  /// from the extension.
  ///
  /// We need to store this in a variable so that the listener is properly
  /// removed in [dispose]. Otherwise, we will end up in a state where we are
  /// leaking listeners when an extension is disabled and re-enabled.
  EventListener? _handleMessageListener;

  /// The expected HTTP(S) origin of the embedded extension iframe, computed
  /// once during [init].
  late final String? _expectedOrigin;

  @override
  void init() {
    _iFrameReady = Completer<void>();
    _extensionHandlerReady = Completer<void>();
    _expectedOrigin = _computeExpectedExtensionOrigin();

    unawaited(
      embeddedExtensionController.extensionIFrame.onLoad.first.then((_) {
        _iFrameReady.complete();
      }),
    );

    window.addEventListener(
      'message',
      _handleMessageListener = _handleMessage.toJS,
    );

    autoDisposeStreamSubscription(
      embeddedExtensionController.extensionPostEventStream.stream.listen((
        event,
      ) async {
        final ready = await _pingExtensionUntilReady();
        if (ready) {
          switch (event.type) {
            case DevToolsExtensionEventType.forceReload:
              forceReload();
              break;
            default:
              _postMessage(event);
          }
        } else {
          // TODO(kenz): we may want to give the user a way to retry the failed
          // request or show a more permanent error UI where we guide them to
          // file an issue against the extension package.
          notificationService.pushError(
            'Something went wrong. The '
            '${embeddedExtensionController.extensionConfig.name} extension is '
            'not ready.',
            reportExplanation:
                'The extension did not respond to multiple '
                'DevToolsExtensionEventType.ping events with the expected '
                'DevToolsExtensionEventType.pong event.',
          );
        }
      }),
    );

    addAutoDisposeListener(preferences.darkModeEnabled, () {
      updateTheme(
        theme: isDarkThemeEnabled()
            ? ExtensionEventParameters.themeValueDark
            : ExtensionEventParameters.themeValueLight,
      );
    });
  }

  void _postMessage(DevToolsExtensionEvent event) async {
    await _iFrameReady.future;
    final targetOrigin = _expectedOrigin;
    if (targetOrigin == null) return;
    final message = event.toJson();
    assert(
      embeddedExtensionController.extensionIFrame.contentWindow != null,
      'Something went wrong. The '
      '${embeddedExtensionController.extensionConfig.name} extension\'s iFrame '
      'contentWindow is null after the _iFrameReady future completed. The '
      'message that was being posted when the error occurred was:\n'
      '${message.toString()}',
    );
    embeddedExtensionController.extensionIFrame.contentWindow!.postMessage(
      message.jsify(),
      targetOrigin.toJS,
    );
  }

  String? _computeExpectedExtensionOrigin() {
    final uri = Uri.tryParse(embeddedExtensionController.extensionUrl);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return null;
    }
    try {
      return uri.origin;
    } on StateError {
      return null;
    }
  }

  void _handleMessage(Event e) {
    if (!e.isMessageEvent) return;
    final event = e as MessageEvent;

    final expectedSource =
        embeddedExtensionController.extensionIFrame.contentWindow;
    final source = event.source;
    if (expectedSource == null) return;
    if (source == null) {
      _log.warning(
        'Ignoring message event with null source (origin: ${event.origin}).',
      );
      return;
    }
    if (!source.strictEquals(expectedSource).toDart) {
      _log.fine(
        'Ignoring message event from unexpected source '
        '(origin: ${event.origin}).',
      );
      return;
    }

    final expectedOrigin = _expectedOrigin;
    if (expectedOrigin == null || event.origin != expectedOrigin) {
      _log.warning(
        'Ignoring message event from unexpected origin: ${event.origin}',
      );
      return;
    }

    final extensionEvent = tryParseExtensionEvent(event);
    if (extensionEvent != null) {
      onEventReceived(
        extensionEvent,
        onUnknownEvent: () => notificationService.push(
          'Unknown event received from extension: $extensionEvent}',
        ),
      );
    }
  }

  /// Sends [DevToolsExtensionEventType.ping] events to the extension until we
  /// receive the expected [DevToolsExtensionEventType.pong] response, or until
  /// [_pollUntilReadyTimeout] has passed.
  ///
  /// Returns whether the extension eventually became ready.
  Future<bool> _pingExtensionUntilReady() async {
    var ready = true;
    if (!_extensionHandlerReady.isCompleted) {
      _pollForExtensionHandlerReady = Timer.periodic(
        const Duration(milliseconds: 200),
        (_) {
          // Once the extension UI is ready, the extension will receive this
          // [DevToolsExtensionEventType.ping] message and return a
          // [DevToolsExtensionEventType.pong] message, handled in [_handleMessage].
          ping();
        },
      );

      await _extensionHandlerReady.future.timeout(
        _pollUntilReadyTimeout,
        onTimeout: () {
          ready = false;
          _pollForExtensionHandlerReady?.cancel();
        },
      );
      _pollForExtensionHandlerReady?.cancel();
    }
    return ready;
  }

  @override
  void dispose() {
    window.removeEventListener('message', _handleMessageListener);
    _handleMessageListener = null;
    _pollForExtensionHandlerReady?.cancel();
    super.dispose();
  }

  @override
  void ping() {
    _postMessage(DevToolsExtensionEvent(DevToolsExtensionEventType.ping));
  }

  @override
  void updateVmServiceConnection({required String? uri}) {
    _postMessage(
      DevToolsExtensionEvent(
        DevToolsExtensionEventType.vmServiceConnection,
        data: {ExtensionEventParameters.vmServiceConnectionUri: uri},
      ),
    );
  }

  @override
  void updateTheme({required String theme}) {
    assert(
      theme == ExtensionEventParameters.themeValueLight ||
          theme == ExtensionEventParameters.themeValueDark,
    );
    _postMessage(
      DevToolsExtensionEvent(
        DevToolsExtensionEventType.themeUpdate,
        data: {ExtensionEventParameters.theme: theme},
      ),
    );
  }

  @override
  void forceReload() {
    _postMessage(
      DevToolsExtensionEvent(DevToolsExtensionEventType.forceReload),
    );
  }

  @override
  void onEventReceived(
    DevToolsExtensionEvent event, {
    void Function()? onUnknownEvent,
  }) {
    // Ignore events that are not supported for the Extension => DevTools
    // direction.
    if (!event.type.supportedForDirection(ExtensionEventDirection.toDevTools)) {
      return;
    }

    switch (event.type) {
      case DevToolsExtensionEventType.pong:
        _extensionHandlerReady.safeComplete();
        break;
      case DevToolsExtensionEventType.vmServiceConnection:
        updateVmServiceConnection(
          uri: serviceConnection.serviceManager.serviceUri,
        );
        break;
      case DevToolsExtensionEventType.showNotification:
        _handleShowNotification(event);
      case DevToolsExtensionEventType.showBannerMessage:
        _handleShowBannerMessage(event);
      case DevToolsExtensionEventType.copyToClipboard:
        _handleCopyToClipboard(event);
      default:
        onUnknownEvent?.call();
    }
  }

  void _handleShowNotification(DevToolsExtensionEvent event) {
    final showNotificationEvent = ShowNotificationExtensionEvent.from(event);
    notificationService.push(showNotificationEvent.message);
  }

  void _handleShowBannerMessage(DevToolsExtensionEvent event) {
    final showBannerMessageEvent = ShowBannerMessageExtensionEvent.from(event);
    final bannerMessageType =
        BannerMessageType.parse(showBannerMessageEvent.bannerMessageType) ??
        BannerMessageType.warning;
    final screenId = embeddedExtensionController.extensionConfig.screenId;
    final bannerMessage = BannerMessage(
      messageType: bannerMessageType,
      key: Key(
        'ExtensionBannerMessage - $screenId - '
        '${showBannerMessageEvent.messageId}',
      ),
      screenId: screenId,
      dismissOnConnectionChanges:
          showBannerMessageEvent.dismissOnConnectionChanges,
      buildTextSpans: (_) => [
        TextSpan(
          text: showBannerMessageEvent.message,
          style: const TextStyle(fontSize: defaultFontSize),
        ),
      ],
    );
    bannerMessages.addMessage(
      bannerMessage,
      callInPostFrameCallback: false,
      ignoreIfAlreadyDismissed: showBannerMessageEvent.ignoreIfAlreadyDismissed,
    );
  }

  void _handleCopyToClipboard(DevToolsExtensionEvent event) {
    final copyToClipboardEvent = CopyToClipboardExtensionEvent.from(event);
    unawaited(
      copyToClipboard(
        copyToClipboardEvent.content,
        successMessage: copyToClipboardEvent.successMessage,
        showSuccessMessageOnFallback: true,
      ),
    );
  }
}
