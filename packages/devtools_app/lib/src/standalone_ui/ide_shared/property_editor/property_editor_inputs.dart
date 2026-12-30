// Copyright (c) 2025, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:async';

import 'package:devtools_app_shared/ui.dart';
import 'package:devtools_app_shared/utils.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/analytics/analytics.dart' as ga;
import '../../../shared/analytics/constants.dart' as gac;
import '../../../shared/editor/api_classes.dart';
import 'property_editor_controller.dart';
import 'property_editor_types.dart';

class BooleanInput extends StatelessWidget {
  const BooleanInput({
    super.key,
    required this.property,
    required this.editProperty,
  });

  final FiniteValuesProperty property;
  final EditArgumentFunction editProperty;

  @override
  Widget build(BuildContext context) {
    return _DropdownInput<Object>(
      property: property,
      editProperty: editProperty,
    );
  }
}

class DoubleInput extends StatelessWidget {
  const DoubleInput({
    super.key,
    required this.property,
    required this.editProperty,
  });

  final NumericProperty property;
  final EditArgumentFunction editProperty;

  @override
  Widget build(BuildContext context) {
    return _TextInput<double>(property: property, editProperty: editProperty);
  }
}

class EnumInput extends StatelessWidget {
  const EnumInput({
    super.key,
    required this.property,
    required this.editProperty,
  });

  final FiniteValuesProperty property;
  final EditArgumentFunction editProperty;

  @override
  Widget build(BuildContext context) {
    return _DropdownInput<String>(
      property: property,
      editProperty: editProperty,
    );
  }
}

class IntegerInput extends StatelessWidget {
  const IntegerInput({
    super.key,
    required this.property,
    required this.editProperty,
  });

  final NumericProperty property;
  final EditArgumentFunction editProperty;

  @override
  Widget build(BuildContext context) {
    return _TextInput<int>(property: property, editProperty: editProperty);
  }
}

class StringInput extends StatelessWidget {
  const StringInput({
    super.key,
    required this.property,
    required this.editProperty,
  });

  final EditableProperty property;
  final EditArgumentFunction editProperty;

  @override
  Widget build(BuildContext context) {
    return _TextInput<String>(property: property, editProperty: editProperty);
  }
}

class _DropdownInput<T> extends StatefulWidget {
  const _DropdownInput({
    super.key,
    required this.property,
    required this.editProperty,
  });

  final FiniteValuesProperty property;
  final EditArgumentFunction editProperty;

  @override
  State<_DropdownInput<T>> createState() => _DropdownInputState<T>();
}

class _DropdownInputState<T> extends State<_DropdownInput<T>>
    with _PropertyInputMixin<_DropdownInput<T>, T> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DropdownButtonFormField(
      initialValue: widget.property.valueDisplay,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: (text) => inputValidator(text, property: widget.property),
      decoration: decoration(
        widget.property,
        theme: theme,
        padding: denseSpacing,
      ),
      isExpanded: true,
      selectedItemBuilder: (context) =>
          _dropdownItems(withDefaultLabels: false),
      items: _dropdownItems(withDefaultLabels: true),
      onChanged: (newValue) async {
        if (newValue != widget.property.valueDisplay) {
          await editProperty(
            widget.property,
            valueAsString: newValue,
            editPropertyCallback: widget.editProperty,
          );
        }
      },
    );
  }

  List<DropdownMenuItem> _dropdownItems({required bool withDefaultLabels}) =>
      widget.property.propertyOptions.map((option) {
        return DropdownMenuItem(
          value: option.text,
          child: _DropdownContent(
            option: option,
            showDefaultLabel: withDefaultLabels,
          ),
        );
      }).toList();
}

class _DropdownContent extends StatelessWidget {
  const _DropdownContent({
    required this.option,
    required this.showDefaultLabel,
  });

  final PropertyOption option;
  final bool showDefaultLabel;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            option.text,
            style: Theme.of(context).fixedFontStyle,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (showDefaultLabel && option.isDefault)
          const RoundedLabel(
            labelText: 'D',
            tooltipText: 'Matches the default value.',
          ),
      ],
    );
  }
}

class _TextInput<T> extends StatefulWidget {
  const _TextInput({
    super.key,
    required this.property,
    required this.editProperty,
  });

  final EditableProperty property;
  final EditArgumentFunction editProperty;

  @override
  State<_TextInput> createState() => _TextInputState<T>();
}

