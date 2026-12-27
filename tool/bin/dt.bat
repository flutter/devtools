REM Copyright (c) 2025, the Dart project authors.  Please see the AUTHORS file
REM for details. All rights reserved. Use of this source code is governed by a
REM BSD-style license that can be found in the LICENSE file.
@echo off

set USE_PATH=
IF /I "%DEVTOOLS_TOOL_FLUTTER_FROM_PATH%"=="true" set USE_PATH=1
for %%a in (%*) do (
	if "%%a"=="-p" set USE_PATH=1
	if "%%a"=="--flutter-from-path" set USE_PATH=1
)

IF DEFINED USE_PATH (
	echo Running dt using Dart/Flutter from PATH
	dart run %~dp0/dt.dart %*
) ELSE (

	rem If the `devtools/tool/flutter-sdk` directory does not exist yet, use whatever Dart
	rem is on the user's path to update it before proceeding.
	IF NOT EXIST "%~dp0/../flutter-sdk/" (
		echo Running dt using the Dart SDK from `where.exe dart` to create the Flutter SDK in tool/flutter-sdk.
  		dart run %~dp0/dt.dart update-flutter-sdk
	)

	%~dp0/../flutter-sdk/bin/dart run %~dp0/dt.dart %*
)

EXIT /B %errorlevel%
