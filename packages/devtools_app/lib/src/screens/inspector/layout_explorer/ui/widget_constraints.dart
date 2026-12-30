// Copyright (c) 2024, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:devtools_app_shared/ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/primitives/math_utils.dart';
import '../../../../shared/primitives/utils.dart';
import '../../inspector_data_models.dart';
import 'arrow.dart';
import 'dimension.dart';
import 'theme.dart';
import 'utils.dart';

class VisualizeWidthAndHeightWithConstraints extends StatelessWidget {
  const VisualizeWidthAndHeightWithConstraints({
    super.key,
    required this.properties,
    double? arrowHeadSize,
    required this.child,
    this.warnIfUnconstrained = true,
  }) : arrowHeadSize = arrowHeadSize ?? defaultIconSize;

  final Widget child;
  final LayoutProperties properties;
  final double arrowHeadSize;
  final bool warnIfUnconstrained;

  @override
  Widget build(BuildContext context) {
    final propertiesLocal = properties;
    final showChildrenWidthsSum =
        propertiesLocal is FlexLayoutProperties &&
        propertiesLocal.isOverflowWidth;
    const bottomHeight = widthAndConstraintIndicatorSize;
    const rightWidth = heightAndConstraintIndicatorSize;
    final colorScheme = Theme.of(context).colorScheme;

    final showOverflowHeight =
        properties is FlexLayoutProperties && propertiesLocal.isOverflowHeight;
    final heightDescription = RotatedBox(
      quarterTurns: 1,
      child: dimensionDescription(
        TextSpan(
          children: [
            TextSpan(text: propertiesLocal.describeHeight()),
            if (propertiesLocal.constraints != null) ...[
              if (!showOverflowHeight) const TextSpan(text: '\n'),
              TextSpan(
                text: ' (${propertiesLocal.describeHeightConstraints()})',
                style:
                    propertiesLocal.constraints!.hasBoundedHeight ||
                        !warnIfUnconstrained
                    ? null
                    : TextStyle(color: colorScheme.unconstrainedColor),
              ),
            ],
            if (showOverflowHeight)
              TextSpan(
                text:
                    '\nchildren take: '
                    '${toStringAsFixed(sum(propertiesLocal.childrenHeights))}',
              ),
          ],
        ),
        propertiesLocal.isOverflowHeight,
        colorScheme,
      ),
    );
    final right = Container(
      margin: const EdgeInsets.only(
        top: margin,
        left: margin,
        bottom: bottomHeight,
        right: minPadding, // custom margin for not sticking to the corner
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final displayHeightOutsideArrow =
              constraints.maxHeight < minHeightToDisplayHeightInsideArrow;
          return Row(
            children: [
              Truncateable(
                truncate: !displayHeightOutsideArrow,
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: arrowMargin),
                  child: ArrowWrapper.bidirectional(
                    arrowColor: heightIndicatorColor,
                    arrowStrokeWidth: arrowStrokeWidth,
                    arrowHeadSize: arrowHeadSize,
                    direction: Axis.vertical,
                    child: displayHeightOutsideArrow ? null : heightDescription,
                  ),
                ),
              ),
              if (displayHeightOutsideArrow) Flexible(child: heightDescription),
            ],
          );
        },
      ),
    );

    final widthDescription = dimensionDescription(
      TextSpan(
        children: [
          TextSpan(text: '${propertiesLocal.describeWidth()}; '),
          if (propertiesLocal.constraints != null) ...[
            if (!showChildrenWidthsSum) const TextSpan(text: '\n'),
            TextSpan(
              text: '(${propertiesLocal.describeWidthConstraints()})',
              style:
                  propertiesLocal.constraints!.hasBoundedWidth ||
                      !warnIfUnconstrained
                  ? null
                  : TextStyle(color: colorScheme.unconstrainedColor),
            ),
          ],
          if (showChildrenWidthsSum)
            TextSpan(
              text:
                  '\nchildren take '
                  '${toStringAsFixed(sum(propertiesLocal.childrenWidths))}',
            ),
        ],
      ),
      propertiesLocal.isOverflowWidth,
      colorScheme,
    );
    final bottom = Container(
      margin: const EdgeInsets.only(
        top: margin,
        left: margin,
        right: rightWidth,
        bottom: minPadding,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxWidth = constraints.maxWidth;
          final displayWidthOutsideArrow =
              maxWidth < minWidthToDisplayWidthInsideArrow;
          return Column(
            children: [
              Truncateable(
                truncate: !displayWidthOutsideArrow,
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: arrowMargin),
                  child: ArrowWrapper.bidirectional(
                    arrowColor: widthIndicatorColor,
                    arrowHeadSize: arrowHeadSize,
                    arrowStrokeWidth: arrowStrokeWidth,
                    direction: Axis.horizontal,
                    child: displayWidthOutsideArrow ? null : widthDescription,
                  ),
                ),
              ),
              if (displayWidthOutsideArrow)
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.only(top: minPadding),
                    child: widthDescription,
                  ),
                ),
            ],
          );
        },
      ),
    );
    return BorderLayout(
      center: child,
      right: right,
      rightWidth: rightWidth,
      bottom: bottom,
      bottomHeight: bottomHeight,
    );
  }
}
