// Copyright (c) 2025, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:devtools_app_shared/service.dart';
import 'package:devtools_app_shared/ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/globals.dart';
import '../../shared/ui/common_widgets.dart';

/// An overlay to show when we are not connected to DTD based on the
/// [DTDConnectionState] classes.
class NotConnectedOverlay extends StatefulWidget {
  const NotConnectedOverlay(this.connectionState, {super.key});

  final DTDConnectionState connectionState;

  @override
  State<NotConnectedOverlay> createState() => _NotConnectedOverlayState();
}

class _NotConnectedOverlayState extends State<NotConnectedOverlay> {
  @override
  Widget build(BuildContext context) {
    final connectionState = widget.connectionState;
    final theme = Theme.of(context);

    final showSpinner = connectionState is! ConnectionFailedDTDState;
    final showReconnectButton = connectionState is ConnectionFailedDTDState;
    final stateLabel = switch (connectionState) {
      NotConnectedDTDState() => 'Waiting to connect...',
      ConnectingDTDState() => 'Connecting...',
      WaitingToRetryDTDState(seconds: final seconds) =>
        'Reconnecting in $seconds...',
      ConnectionFailedDTDState() => 'Connection Failed',
      // We should never present this widget when connected, but provide a label
      // for debugging if it happens.
      ConnectedDTDState() => 'Connected',
    };

    return DevToolsOverlay(
      fullScreen: true,
      content: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (showSpinner) ...const [
            CircularProgressIndicator(),
            SizedBox(height: defaultSpacing),
          ],
          Text(stateLabel, style: theme.textTheme.headlineMedium),
          if (showReconnectButton)
            ElevatedButton(
              onPressed: () => dtdManager.reconnect(),
              child: const Text('Retry'),
            ),
        ],
      ),
    );
  }
}
