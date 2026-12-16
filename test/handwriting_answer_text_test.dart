import 'package:dgt_app/features/home/domain/models/handwriting_answer_text.dart';
import 'package:dgt_app/features/home/presentation/widgets/quiz/handwriting/handwriting_text_controller.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_test/flutter_test.dart';

const _sample = 'គេមាន \$x^2=4\$\nដូចនេះ \$x=\\pm 2\$';

void main() {
  group('answer text format', () {
    test('reads Khmer text, several formulas and new lines', () {
      expect(HandwritingAnswerText.decode(_sample), const [
        HandwritingTextSegment('គេមាន '),
        HandwritingFormulaSegment('x^2=4'),
        HandwritingTextSegment('\nដូចនេះ '),
        HandwritingFormulaSegment(r'x=\pm 2'),
      ]);
    });

    test('writes back exactly what it read', () {
      for (final answer in [
        _sample,
        '',
        'សួស្តី',
        r'$\frac{1}{2}$',
        '\n\n\$a\$\n',
        r'$a$ $b$ និង $c$',
      ]) {
        expect(
          HandwritingAnswerText.encode(HandwritingAnswerText.decode(answer)),
          answer,
        );
      }
    });

    test('keeps two formulas apart, so there is never a double dollar', () {
      final text = HandwritingAnswerText.encode(const [
        HandwritingFormulaSegment('a'),
        HandwritingFormulaSegment('b'),
      ]);
      expect(text, r'$a$ $b$');
    });

    test('a typed dollar sign cannot open a formula', () {
      final text = HandwritingAnswerText.encode(const [
        HandwritingTextSegment(r'តម្លៃ 5$ '),
        HandwritingFormulaSegment('x'),
      ]);
      expect(text, r'តម្លៃ 5＄ $x$');
      expect(HandwritingAnswerText.decode(text), hasLength(2));
    });

    test('uses \\n for every kind of line break and skips empty formulas', () {
      final text = HandwritingAnswerText.encode(const [
        HandwritingTextSegment('ក\r\nខ\rគ'),
        HandwritingFormulaSegment(r'\placeholder{}'),
      ]);
      expect(text, 'ក\nខ\nគ');
    });
  });

  group('MathLive output', () {
    final cases = {
      r'\frac{1}{\placeholder{}}': r'\frac{1}{}',
      r'\sqrt[\placeholder{}]{\placeholder{x}}': r'\sqrt[]{}',
      r'\placeholder[a]{\frac{1}{2}}x': 'x',
      r'x^\placeholder{}': 'x^{}',
      r'\pm\placeholder{}x': r'\pm{}x',
      r'\exponentialE^{\imaginaryI\pi}': r'e^{i\pi}',
      r'\pi\imaginaryI': r'\pi i',
      r'\int_0^1 x\,\differentialD x': r'\int_0^1 x\,d x',
      r'\mleft(x\mright)': r'\left(x\right)',
      'a\n+b': 'a +b',
      r'5\$': '5',
    };
    cases.forEach((input, expected) {
      test('$input becomes $expected', () {
        expect(HandwritingAnswerText.cleanLatex(input), expected);
      });
    });

    test('every formula button can be displayed', () {
      // What the formula box returns for each button, filled in and empty.
      const formulas = [
        r'\frac{\placeholder{}}{\placeholder{}}',
        r'\frac{a}{b}',
        r'x^{n}',
        r'x_{n}',
        r'\sqrt{x}',
        r'\sqrt[n]{x}',
        r'\sqrt[\placeholder{}]{\placeholder{}}',
        r'\lim_{x\to\infty}',
        r'\lim_{\placeholder{}\to\placeholder{}}',
        r'\int_{0}^{1}x\,\differentialD x',
        r'\int_{\placeholder{}}^{\placeholder{}}',
        r'\sum_{i=1}^{n}i',
        r'\overrightarrow{AB}',
        r'\overrightarrow{\placeholder{}}',
        r'a\pm b\times c\le d\ge e\ne f\Rightarrow g',
        r'\pi\Delta\infty=2',
      ];
      for (final formula in formulas) {
        final math = Math.tex(HandwritingAnswerText.cleanLatex(formula));
        expect(math.parseError, isNull, reason: formula);
      }
    });
  });

  group('text controller', () {
    test('turns the format into field text and back', () {
      final controller = HandwritingTextController(answerText: _sample);
      addTearDown(controller.dispose);

      expect(controller.text, hasLength('គេមាន x\nដូចនេះ x'.length));
      expect(controller.text, isNot(contains(r'$')));
      expect(controller.answerText, _sample);
    });

    test('inserts a formula at the cursor', () {
      final controller = HandwritingTextController(answerText: 'កខ')
        ..selection = const TextSelection.collapsed(offset: 1)
        ..insertFormula(r'\frac{1}{2}');
      addTearDown(controller.dispose);

      expect(controller.answerText, r'ក$\frac{1}{2}$ខ');
      expect(controller.selection.baseOffset, 2);
    });

    test('edits and removes one of two equal formulas', () {
      final controller = HandwritingTextController(answerText: r'$x$ ឬ $x$');
      addTearDown(controller.dispose);

      controller.replaceFormula(controller.text[controller.text.length - 1], 'y');
      expect(controller.answerText, r'$x$ ឬ $y$');

      controller.replaceFormula(controller.text[0], '');
      expect(controller.answerText, r' ឬ $y$');
    });

    test('one deleted character removes the whole formula only', () {
      final controller = HandwritingTextController(answerText: r'ក$x^2$ខ');
      addTearDown(controller.dispose);

      controller.text = controller.text.replaceRange(1, 2, '');
      expect(controller.answerText, 'កខ');
    });
  });
}
