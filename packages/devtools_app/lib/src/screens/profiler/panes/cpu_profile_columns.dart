// Copyright (c) 2019, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:material_ui/material_ui.dart';

import '../../../shared/table/table.dart';
import '../../../shared/table/table_data.dart';
import '../../../shared/utils/profiler_utils.dart';
import '../cpu_profile_model.dart';

class SelfTimeColumn extends TimeAndPercentageColumn<CpuStackFrame> {
  SelfTimeColumn({
    super.titleTooltip,
    RichTooltipBuilder<CpuStackFrame>? dataTooltipProvider,
  }) : super(
         title: 'Self Time',
         timeProvider: (stackFrame) => stackFrame.selfTime,
         percentAsDoubleProvider: (stackFrame) => stackFrame.selfTimeRatio,
         richTooltipProvider: dataTooltipProvider,
         secondaryCompare: (stackFrame) => stackFrame.name,
       );
}

class TotalTimeColumn extends TimeAndPercentageColumn<CpuStackFrame> {
  TotalTimeColumn({
    super.titleTooltip,
    RichTooltipBuilder<CpuStackFrame>? dataTooltipProvider,
  }) : super(
         title: 'Total Time',
         timeProvider: (stackFrame) => stackFrame.totalTime,
         percentAsDoubleProvider: (stackFrame) => stackFrame.totalTimeRatio,
         richTooltipProvider: dataTooltipProvider,
         secondaryCompare: (stackFrame) => stackFrame.name,
       );
}

class MethodAndSourceColumn extends TreeColumnData<CpuStackFrame>
    implements ColumnRenderer<CpuStackFrame> {
  const MethodAndSourceColumn() : super('Method');

  @override
  String getValue(CpuStackFrame dataObject) => dataObject.name;

  @override
  String getDisplayValue(CpuStackFrame dataObject) {
    if (dataObject.packageUriWithSourceLine.isNotEmpty) {
      return '${dataObject.name}'
          '${MethodAndSourceDisplay.separator}'
          '(${dataObject.packageUriWithSourceLine})';
    }
    return dataObject.name;
  }

  @override
  Widget? build(
    BuildContext context,
    CpuStackFrame data, {
    bool isRowSelected = false,
    bool isRowHovered = false,
  }) {
    return MethodAndSourceDisplay(
      methodName: data.name,
      packageUri: data.packageUri,
      sourceLine: data.sourceLine,
    );
  }
}
