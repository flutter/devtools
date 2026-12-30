// Copyright (c) 2025, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:material_ui/material_ui.dart';

import '../../shared/ui/tab.dart';

/// A widget that displays a tabbed view at the bottom of the DevTools screen.
///
/// This widget is used to host views like the console and the AI Assistant.
class BottomPane extends StatelessWidget {
  const BottomPane({super.key, required this.screenId, required this.tabs})
    : assert(tabs.length > 0);

  static const splitterKey = Key('Bottom Pane Splitter');

  final String screenId;
  final List<TabbedPane> tabs;

  @override
  Widget build(BuildContext context) {
    return AnalyticsTabbedView(
      gaScreen: screenId,
      tabs: tabs
          .map((tabbedPane) => (tab: tabbedPane.tab, tabView: tabbedPane))
          .toList(),
      staticSingleTab: true,
    );
  }
}

/// An interface for a widget that should be displayed as a tab in the
/// [BottomPane].
abstract class TabbedPane implements Widget {
  /// The tab to display for this pane.
  DevToolsTab get tab;
}
