// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:async';

import 'package:devtools_app_shared/ui.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/globals.dart';
import '../../shared/ui/common_widgets.dart';
import 'accessibility_controller.dart';

/// A pane that displays the accessibility overrides controls.
class AccessibilityOverridesPane extends StatelessWidget {
  const AccessibilityOverridesPane({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final controller = screenControllers.lookup<AccessibilityController>();
    return DevToolsAreaPane(
      header: const AreaPaneHeader(
        title: Text('Accessibility Overrides'),
        roundedTopBorder: false,
        includeTopBorder: false,
      ),
      child: Scrollbar(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(defaultSpacing),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Simulate and test accessibility settings on the connected device in real-time.',
                style: theme.subtleTextStyle,
              ),
              const SizedBox(height: defaultSpacing),
              const Divider(),
              const SizedBox(height: denseSpacing),
              _BrightnessOverride(controller: controller),
              const SizedBox(height: defaultSpacing),
              _ViewMetricsOverrides(controller: controller),
              const SizedBox(height: defaultSpacing),
              _ScreenReaderOverride(controller: controller),
              // Below all controls, so that they stay in place when the message
              // comes and goes during a hot restart.
              _UnavailableOverridesMessage(controller: controller),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccessibilityPanelLabel extends StatelessWidget {
  const _AccessibilityPanelLabel({
    required this.label,
    required this.description,
    this.enabled = true,
  });

  final String label;
  final String description;

  /// Whether the control that this label describes can be used.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: _controlTextStyle(theme, enabled: enabled)),
        const SizedBox(height: densePadding),
        Text(description, style: theme.subtleTextStyle),
      ],
    );
  }
}

/// The style of the label or the value of a control, which is dimmed while the
/// control cannot be used.
TextStyle _controlTextStyle(ThemeData theme, {required bool enabled}) {
  return enabled
      ? theme.boldTextStyle
      : theme.boldTextStyle.copyWith(color: theme.colorScheme.subtleTextColor);
}

class _BrightnessOverride extends StatelessWidget {
  const _BrightnessOverride({required this.controller});

  final AccessibilityController controller;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _AccessibilityPanelLabel(
          label: 'Brightness',
          description: 'Override the color scheme mode of the app.',
        ),
        const SizedBox(height: denseSpacing),
        ValueListenableBuilder<BrightnessOverride>(
          valueListenable: controller.brightness,
          builder: (context, value, _) {
            return RoundedDropDownButton<BrightnessOverride>(
              isExpanded: true,
              value: value,
              items: BrightnessOverride.values.map((option) {
                return DropdownMenuItem<BrightnessOverride>(
                  value: option,
                  child: Text(option.display),
                );
              }).toList(),
              onChanged: (newValue) {
                if (newValue != null) {
                  controller.brightness.value = newValue;
                }
              },
            );
          },
        ),
      ],
    );
  }
}

/// The controls of `ext.flutter.viewMetricsOverride`, which are disabled while
/// the app has not registered it.
class _ViewMetricsOverrides extends StatelessWidget {
  const _ViewMetricsOverrides({required this.controller});

  final AccessibilityController controller;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: controller.overridesAvailable,
      builder: (context, available, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _TextScaleOverride(controller: controller, enabled: available),
            const SizedBox(height: defaultSpacing),
            _SwitchOverride(
              label: 'Bold Text',
              description: 'Forces all text in the application to be bold.',
              value: controller.boldText,
              onChanged: available ? controller.setBoldText : null,
            ),
            const SizedBox(height: defaultSpacing),
            _SwitchOverride(
              label: 'High Contrast',
              description: 'Increases the contrast of text and icons.',
              value: controller.highContrast,
              onChanged: available ? controller.setHighContrast : null,
            ),
          ],
        );
      },
    );
  }
}

/// The switch of `ext.flutter.showSemanticsDebugger`, which is disabled while
/// the app has not registered it.
class _ScreenReaderOverride extends StatelessWidget {
  const _ScreenReaderOverride({required this.controller});

  final AccessibilityController controller;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: controller.screenReaderAvailable,
      builder: (context, available, _) {
        return _SwitchOverride(
          label: 'Screen Reader Debugger',
          description: 'Debug and test screen reader layouts.',
          value: controller.screenReader,
          onChanged: available ? controller.setScreenReader : null,
        );
      },
    );
  }
}

/// Explains why the currently unavailable controls are disabled.
class _UnavailableOverridesMessage extends StatelessWidget {
  const _UnavailableOverridesMessage({required this.controller});

  final AccessibilityController controller;

  static const _reason =
      'because the connected app has not started yet, is a profile build, or '
      'uses a Flutter version that does not support';

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: controller.overridesAvailable,
      builder: (context, overridesAvailable, _) {
        return ValueListenableBuilder<bool>(
          valueListenable: controller.screenReaderAvailable,
          builder: (context, screenReaderAvailable, _) {
            final message = switch ((
              overridesAvailable,
              screenReaderAvailable,
            )) {
              (true, true) => null,
              (false, true) =>
                'Text scale, bold text and high contrast are unavailable '
                    '$_reason them.',
              (true, false) =>
                'The screen reader debugger is unavailable $_reason it.',
              (false, false) =>
                'Text scale, bold text, high contrast and the screen reader '
                    'debugger are unavailable $_reason them.',
            };
            if (message == null) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: defaultSpacing),
              child: Text(message, style: Theme.of(context).subtleTextStyle),
            );
          },
        );
      },
    );
  }
}

