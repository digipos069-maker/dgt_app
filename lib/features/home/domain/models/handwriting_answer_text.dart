/// One piece of a handwriting answer: plain text or a formula.
sealed class HandwritingSegment {
  const HandwritingSegment();
}

class HandwritingTextSegment extends HandwritingSegment {
  const HandwritingTextSegment(this.text);

  final String text;

  @override
  bool operator ==(Object other) =>
      other is HandwritingTextSegment && other.text == text;

  @override
  int get hashCode => text.hashCode;

  @override
  String toString() => 'Text($text)';
}

class HandwritingFormulaSegment extends HandwritingSegment {
  const HandwritingFormulaSegment(this.latex);

  final String latex;

  @override
  bool operator ==(Object other) =>
      other is HandwritingFormulaSegment && other.latex == latex;

  @override
  int get hashCode => latex.hashCode;

  @override
  String toString() => 'Formula($latex)';
}

/// The answer format shared with the website and the teacher's page: plain
/// text, `\n` line breaks, and each formula as LaTeX between single `$`.
abstract final class HandwritingAnswerText {
  /// Longest answer the API accepts.
  static const maxLength = 10000;

  static final _formulaPattern = RegExp(r'\$([^$\n]+)\$');

  static String encode(Iterable<HandwritingSegment> segments) {
    final buffer = StringBuffer();
    var previousWasFormula = false;
    for (final segment in segments) {
      switch (segment) {
        case HandwritingTextSegment(:final text):
          if (text.isEmpty) continue;
          buffer.write(_encodeText(text));
          previousWasFormula = false;
        case HandwritingFormulaSegment(:final latex):
          final clean = cleanLatex(latex);
          if (clean.isEmpty) continue;
          // `$a$$b$` would contain the display delimiter `$$`.
          if (previousWasFormula) buffer.write(' ');
          buffer.write('\$$clean\$');
          previousWasFormula = true;
      }
    }
    return buffer.toString();
  }

  static List<HandwritingSegment> decode(String answer) {
    final source = _normalizeLineBreaks(answer);
    final segments = <HandwritingSegment>[];
    var cursor = 0;
    for (final match in _formulaPattern.allMatches(source)) {
      if (match.start > cursor) {
        segments.add(
          HandwritingTextSegment(source.substring(cursor, match.start)),
        );
      }
      segments.add(HandwritingFormulaSegment(match.group(1)!.trim()));
      cursor = match.end;
    }
    if (cursor < source.length) {
      segments.add(HandwritingTextSegment(source.substring(cursor)));
    }
    return segments;
  }

  /// Turns MathLive output into LaTeX that KaTeX can draw, on one line and
  /// without `$`.
  static String cleanLatex(String latex) {
    var result = latex.replaceAll(RegExp(r'\s*[\r\n]+\s*'), ' ');
    result = result.replaceAll(RegExp(r'\\?\$'), '');
    result = _removePlaceholders(result);
    for (final MapEntry(key: command, value: replacement)
        in _katexReplacements.entries) {
      result = result.replaceAllMapped(
        RegExp('\\\\$command(?![a-zA-Z])'),
        (match) => _joinAfter(result, match.start, replacement),
      );
    }
    return result.trim();
  }

  static const _katexReplacements = {
    'exponentialE': 'e',
    'imaginaryI': 'i',
    'differentialD': 'd',
    'capitalDifferentialD': 'D',
    'mleft': r'\left',
    'mright': r'\right',
  };

  static final _endsWithCommand = RegExp(r'\\[a-zA-Z]+$');

  /// Keeps `\pi\imaginaryI` from becoming the unknown command `\pii`.
  static String _joinAfter(String source, int start, String replacement) {
    final needsSpace =
        !replacement.startsWith(r'\') &&
        _endsWithCommand.hasMatch(source.substring(0, start));
    return needsSpace ? ' $replacement' : replacement;
  }

  static String _removePlaceholders(String source) {
    const command = r'\placeholder';
    var result = source;
    var start = result.indexOf(command);
    while (start >= 0) {
      var end = start + command.length;
      if (end < result.length && result[end] == '[') {
        end = _groupEnd(result, end, '[', ']');
      }
      if (end < result.length && result[end] == '{') {
        end = _groupEnd(result, end, '{', '}');
      }
      final before = result.substring(0, start);
      final after = result.substring(end);
      // `x^` and `\pm` + `x` need something in the placeholder's place.
      final needsGroup =
          before.endsWith('^') ||
          before.endsWith('_') ||
          (_endsWithCommand.hasMatch(before) &&
              after.startsWith(RegExp('[a-zA-Z]')));
      result = '$before${needsGroup ? '{}' : ''}$after';
      start = result.indexOf(command);
    }
    return result;
  }

  /// Index just after the group that opens at [start].
  static int _groupEnd(String source, int start, String open, String close) {
    var depth = 0;
    for (var i = start; i < source.length; i++) {
      if (source[i] == r'\') {
        i++; // an escaped brace is not a group
      } else if (source[i] == open) {
        depth++;
      } else if (source[i] == close && --depth == 0) {
        return i + 1;
      }
    }
    return source.length;
  }

  /// The format has no escape for `$`, so a typed one becomes the full-width
  /// sign and can never open a formula.
  static String _encodeText(String text) =>
      _normalizeLineBreaks(text).replaceAll(r'$', '＄');

  static String _normalizeLineBreaks(String text) =>
      text.replaceAll(RegExp(r'\r\n?'), '\n');
}
