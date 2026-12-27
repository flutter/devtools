// Copyright (c) 2022, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:async';

import 'package:devtools_app_shared/ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/analytics/analytics.dart' as ga;
import '../../../../shared/analytics/constants.dart' as gac;
import '../../../../shared/memory/class_name.dart';
import '../../../../shared/ui/common_widgets.dart';
import '../heap/class_filter.dart';

String _adaptRootPackageForFilter(String? rootPackage) {
  if (rootPackage == null || rootPackage.isEmpty) return '';
  return '$rootPackage/';
}

class ClassFilterButton extends StatelessWidget {
  ClassFilterButton(this.data, {super.key})
    : _rootPackage = _adaptRootPackageForFilter(data.rootPackage);

  final ClassFilterData data;
  final String _rootPackage;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ClassFilter>(
      valueListenable: data.filter,
      builder: (context, filter, _) {
        return DevToolsFilterButton(
          onPressed: () {
            ga.select(gac.memory, gac.MemoryEvents.diffSnapshotFilter.name);

            unawaited(
              showDialog(
                context: context,
                builder: (context) => ClassFilterDialog(
                  filter,
                  onChanged: data.onChanged,
                  rootPackage: _rootPackage,
                ),
              ),
            );
          },
          isFilterActive: !filter.isEmpty,
          message: filter.buttonTooltip,
          outlined: false,
        );
      },
    );
  }
}

@visibleForTesting
class ClassFilterDialog extends StatefulWidget {
  const ClassFilterDialog(
    this.classFilter, {
    super.key,
    required this.onChanged,
    required this.rootPackage,
  });

  final ClassFilter classFilter;
  final void Function(ClassFilter filter) onChanged;
  final String rootPackage;

  @override
  State<ClassFilterDialog> createState() => _ClassFilterDialogState();
}

class _ClassFilterDialogState extends State<ClassFilterDialog> {
  late ClassFilterType _type;
  final _except = TextEditingController();
  final _only = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadStateFromFilter(widget.classFilter);
  }

  @override
  void dispose() {
    _except.dispose();
    _only.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant ClassFilterDialog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.classFilter != widget.classFilter) {
      _loadStateFromFilter(widget.classFilter);
    }
  }

  void _loadStateFromFilter(ClassFilter filter) {
    _type = filter.filterType;
    _except.text = filter.except;
    _only.text = filter.only ?? widget.rootPackage;
  }

  @override
  Widget build(BuildContext context) {
    const textFieldLeftPadding = 40.0;
    void onTypeChanged(ClassFilterType? type) => setState(() => _type = type!);

    Widget radio(ClassFilterType type, String label) => Row(
      children: [
        Radio<ClassFilterType>(
          value: type,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          key: Key(type.toString()),
        ),
        Expanded(child: Text(label, overflow: TextOverflow.ellipsis)),
      ],
    );

    Widget textField(TextEditingController controller) => Padding(
      padding: const EdgeInsets.only(left: textFieldLeftPadding),
      child: TextField(
        style: Theme.of(context).regularTextStyle,
        decoration: const InputDecoration(
          contentPadding: EdgeInsets.all(denseSpacing),
          border: OutlineInputBorder(),
        ),
        keyboardType: TextInputType.multiline,
        maxLines: null,
        controller: controller,
      ),
    );

    return StateUpdateDialog(
      title: 'Filter Classes and Packages',
      helpBuilder: _helpBuilder,
      onResetDefaults: () {
        ga.select(gac.memory, gac.MemoryEvents.diffSnapshotFilterReset.name);
        setState(() => _loadStateFromFilter(ClassFilter.theDefault()));
      },
      onApply: () {
        ga.select(
          gac.memory,
          '${gac.MemoryEvents.diffSnapshotFilterType.name}-$_type',
        );
        final newFilter = ClassFilter(
          filterType: _type,
          except: _except.text,
          only: _only.text,
        );
        widget.onChanged(newFilter);
      },
      child: RadioGroup(
        groupValue: _type,
        onChanged: onTypeChanged,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            radio(ClassFilterType.showAll, 'Show all classes'),
            const SizedBox(height: defaultSpacing),
            radio(ClassFilterType.except, 'Show all classes except:'),
            textField(_except),
            const SizedBox(height: defaultSpacing),
            radio(ClassFilterType.only, 'Show only:'),
            textField(_only),
          ],
        ),
      ),
    );
  }
}

Widget _helpBuilder(BuildContext context) {
  final textStyle = DialogHelpText.textStyle(context);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(_helpText, style: textStyle),
      ...ClassType.values.map(
        (t) => Row(
          children: [
            t.icon,
            Text(' ${t.alias} - for ${t.aliasDescription}', style: textStyle),
            CopyToClipboardControl(
              dataProvider: () => t.alias,
              size: tableIconSize,
            ),
          ],
        ),
      ),
    ],
  );
}

const _helpText =
    'Choose and customize the filter.\n'
    'List full or partial class names separated by new lines. For example:\n\n'
    '  package:myPackage/src/myFolder/myLibrary.dart/MyClass\n'
    '  MyClass\n'
    '  package:myPackage/src/\n\n'
    'Use aliases to filter classes by type:\n';