class _TextInputState<T> extends State<_TextInput<T>>
    with _PropertyInputMixin<_TextInput<T>, T>, AutoDisposeMixin {
  static const _paddingDiffComparedToDropdown = 1.0;

  // ignore: dispose-fields, false positive. Disposed via autoDisposeFocusNode.
  late final FocusNode _focusNode;

  late final TextEditingController _controller;

  late String _currentValue;

  @override
  void initState() {
    super.initState();
    _currentValue = widget.property.valueDisplay;
    _focusNode = FocusNode(debugLabel: 'text-input-${widget.property.name}');
    _controller = TextEditingController(text: widget.property.valueDisplay);

    addAutoDisposeListener(_focusNode, () async {
      if (_focusNode.hasFocus) return;
      // Edit property when clicking or tabbing away from input.
      await _editProperty();
    });
    autoDisposeFocusNode(_focusNode);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(_TextInput<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.property != widget.property) {
      _setValueAndMaintainSelection(widget.property.valueDisplay);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return TextFormField(
      focusNode: _focusNode,
      controller: _controller,
      enabled: widget.property.isEditable,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: (text) => inputValidator(text, property: widget.property),
      inputFormatters: [FilteringTextInputFormatter.singleLineFormatter],
      decoration: decoration(
        widget.property,
        theme: theme,
        // Note: The text input has an extra pixel compared to the dropdown
        // input. Therefore, to have their sizes match, subtract a half pixel
        // from the padding.
        padding: defaultSpacing - (_paddingDiffComparedToDropdown / 2),
      ),
      style: theme.fixedFontStyle,
      onChanged: (newValue) {
        clearServerError();
        setState(() {
          _currentValue = newValue;
        });
      },
      onEditingComplete: _editProperty,
    );
  }

  Future<void> _editProperty() async {
    await editProperty(
      widget.property,
      valueAsString: _currentValue,
      editPropertyCallback: widget.editProperty,
    );
  }

  /// Sets the text field's value to [newValue].
  ///
  /// Determines what the correct text selection should be based on the previous
  /// selection. Without this, the entire text field contents would be selected
  /// after editing a property. For details, see:
  /// https://github.com/flutter/flutter/issues/161596
  void _setValueAndMaintainSelection(String newValue) {
    final previousSelection = _controller.selection;
    // If the previous selection is in range of the new text, use it. Otherwise,
    // set the empty selection at the end of the string.
    final newSelection =
        (newValue.length < previousSelection.end ||
            newValue.length < previousSelection.start)
        ? TextSelection.collapsed(offset: newValue.length)
        : previousSelection;
    // Set the new value in the controller with the new selection.
    _controller.value = TextEditingValue(
      text: newValue,
      selection: newSelection,
    );
  }
}

mixin _PropertyInputMixin<T extends StatefulWidget, U> on State<T> {
  String? _serverError;

  Future<void> editProperty(
    EditableProperty property, {
    required EditArgumentFunction editPropertyCallback,
    required String? valueAsString,
  }) async {
    // If no changes have been made to the property, don't send an edit request.
    if (property.valueDisplay == valueAsString) return;

    clearServerError();
    final argName = property.name;
    ga.select(
      gac.PropertyEditorSidebar.id,
      gac.PropertyEditorSidebar.applyEditRequest(
        argName: property.name,
        argType: property.type,
      ),
    );
    final editToNull = property.isNullable && property.isNully(valueAsString);
    final value = editToNull
        ? null
        : property.convertFromInputString(valueAsString) as U?;
    final response = await editPropertyCallback(name: argName, value: value);
    _handleServerResponse(response, property: property);
  }

  InputDecoration decoration(
    EditableProperty property, {
    required ThemeData theme,
    required double padding,
  }) {
    return InputDecoration(
      contentPadding: EdgeInsets.all(padding),
      helperText: property.isRequired ? '*required' : '',
      errorText: property.errorText,
      isDense: true,
      label: inputLabel(property, theme: theme),
      border: const OutlineInputBorder(),
      floatingLabelBehavior: FloatingLabelBehavior.always,
    );
  }

  Widget inputLabel(EditableProperty property, {required ThemeData theme}) {
    // Flutter scales down the label font size by 75%, therefore we need to
    // increase the size to make it legible.
    final fixedFontStyle = theme.fixedFontStyle.copyWith(
      fontSize: defaultFontSize + 1,
    );
    return RichText(
      overflow: TextOverflow.ellipsis,
      text: TextSpan(
        text: '${property.displayType} ',
        style: fixedFontStyle,
        children: [
          TextSpan(
            text: property.name,
            style: fixedFontStyle.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.primary,
            ),
            children: [
              TextSpan(
                text: property.isRequired ? '*' : '',
                style: fixedFontStyle,
              ),
            ],
          ),
        ],
      ),
    );
  }

  String? inputValidator(String? input, {required EditableProperty property}) {
    if (_serverError != null) return _serverError;
    return property.inputValidator(input);
  }

  void clearServerError() {
    setState(() {
      _serverError = null;
    });
  }

  void _handleServerResponse(
    GenericApiResponse? errorResponse, {
    required EditableProperty property,
  }) {
    final succeeded = errorResponse == null || errorResponse.success;
    if (!succeeded) {
      setState(() {
        _serverError = _errorMessage(errorResponse, property: property);
      });
      ga.reportError('property-editor $_serverError');
    }
    ga.select(
      gac.PropertyEditorSidebar.id,
      gac.PropertyEditorSidebar.applyEditComplete(
        argName: property.name,
        argType: property.type,
        succeeded: succeeded,
      ),
    );
  }

  String _errorMessage(
    GenericApiResponse errorResponse, {
    required EditableProperty property,
  }) {
    final errorType = EditArgumentError.fromCode(errorResponse.errorCode);
    final messageFromType = errorType?.message;
    final messageFromResponse = errorResponse.errorMessage;
    final errorMessage =
        (messageFromType != null && messageFromResponse != null)
        ? '$messageFromType / $messageFromResponse'
        : messageFromType ?? messageFromResponse ?? 'Unknown error.';
    final propertyInfo = '(Property: ${property.name})';
    final errorCode = errorType?.code != null ? '${errorType!.code}: ' : '';
    return '$errorCode$errorMessage $propertyInfo';
  }
}
