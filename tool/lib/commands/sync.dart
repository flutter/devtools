// Copyright (c) 2023, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:args/command_runner.dart';
import 'package:io/io.dart';

import '../utils.dart';
import 'shared.dart';

class SyncCommand extends Command {
  SyncCommand() {
    argParser.addUpdateOnPathFlag();
  }

  @override
  String get name => 'sync';

  @override
  String get description =>
      'Syncs the DevTools repo to HEAD, upgrades dependencies, and performs code generation.';

  @override
  Future run() async {
    final processManager = ProcessManager();
    await processManager.runProcess(
      CliCommand.git(['pull', 'upstream', 'master']),
    );
    final updateOnPath =
        argResults![SharedCommandArgs.updateOnPath.flagName] as bool;
    await processManager.runProcess(
      CliCommand.tool([
        'update-flutter-sdk',
        if (updateOnPath) SharedCommandArgs.updateOnPath.asArg(),
      ]),
    );
    await processManager.runProcess(
      CliCommand.tool(['generate-code', '--upgrade']),
    );
  }
}
