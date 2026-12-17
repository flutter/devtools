// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:devtools_app_shared/ui.dart';
import 'package:devtools_app_shared/utils.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/framework/screen.dart';
import '../../shared/globals.dart';
import 'accessibility_controller.dart';
import 'overrides_pane.dart';
import 'semantics_node_details_pane.dart';
import 'semantics_tree_pane.dart';

export 'overrides_pane.dart';
export 'semantics_tree_pane.dart';

/// A screen that displays accessibility information.
class AccessibilityScreen extends Screen {
  AccessibilityScreen() : super.fromMetaData(ScreenMetaData.accessibility);

  @override
  Widget buildScreenBody(BuildContext context) =>
      const AccessibilityScreenBody();
}

class AccessibilityScreenBody extends StatefulWidget {
  const AccessibilityScreenBody({super.key});

  @override
  State<AccessibilityScreenBody> createState() =>
      _AccessibilityScreenBodyState();
}

class _AccessibilityScreenBodyState extends State<AccessibilityScreenBody>
    with AutoDisposeMixin {
  // ignore: unused-code, temporarily ignore since this screen is under active development.
  late AccessibilityController controller;

  /// The initial split fractions for the three screen panes:
  /// - [AccessibilitySemanticsTreePane]: 35%
  /// - [SemanticsNodeDetailsPane]: 35%
  /// - [AccessibilityOverridesPane]: 30%
  static const _initialFractions = [0.35, 0.35, 0.3];

  @override
  void initState() {
    super.initState();
    // ignore: unused-code, temporarily ignore since this screen is under active development.
    controller = screenControllers.lookup<AccessibilityController>();
  }

  @override
  Widget build(BuildContext context) {
    final splitAxis = _splitAxisFor(context);
    return SplitPane(
      axis: splitAxis,
      initialFractions: _initialFractions,
      children: const [
        AccessibilitySemanticsTreePane(),
        SemanticsNodeDetailsPane(),
        AccessibilityOverridesPane(),
      ],
    );
  }

  Axis _splitAxisFor(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    return screenSize.width > 1000 ? Axis.horizontal : Axis.vertical;
  }
}
