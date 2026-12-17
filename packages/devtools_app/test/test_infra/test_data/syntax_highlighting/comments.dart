// Copyright (c) 2022, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

/// Multiline dartdoc comment.
///
/// ```
/// doc
/// ```
///
/// ...
var a;

/*
 * Old-style dartdoc
 *
 * ...
 */
var b;

/* Inline block comment */
var c;

/**
 * Nested block
 *
 * /**
 *  * Nested block
 *  */
 */
var d;

/**
 * Nested
 *
 * /* Inline */
 */
var e;

/* Nested /* Inline */ */
var f;

// Simple comment
var g;

/// Dartdoc with reference to [a].
/// And a link to [example.org](http://example.org/).
var h;

/// Multiline dartdoc comment with more than three backticks.
///
/// ``````
/// code in six backticks
/// ```
/// three backticks is nested code
/// ```
/// more code
/// ``````
///
/// Text
var moreBackticks;

/// Multiline dartdoc comment with more closing backticks.
///
/// ``````
/// code in six backticks
/// ```
/// still code
/// ``````````````````
///
/// Text
var moreClosingBackticks;
