// Copyright (c) 2022, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:devtools_app_shared/ui.dart';
import 'package:flutter/widgets.dart';

import '../../../../shared/analytics/constants.dart' as gac;
import '../../../../shared/memory/class_name.dart';
import '../../../../shared/ui/common_widgets.dart';

class HeapClassView extends StatelessWidget {
  const HeapClassView({
    super.key,
    required this.theClass,
    required this.rootPackage,
    this.showCopyButton = false,
    this.copyGaItem,
  });

  final HeapClassName theClass;

  final bool showCopyButton;

  final String? copyGaItem;

  /// Root package of the application.
  final String? rootPackage;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: maybeWrapWithTooltip(
            tooltip:
                '${theClass.classType(rootPackage).classTooltip}\n${theClass.fullName}',
            child: Row(
              children: [
                theClass.classType(rootPackage).icon,
                const SizedBox(width: denseSpacing),
                Expanded(
                  child: Text(
                    theClass.shortName,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (showCopyButton)
          CopyToClipboardControl(
            dataProvider: () => theClass.fullName,
            tooltip: 'Copy full class name to clipboard.',
            size: tableIconSize,
            gaScreen: gac.memory,
            gaItem: copyGaItem,
          ),
      ],
    );
  }
}

/// Explains coloring for class types on the memory screen.
class ClassTypeLegend extends StatelessWidget {
  const ClassTypeLegend({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Class type legend:'),
        ...ClassType.values.map(
          (t) => Row(children: [t.icon, Text(' ${t.aliasDescription}')]),
        ),
      ],
    );
  }
}
