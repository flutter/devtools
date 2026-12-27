// Copyright (c) 2025, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:devtools_app_shared/ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/analytics/analytics.dart' as ga;
import '../../../shared/analytics/constants.dart' as gac;
import '../../../shared/editor/api_classes.dart';
import '../../../shared/ui/common_widgets.dart';
import 'property_editor_controller.dart';
import 'property_editor_types.dart';

typedef ApplyRefactorFunction =
    Future<GenericApiResponse?> Function(WrapWithRefactorAction refactor);

/// Widget for displaying the available "Wrap with" refactors.
///
/// - The [mainRefactors] are each displayed in a [WrapWithButton].
/// - Any other refactors are menu options behind the [_WrapWithOverflowButton].
class WrapWithRefactors extends StatefulWidget {
  const WrapWithRefactors({
    required this.refactors,
    required this.controller,
    super.key,
  });

  static const wrapWithPrefix = 'Wrap with';
  static const buttonIconSize = actionsIconSize;
  static Color buttonColor(ThemeData theme) => theme.colorScheme.onSurface;

  final List<WrapWithRefactorAction> refactors;
  final PropertyEditorController controller;

  @override
  State<WrapWithRefactors> createState() => _WrapWithRefactorsState();
}

class _WrapWithRefactorsState extends State<WrapWithRefactors> {
  final _mainRefactorsGroup = <WrapWithRefactorAction>[];
  final _otherRefactorsGroup = <WrapWithRefactorAction>[];

  @override
  void initState() {
    super.initState();
    _categorizeAndSortRefactors();
  }

  @override
  void didUpdateWidget(covariant WrapWithRefactors oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refactors != oldWidget.refactors) {
      _categorizeAndSortRefactors();
    }
  }

  @override
  Widget build(BuildContext context) {
    final showMainRefactors = _mainRefactorsGroup.isNotEmpty;
    final showOtherRefactors = _otherRefactorsGroup.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.all(densePadding),
          child: Text('Wrap with:'),
        ),
        if (showMainRefactors)
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final refactor in _mainRefactorsGroup)
                Padding(
                  padding: const EdgeInsets.all(densePadding),
                  child: WrapWithButton(
                    refactor: refactor,
                    applyRefactor: _applyRefactor,
                  ),
                ),
              if (showOtherRefactors)
                Padding(
                  padding: const EdgeInsets.all(densePadding),
                  child: _WrapWithOverflowButton(
                    refactors: _otherRefactorsGroup,
                    applyRefactor: _applyRefactor,
                  ),
                ),
            ],
          ),
        const PaddedDivider.noPadding(),
      ],
    );
  }

  void _categorizeAndSortRefactors() {
    _mainRefactorsGroup.clear();
    _otherRefactorsGroup.clear();
    for (final refactor in widget.refactors) {
      final category = mainRefactors.contains(refactor.label)
          ? _mainRefactorsGroup
          : _otherRefactorsGroup;
      category.add(refactor);
    }
    // Sort the refactors to match the order in the mainRefactors set.
    final mainRefactorsOrder = mainRefactors.toList();
    _mainRefactorsGroup.sort((a, b) {
      return mainRefactorsOrder
          .indexOf(a.label)
          .compareTo(mainRefactorsOrder.indexOf(b.label));
    });
  }

  Future<GenericApiResponse?> _applyRefactor(WrapWithRefactorAction refactor) {
    ga.select(
      gac.PropertyEditorSidebar.id,
      gac.PropertyEditorSidebar.applyWrapWithRefactorRequest(
        refactorName: refactor.label,
      ),
    );

    return widget.controller.executeCommand(
      commandName: refactor.command,
      commandArgs: refactor.args,
    );
  }
}

/// Overflow button for any available refactors not in [mainRefactors].
class _WrapWithOverflowButton extends StatelessWidget {
  const _WrapWithOverflowButton({
    required this.refactors,
    required this.applyRefactor,
  });

