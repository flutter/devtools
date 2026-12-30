// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:convert';

import 'package:devtools_shared/src/server/file_system.dart' hide fileSystem;
import 'package:file/memory.dart';
import 'package:path/path.dart' as path;
import 'package:test/test.dart';

void main() {
  group('LocalFileSystem.devToolsFileFromPath', () {
    late MemoryFileSystem fs;

    setUp(() {
      fs = MemoryFileSystem();
      fs
          .directory(FileSystemExtension.devToolsDir)
          .parent
          .createSync(recursive: true);
    });

    group('path validation', () {
      // These inputs must be rejected before any filesystem access so that reads
      // stay confined to the ~/.flutter-devtools/ directory.

      test('rejects absolute paths', () {
        final root = path.style == .windows ? 'C:\\' : '/';
        // `path.join()` discards the base directory when its second argument is
        // absolute, so an absolute path would otherwise escape the DevTools
        // directory and read an arbitrary file on disk.
        expect(
          fs.devToolsFileFromPath(path.join('${root}etc', 'passwd')),
          isNull,
        );
        expect(
          fs.devToolsFileFromPath(
            path.join('${root}absolute', 'path', 'to', 'file.json'),
          ),
          isNull,
        );
      });

      test('rejects paths containing ".."', () {
        expect(fs.devToolsFileFromPath('..'), isNull);
        expect(
          fs.devToolsFileFromPath(path.join('..', '..', '..', 'etc', 'passwd')),
          isNull,
        );
        expect(
          fs.devToolsFileFromPath(
            path.join('subdir', '..', '..', 'escape.json'),
          ),
          isNull,
        );
      });
    });

    test('returns file when path is valid and file exists', () {
      final testFile = fs.file(
        path.join(FileSystemExtension.devToolsDir, 'sub', 'file.json'),
      )..createSync(recursive: true);

      final file = fs.devToolsFileFromPath(path.join('sub', 'file.json'))!;
      expect(file.path, testFile.path);
    });

    test('rejects a symlinked file pointing outside the DevTools dir', () {
      final outside = fs.file(path.join('outside', 'secret.json'))
        ..createSync(recursive: true)
        ..writeAsStringSync('{"dummy": "SECRET_DUMMY"}');
      fs.directory(FileSystemExtension.devToolsDir).createSync();
      fs
          .link(path.join(FileSystemExtension.devToolsDir, 'link.json'))
          .createSync(outside.path);
      expect(fs.devToolsFileFromPath('link.json'), isNull);
      expect(fs.devToolsFileAsJson('link.json'), isNull);
    });

    test('rejects a symlinked directory pointing outside the DevTools dir', () {
      final outsideDir = fs.directory('outside')..createSync(recursive: true);
      fs
          .file(path.join(outsideDir.path, 'secret.json'))
          .writeAsStringSync('{"dummy": "SECRET_DUMMY"}');
      fs.directory(FileSystemExtension.devToolsDir).createSync();
      fs
          .link(path.join(FileSystemExtension.devToolsDir, 'link'))
          .createSync(outsideDir.path);
      expect(
        fs.devToolsFileFromPath(path.join('link', 'secret.json')),
        isNull,
      );
    });

    test('allows a symlink whose target stays inside the DevTools dir', () {
      final real = fs.file(
        path.join(FileSystemExtension.devToolsDir, 'real.json'),
      )..createSync(recursive: true);
      fs
          .link(path.join(FileSystemExtension.devToolsDir, 'alias.json'))
          .createSync(real.path);
      expect(fs.devToolsFileFromPath('alias.json'), isNotNull);
    });

    test('returns null when path is valid but file does not exist', () {
      final file = fs.devToolsFileFromPath(
        path.join('sub', 'non_existent.json'),
      );
      expect(file, isNull);
    });
  });

  group('LocalFileSystem.devToolsFileAsJson', () {
    late MemoryFileSystem fs;

    setUp(() {
      fs = MemoryFileSystem();
      fs
          .directory(FileSystemExtension.devToolsDir)
          .parent
          .createSync(recursive: true);
    });

    test('returns null if file does not exist', () {
      expect(fs.devToolsFileAsJson('test.json'), isNull);
    });

    test('returns null if file is not json', () {
      fs.file(path.join(FileSystemExtension.devToolsDir, 'test.txt'))
        ..createSync(recursive: true)
        ..writeAsStringSync('hello');
      expect(fs.devToolsFileAsJson('test.txt'), isNull);
    });

    test('returns null for non-object json', () {
      fs.file(path.join(FileSystemExtension.devToolsDir, 'list.json'))
        ..createSync(recursive: true)
        ..writeAsStringSync('[1, 2, 3]');
      expect(fs.devToolsFileAsJson('list.json'), isNull);
    });

    test('returns json content with lastModifiedTime', () {
      final file = fs.file(
        path.join(FileSystemExtension.devToolsDir, 'test.json'),
      )..createSync(recursive: true);
      file.writeAsStringSync('{"key": "value"}');

      final jsonStr = fs.devToolsFileAsJson('test.json')!;
      final json = jsonDecode(jsonStr) as Map;
      expect(json['key'], 'value');
      expect(json['lastModifiedTime'], file.lastModifiedSync().toString());
    });
  });
}
