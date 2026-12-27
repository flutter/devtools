// Copyright (c) 2024, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:devtools_app_shared/ui.dart';
import 'package:material_ui/material_ui.dart';

import '../primitives/utils.dart';

/// A utility class for highlighting search matches in text.
extension SearchHighlighter on Never {
  /// Highlights search matches in [text].
  static TextSpan highlight(
    String text,
    List<Range> matches, {
    Range? activeMatch,
    required TextStyle style,
  }) {
    if (matches.isEmpty) {
      return TextSpan(text: text, style: style);
    }

    final spans = <TextSpan>[];
    var lastIndex = 0;
    for (final match in matches) {
      final begin = match.begin.toInt();
      final end = match.end.toInt();
      if (begin > lastIndex) {
        spans.add(TextSpan(text: text.substring(lastIndex, begin)));
      }

      final isActive = activeMatch == match;
      spans.add(
        _searchAwareText(
          text: text.substring(begin, end),
          baseStyle: style,
          isActive: isActive,
        ),
      );
      lastIndex = end;
    }

    if (lastIndex < text.length) {
      spans.add(TextSpan(text: text.substring(lastIndex)));
    }

    return TextSpan(children: spans, style: style);
  }

  /// Highlights search matches in a list of [TextSpan]s.
  ///
  /// This method handles matches that span across multiple [TextSpan]s.
  static List<InlineSpan> highlightSpans(
    List<TextSpan> spans, {
    required List<Range> matches,
    Range? activeMatch,
    required TextStyle style,
  }) {
    if (matches.isEmpty) return spans;

    final result = <InlineSpan>[];
    var currentOffset = 0;
    var matchIndex = 0;

    for (final span in spans) {
      final spanText = span.toPlainText();
      final spanEnd = currentOffset + spanText.length;

      var lastSpanOffset = 0;

      while (matchIndex < matches.length) {
        final match = matches[matchIndex];

        // Match is after this span.
        if (match.begin >= spanEnd) break;

        // Match ends before this span starts.
        if (match.end <= currentOffset) {
          matchIndex++;
          continue;
        }

        // Add leading un-highlighted text in this span.
        final matchStartInSpan = (match.begin - currentOffset)
            .clamp(0, spanText.length)
            .toInt();
        if (matchStartInSpan > lastSpanOffset) {
          result.add(
            TextSpan(
              text: spanText.substring(lastSpanOffset, matchStartInSpan),
              style: span.style,
            ),
          );
        }

        // Add highlighted portion.
        final matchEndInSpan = (match.end - currentOffset)
            .clamp(0, spanText.length)
            .toInt();
        final isActive = activeMatch == match;
        result.add(
          _searchAwareText(
            text: spanText.substring(matchStartInSpan, matchEndInSpan),
            baseStyle: span.style ?? style,
            isActive: isActive,
          ),
        );

        lastSpanOffset = matchEndInSpan;

        // If the match continues into the next span, don't increment matchIndex yet.
        if (match.end > spanEnd) break;

        matchIndex++;
      }

      // Add remaining un-highlighted text in this span.
      if (lastSpanOffset < spanText.length) {
        result.add(
          TextSpan(text: spanText.substring(lastSpanOffset), style: span.style),
        );
      }

      currentOffset = spanEnd;
    }

    return result;
  }
}

TextSpan _searchAwareText({
  required String text,
  required TextStyle baseStyle,
  bool isActive = false,
}) {
  return TextSpan(
    text: text,
    style: baseStyle.copyWith(
      backgroundColor: isActive ? activeSearchMatchColor : searchMatchColor,
      color: Colors.black,
    ),
  );
}