class _TextScaleOverride extends StatefulWidget {
  const _TextScaleOverride({required this.controller, required this.enabled});

  final AccessibilityController controller;

  /// Whether the text scale can be changed.
  final bool enabled;

  @override
  State<_TextScaleOverride> createState() => _TextScaleOverrideState();
}

class _TextScaleOverrideState extends State<_TextScaleOverride> {
  static const _minTextScale = 0.5;
  static const _maxTextScale = 3.0;
  static const _textScaleDivisions = 25;
  static const _systemTextScaleLabel = 'System Default';
  static const _resetTooltip = 'Use the system text scale';

  /// The text scale that the user chose with the slider or the reset button,
  /// which the row shows until the app answers, or null if there is none.
  _PendingTextScale? _pending;

  @override
  void didUpdateWidget(_TextScaleOverride oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A drag that ends while the slider is disabled is not reported, which
    // would leave the dragged value in the row.
    if (!widget.enabled) _pending = null;
  }

  Future<void> _overrideTextScale(double? textScale) async {
    final pending = _PendingTextScale(textScale);
    setState(() => _pending = pending);
    try {
      await widget.controller.setTextScale(textScale);
    } finally {
      // The value of a later change stays until that change is done.
      if (mounted && identical(pending, _pending)) {
        setState(() => _pending = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enabled = widget.enabled;
    return ValueListenableBuilder<double?>(
      valueListenable: widget.controller.textScale,
      builder: (context, appTextScale, _) {
        final pending = _pending;
        final textScale = pending == null ? appTextScale : pending.textScale;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // The header fills the width, so that the value and the reset
            // button are at its end. In a narrow pane they wrap below the
            // label instead of squeezing it.
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: denseSpacing,
                runSpacing: densePadding,
                children: [
                  _AccessibilityPanelLabel(
                    label: 'Text Scale',
                    description: 'Scale the system font size.',
                    enabled: enabled,
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          // 1.0 is an override too, so the text scale of the
                          // platform is shown by name rather than as a factor.
                          textScale == null
                              ? _systemTextScaleLabel
                              : '${textScale.toStringAsFixed(2)}x',
                          style: _controlTextStyle(theme, enabled: enabled),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: denseSpacing),
                      DevToolsButton.iconOnly(
                        icon: Icons.restart_alt,
                        outlined: false,
                        tooltip: _resetTooltip,
                        onPressed: enabled && textScale != null
                            ? () => unawaited(_overrideTextScale(null))
                            : null,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: densePadding),
            Slider(
              value: (textScale ?? 1.0).clamp(_minTextScale, _maxTextScale),
              min: _minTextScale,
              max: _maxTextScale,
              divisions: _textScaleDivisions,
              onChanged: enabled
                  ? (value) =>
                        setState(() => _pending = _PendingTextScale(value))
                  : null,
              onChangeEnd: enabled
                  ? (value) => unawaited(_overrideTextScale(value))
                  : null,
            ),
          ],
        );
      },
    );
  }
}

/// A text scale that the user chose, which the app has not answered yet.
///
/// Every choice is a new object, so that the end of an earlier change does
/// not remove the value of a later one.
class _PendingTextScale {
  _PendingTextScale(this.textScale);

  /// The text scale factor, or null for the text scale of the platform.
  final double? textScale;
}

class _SwitchOverride extends StatefulWidget {
  const _SwitchOverride({
    required this.label,
    required this.description,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String description;

  /// Whether this override is on.
  final ValueListenable<bool> value;

  /// Called when the user toggles the switch, or null to disable the switch.
  ///
  /// The switch shows the new value until the returned future completes.
  final Future<void> Function(bool)? onChanged;

  @override
  State<_SwitchOverride> createState() => _SwitchOverrideState();
}

class _SwitchOverrideState extends State<_SwitchOverride> {
  /// The value that the switch shows after the user toggles it, until the
  /// change is done.
  bool? _pendingValue;

  /// Identifies the last toggle, so that the end of an earlier change does not
  /// clear the value of a later one.
  Object? _lastToggle;

  Future<void> _toggle(
    Future<void> Function(bool) onChanged,
    bool value,
  ) async {
    final toggle = _lastToggle = Object();
    setState(() => _pendingValue = value);
    try {
      await onChanged(value);
    } finally {
      if (mounted && identical(toggle, _lastToggle)) {
        setState(() => _pendingValue = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final onChanged = widget.onChanged;
    return Row(
      children: [
        Expanded(
          child: _AccessibilityPanelLabel(
            label: widget.label,
            description: widget.description,
            enabled: onChanged != null,
          ),
        ),
        ValueListenableBuilder<bool>(
          valueListenable: widget.value,
          builder: (context, isOn, _) => DevToolsSwitch(
            value: _pendingValue ?? isOn,
            onChanged: onChanged == null
                ? null
                : (value) => unawaited(_toggle(onChanged, value)),
          ),
        ),
      ],
    );
  }
}