  final List<WrapWithRefactorAction> refactors;
  final ApplyRefactorFunction applyRefactor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DevToolsTooltip(
      message: 'More widgets...',
      child: ContextMenuButton(
        color: WrapWithRefactors.buttonColor(theme),
        icon: Icons.arrow_drop_down,
        iconSize: WrapWithRefactors.buttonIconSize,
        buttonWidth: buttonMinWidth,
        style: _wrapWithButtonStyle,
        menuChildren: _refactorOptions(theme),
      ),
    );
  }

  List<Widget> _refactorOptions(ThemeData theme) {
    final colorScheme = theme.colorScheme;
    return refactors.map((refactor) {
      return MenuItemButton(
        style: MenuItemButton.styleFrom(
          foregroundColor: colorScheme.onSurface,
          backgroundColor: theme.isDarkTheme
              ? colorScheme.surface.brighten()
              : colorScheme.surface.darken(),
        ),
        onPressed: () async {
          await applyRefactor(refactor);
        },
        child: Text(refactor.label),
      );
    }).toList();
  }
}

/// A button which triggers a single "Wrap with" refactor.
@visibleForTesting
class WrapWithButton extends StatelessWidget {
  const WrapWithButton({
    super.key,
    required this.refactor,
    required this.applyRefactor,
  });

  final WrapWithRefactorAction refactor;
  final ApplyRefactorFunction applyRefactor;

  // TODO(elliette): Move the inspector icons into a common directory.
  static const _iconAssetPath = 'icons/inspector/widget_icons/';
  static const _textButtonFontSize = 16.0;

  String? get _iconAsset {
    if (!_refactorsWithIconAsset.contains(refactor.label)) {
      return null;
    }

    return '$_iconAssetPath${refactor.label.toLowerCase()}.png';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final iconAsset = _iconAsset;

    return DevToolsTooltip(
      message: refactor.label,
      child: TextButton(
        style: _wrapWithButtonStyle,
        child: iconAsset != null
            ? Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Image.asset(
                    iconAsset,
                    height: WrapWithRefactors.buttonIconSize,
                    color: WrapWithRefactors.buttonColor(theme),
                  ),
                ],
              )
            : _buttonText(theme: theme),
        onPressed: () async {
          await applyRefactor(refactor);
        },
      ),
    );
  }

  Text _buttonText({required ThemeData theme}) {
    final label = refactor.label;
    assert(label.isNotEmpty);
    // Show the first letter of the label as the icon.
    if (_refactorsWithLetterIcon.contains(label)) {
      return Text(
        label[0],
        style: theme.regularTextStyle.copyWith(
          fontWeight: FontWeight.bold,
          fontSize: _textButtonFontSize,
          color: WrapWithRefactors.buttonColor(theme),
        ),
      );
    }

    return Text(label, style: theme.regularTextStyle);
  }
}

const _wrapWithButtonBorderRadius = 4.0;

final _wrapWithButtonStyle = TextButton.styleFrom(
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(_wrapWithButtonBorderRadius),
  ),
  padding: const EdgeInsets.all(densePadding),
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  minimumSize: const Size.square(buttonMinWidth),
);

const _wrapWithPadding = 'Padding';
const _wrapWithContainer = 'Container';
const _wrapWithColumn = 'Column';
const _wrapWithRow = 'Row';
const _wrapWithCenter = 'Center';
const _wrapWithSizedBox = 'SizedBox';
const _wrapWithWidget = 'Widget';

const _refactorsWithIconAsset = {
  _wrapWithPadding,
  _wrapWithContainer,
  _wrapWithColumn,
  _wrapWithRow,
  _wrapWithCenter,
  _wrapWithSizedBox,
};

const _refactorsWithLetterIcon = {_wrapWithWidget};

@visibleForTesting
const mainRefactors = {..._refactorsWithLetterIcon, ..._refactorsWithIconAsset};
