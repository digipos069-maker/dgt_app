import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_math_fork/flutter_math.dart';

import '../../../../domain/models/handwriting_answer_text.dart';

typedef FormulaTapCallback = void Function(String formulaCharacter);

/// Text field controller that shows formulas inside the text.
///
/// Each formula is one private-use character in [text], drawn as math by
/// [buildTextSpan]. To the keyboard it is an ordinary letter, so typing,
/// deleting, moving the cursor, copying and undo work without special cases.
class HandwritingTextController extends TextEditingController {
  HandwritingTextController({String answerText = ''}) {
    text = _toFieldText(answerText);
  }

  /// Called when a formula is tapped.
  FormulaTapCallback? onFormulaTap;

  static const _firstCode = 0xE000;
  static const _lastCode = 0xF8FF;

  /// Shared by all editors, so a formula can be pasted from one to another.
  /// Characters are not reused when a formula is edited, so undo can bring the
  /// old one back.
  static final _formulas = <int, String>{};
  static int _nextCode = _firstCode;

  static String? latexOf(String character) =>
      _formulas[character.codeUnitAt(0)];

  static String _register(String latex) {
    final code = _nextCode;
    _nextCode = code == _lastCode ? _firstCode : code + 1;
    _formulas[code] = latex;
    return String.fromCharCode(code);
  }

  static bool _isPrivateUse(int code) => code >= _firstCode && code <= _lastCode;

  /// The whole answer in the [HandwritingAnswerText] format.
  String get answerText => HandwritingAnswerText.encode(_segments(text));

  /// Inserts a formula in place of the selection, or at the end when the
  /// field was never focused.
  void insertFormula(String latex) {
    final range = selection.isValid
        ? selection
        : TextSelection.collapsed(offset: text.length);
    _replace(range.start, range.end, _register(latex));
  }

  /// Puts the edited formula where [character] is. An empty [latex] removes
  /// the formula.
  void replaceFormula(String character, String latex) {
    final index = text.indexOf(character);
    if (index < 0) return;
    _replace(index, index + 1, latex.isEmpty ? '' : _register(latex));
  }

  void _replace(int start, int end, String replacement) {
    value = TextEditingValue(
      text: text.replaceRange(start, end, replacement),
      selection: TextSelection.collapsed(offset: start + replacement.length),
    );
  }

  static String _toFieldText(String answerText) {
    return HandwritingAnswerText.decode(answerText)
        .map(
          (segment) => switch (segment) {
            HandwritingTextSegment(:final text) => text,
            HandwritingFormulaSegment(:final latex) => _register(latex),
          },
        )
        .join();
  }

  static Iterable<HandwritingSegment> _segments(String fieldText) sync* {
    final buffer = StringBuffer();
    for (final code in fieldText.codeUnits) {
      if (!_isPrivateUse(code)) {
        buffer.writeCharCode(code);
        continue;
      }
      final latex = _formulas[code];
      if (latex == null) continue;
      if (buffer.isNotEmpty) {
        yield HandwritingTextSegment(buffer.toString());
        buffer.clear();
      }
      yield HandwritingFormulaSegment(latex);
    }
    if (buffer.isNotEmpty) yield HandwritingTextSegment(buffer.toString());
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final composing = withComposing && value.isComposingRangeValid
        ? value.composing
        : TextRange.empty;
    final children = <InlineSpan>[];
    var start = 0;

    void addText(int end) {
      if (end <= start) return;
      final isComposing =
          start >= composing.start && end <= composing.end && composing.isValid;
      children.add(
        TextSpan(
          text: text.substring(start, end),
          style: isComposing
              ? const TextStyle(decoration: TextDecoration.underline)
              : null,
        ),
      );
      start = end;
    }

    for (var i = 0; i < text.length; i++) {
      if (composing.isValid && (i == composing.start || i == composing.end)) {
        addText(i);
      }
      final latex = _isPrivateUse(text.codeUnitAt(i))
          ? _formulas[text.codeUnitAt(i)]
          : null;
      if (latex == null) continue;
      addText(i);
      final character = text[i];
      children.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: _InlineFormula(
            key: ValueKey('formula-${character.codeUnitAt(0)}'),
            latex: latex,
            style: style,
            onTap: onFormulaTap == null ? null : () => onFormulaTap!(character),
          ),
        ),
      );
      start = i + 1;
    }
    addText(text.length);
    return TextSpan(style: style, children: children);
  }
}

/// Drops private-use characters that are not formulas of this app, for
/// example icons pasted from a web page.
class UnknownFormulaFormatter extends TextInputFormatter {
  const UnknownFormulaFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    bool isUnknown(int code) =>
        code == 0xFFFC ||
        (HandwritingTextController._isPrivateUse(code) &&
            !HandwritingTextController._formulas.containsKey(code));

    final codes = newValue.text.codeUnits;
    if (!codes.any(isUnknown)) return newValue;

    final cursor = newValue.selection.end;
    final kept = codes.where((code) => !isUnknown(code)).toList();
    final removedBeforeCursor = cursor < 0
        ? 0
        : codes.take(cursor).where(isUnknown).length;
    return TextEditingValue(
      text: String.fromCharCodes(kept),
      selection: TextSelection.collapsed(
        offset: cursor < 0 ? kept.length : cursor - removedBeforeCursor,
      ),
    );
  }
}

class _InlineFormula extends StatelessWidget {
  const _InlineFormula({
    required this.latex,
    required this.style,
    required this.onTap,
    super.key,
  });

  final String latex;
  final TextStyle? style;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        decoration: BoxDecoration(
          color: colors.primary.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(6),
        ),
        // A formula cannot wrap, so a long one shrinks to fit the line.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Math.tex(
            latex,
            mathStyle: MathStyle.text,
            textStyle: style,
            onErrorFallback: (_) => Text(latex, style: style),
          ),
        ),
      ),
    );
  }
}
