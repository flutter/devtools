// Copyright (c) 2019, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import '../../shared/table/table_data.dart';
import 'logging_controller.dart';

class WhenColumn extends ColumnData<LogData> {
  const WhenColumn() : super('When', fixedWidthPx: 80);

  @override
  bool get supportsSorting => false;

  @override
  bool get numeric => true;

  @override
  int getValue(LogData dataObject) => dataObject.timestamp ?? -1;

  @override
  String getDisplayValue(LogData dataObject) => dataObject.timestamp == null
      ? ''
      : timeFormat.format(
          DateTime.fromMillisecondsSinceEpoch(dataObject.timestamp!),
        );

  @override
  String getTooltip(LogData dataObject) => dataObject.timestamp == null
      ? ''
      : dateTimeFormat.format(
          DateTime.fromMillisecondsSinceEpoch(dataObject.timestamp!),
        );
}
