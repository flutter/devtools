// Copyright (c) 2022, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:async';

import 'package:material_ui/material_ui.dart' hide Stack;

import '../../../shared/primitives/listenable.dart';
import '../../diagnostics/dart_object_node.dart';
import '../../diagnostics/tree_builder.dart';
import '../../ui/tree_view.dart';
import 'display_provider.dart';

class ExpandableVariable extends StatelessWidget {
  const ExpandableVariable({
    super.key,
    this.variable,
    this.dataDisplayProvider,
    this.isSelectable = true,
    this.onCopy,
  });

  @visibleForTesting
  static const emptyExpandableVariableKey = Key('empty expandable variable');

  final DartObjectNode? variable;
  final Widget Function(DartObjectNode, void Function())? dataDisplayProvider;

  final bool isSelectable;
  final void Function(DartObjectNode)? onCopy;

  @override
  Widget build(BuildContext context) {
    final variable = this.variable;
    if (variable == null) {
      return const SizedBox(key: emptyExpandableVariableKey);
    }
    // TODO(kenz): preserve expanded state of tree on switching frames and
    // on stepping.
    return TreeView<DartObjectNode>(
      dataRootsListenable: FixedValueListenable<List<DartObjectNode>>([
        variable,
      ]),
      dataDisplayProvider:
          dataDisplayProvider ??
          (variable, onPressed) => DisplayProvider(
            variable: variable,
            onTap: onPressed,
            onCopy: onCopy,
          ),
      onItemSelected: onItemPressed,
      isSelectable: isSelectable,
    );
  }

  Future<void> onItemPressed(DartObjectNode v) async {
    // On expansion, lazily build the variables tree for performance reasons.
    if (v.isExpanded) {
      await v.children.map(buildVariablesTree).wait;
    }
  }
}
