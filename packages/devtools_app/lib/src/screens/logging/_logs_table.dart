// Copyright (c) 2019, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:material_ui/material_ui.dart';

import '../../shared/primitives/utils.dart';
import '../../shared/table/table.dart';
import '_message_column.dart';
import '_when_column.dart';
import 'logging_controller.dart';

class LogsTable extends StatelessWidget {
  const LogsTable({
    super.key,
    required this.controller,
    required this.data,
    required this.selectionNotifier,
  });

  static const _logRowHeight = 45.0;

  final LoggingController controller;
  final List<LogData> data;
  final ValueNotifier<LogData?> selectionNotifier;

  static const whenColumn = WhenColumn();
  static const messageColumn = MessageColumn();
  static final columns = [whenColumn, messageColumn];

  @override
  Widget build(BuildContext context) {
    return SearchableFlatTable<LogData>(
      searchController: controller,
      keyFactory: (LogData data) => ValueKey<LogData>(data),
      data: data,
      dataKey: 'logs',
      autoScrollContent: true,
      startScrolledAtBottom: true,
      columns: columns,
      selectionNotifier: selectionNotifier,
      defaultSortColumn: whenColumn,
      defaultSortDirection: SortDirection.ascending,
      secondarySortColumn: messageColumn,
      rowHeight: _logRowHeight,
      tallHeaders: true,
    );
  }
}
