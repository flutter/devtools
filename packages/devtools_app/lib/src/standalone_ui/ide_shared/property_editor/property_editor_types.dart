// Copyright (c) 2025, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:collection/collection.dart';
import 'package:devtools_app_shared/utils.dart';
import 'package:meta/meta.dart';

import '../../../shared/editor/api_classes.dart';
import '../../../shared/primitives/utils.dart';

/// Record representing an option for an [EditableProperty].
typedef PropertyOption = ({String text, bool isDefault});

class EditableString extends EditableProperty {
  EditableString(super.argument);

  @override
  String? convertFromInputString(String? valueAsString) => valueAsString;

  @override
  String get dartType => 'String';

  @override
  bool isNully(String? inputValue) {
    return inputValue == null || inputValue == 'null';
  }
}

class EditableBool extends EditableProperty with FiniteValuesProperty {
  EditableBool(super.argument);

  @override
  Object? convertFromInputString(String? valueAsString) =>
      valueAsString == 'true' || valueAsString == 'false'
      ? valueAsString == 'true'
      : valueAsString; // The boolean value might be an expression.

  @override
  Set<PropertyOption> get propertyOptions {
    final shouldIncludeValueDisplay = ![
      'true',
      'false',
      'null',
    ].contains(valueDisplay);

    return {
      (text: 'true', isDefault: defaultValue == true),
      (text: 'false', isDefault: defaultValue == false),
      if (shouldIncludeValueDisplay)
        (
          text: valueDisplay,
          isDefault: hasDefault && defaultValue.toString() == valueDisplay,
        ),
      if (isNullable)
        (text: 'null', isDefault: hasDefault && defaultValue == null),
    };
  }
}

class EditableDouble extends EditableProperty with NumericProperty {
  EditableDouble(super.argument);

  @override
  double? convertFromInputString(String? valueAsString) =>
      toNumber(valueAsString) as double?;
}

class EditableInt extends EditableProperty with NumericProperty {
  EditableInt(super.argument);

  @override
  int? convertFromInputString(String? valueAsString) =>
      toNumber(valueAsString) as int?;
}

class EditableEnum extends EditableProperty with FiniteValuesProperty {
  EditableEnum(super.argument);

  @override
  String? convertFromInputString(String? valueAsString) =>
      valueAsString == null ? null : _enumLonghand(valueAsString);

  @override
  String get dartType => options?.first.split('.').first ?? type;

  @override
  String get valueDisplay =>
      _enumShorthand(displayValue ?? currentValue.toString());

  @override
  Set<PropertyOption> get propertyOptions {
    final longhandOptions = options ?? <String>[];
    final shorthandOptions = <PropertyOption>{};

    for (final option in longhandOptions) {
      final isDefault = hasDefault && option == defaultValue.toString();
      shorthandOptions.add((
        text: _enumShorthand(option),
        isDefault: isDefault,
      ));
    }
    final shorthandValueDisplay = _enumShorthand(valueDisplay);
    if (shorthandOptions.none(
      (option) => option.text == shorthandValueDisplay,
    )) {
      shorthandOptions.add((
        text: shorthandValueDisplay,
        isDefault: hasDefault && defaultValue == valueDisplay,
      ));
    }
    if (isNullable) {
      shorthandOptions.add((
        text: 'null',
        isDefault: hasDefault && defaultValue == null,
      ));
    }

    return shorthandOptions;
  }

  String _enumShorthand(String fullEnumValue) {
    if (fullEnumValue.startsWith(dartType)) {
      return fullEnumValue.split(dartType).last;
    }
    return fullEnumValue;
  }

  String _enumLonghand(String enumShorthandValue) {
    if (enumShorthandValue.startsWith('.')) {
      return '$dartType$enumShorthandValue';
    }
    return enumShorthandValue;
  }
}

class EditableProperty extends EditableArgument {
  EditableProperty(EditableArgument argument)
    : super(
        name: argument.name,
        type: argument.type,
        value: argument.value,
        hasDefault: argument.hasDefault,
        hasArgument: argument.hasArgument,
        defaultValue: argument.defaultValue,
        isNullable: argument.isNullable,
        isRequired: argument.isRequired,
        isEditable: argument.isEditable,
        isDeprecated: argument.isDeprecated,
        options: argument.options,
        displayValue: argument.displayValue,
        documentation: argument.documentation,
        errorText: argument.errorText,
      );

  String get dartType => type;

  String get displayType => isNullable ? '$dartType?' : dartType;

  String get typeError => 'Please enter ${addIndefiniteArticle(dartType)}.';

  String? inputValidator(String? _) {
    return null;
  }

  bool isNully(String? inputValue) {
    final isNull = inputValue == null || inputValue == 'null';
    final isEmpty = inputValue == '';
    return isNull || isEmpty;
  }

  @mustBeOverridden
  Object? convertFromInputString(String? _) {
    throw UnimplementedError();
  }

  bool matchesQuery(String query) {
    final regExpQuery = RegExp(query, caseSensitive: false);
    return name.caseInsensitiveContains(regExpQuery) ||
        valueDisplay.caseInsensitiveContains(regExpQuery) ||
        type.caseInsensitiveContains(regExpQuery);
  }
}

mixin NumericProperty on EditableProperty {
  @override
  String? inputValidator(String? inputValue) {
    // Permit sending null values with an empty input or with explicit "null".
    if (isNullable && isNully(inputValue)) {
      return null;
    }
    final numValue = toNumber(inputValue);
    if (numValue == null) {
      return typeError;
    }
    return null;
  }

  Object? toNumber(String? valueAsString) {
    if (valueAsString == null || valueAsString == '') return null;
    final isInt = type == 'int';
    return isInt ? int.tryParse(valueAsString) : double.tryParse(valueAsString);
  }
}

mixin FiniteValuesProperty on EditableProperty {
  Set<PropertyOption> get propertyOptions;
}

EditableProperty? argToProperty(EditableArgument argument) {
  switch (argument.type) {
    case boolType:
      return EditableBool(argument);
    case doubleType:
      return EditableDouble(argument);
    case enumType:
      return EditableEnum(argument);
    case intType:
      return EditableInt(argument);
    case stringType:
      return EditableString(argument);
    default:
      return null;
  }
}

/// Represents a "Wrap with" refactor action.
class WrapWithRefactorAction {
  WrapWithRefactorAction(this._refactor);

  final CodeActionCommand _refactor;

  String get label => _extractLabel(_refactor.title);

  String get command => _refactor.command;

  List<Object?> get args => _refactor.args;

  String _extractLabel(String title) {
    final wrapperName = title.split('Wrap with ').last;
    return wrapperName == 'widget...' ? 'Widget' : wrapperName;
  }
}

/// The following types should match those returned by the Analysis Server. See:
/// https://github.com/dart-lang/sdk/blob/154b473cdb65c2686bb44fedec03ba2deddb80fd/pkg/analysis_server/lib/src/lsp/handlers/custom/editable_arguments/handler_editable_arguments.dart#L182
const stringType = 'string';
const doubleType = 'double';
const intType = 'int';
const boolType = 'bool';
const enumType = 'enum';
