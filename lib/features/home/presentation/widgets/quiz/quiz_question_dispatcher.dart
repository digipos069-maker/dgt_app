import 'package:flutter/material.dart';

import 'package:dgt_app/features/home/domain/models/quiz_models.dart';
import 'drag_and_drop_quiz_widget.dart';
import 'handwriting/handwriting_quiz_widget.dart';
import 'matching_quiz_widget.dart';
import 'multiple_choice_quiz_widget.dart';

class QuizQuestionDispatcher extends StatelessWidget {
  const QuizQuestionDispatcher({
    required this.number,
    required this.question,
    required this.selectedAnswer,
    required this.onAnswerChanged,
    this.matchingMatches,
    this.onMatchingChanged,
    this.droppedValue,
    this.onDroppedChanged,
    this.onSubmit,
    this.isSubmitting = false,
    this.isSubmitted = false,
    this.isCorrect,
    this.correctAnswer,
    this.handwritingBuilder,
    super.key,
  });

  final int number;
  final QuizQuestionModel question;

  // Multiple choice
  final String? selectedAnswer;
  final ValueChanged<String>? onAnswerChanged;

  // Matching
  final Map<String, String>? matchingMatches;
  final ValueChanged<Map<String, String>>? onMatchingChanged;

  // Drag & drop
  final String? droppedValue;
  final ValueChanged<String?>? onDroppedChanged;

  // Generic submit callback
  final VoidCallback? onSubmit;
  final bool isSubmitting;
  final bool isSubmitted;
  final bool? isCorrect;
  final String? correctAnswer;

  /// Replaces the lesson version of a handwriting quiz, which sends its own
  /// answer. Exam tests use it because the whole test is submitted at once.
  final WidgetBuilder? handwritingBuilder;

  @override
  Widget build(BuildContext context) {
    switch (question.type) {
      case QuizType.matching:
        final matchingData = question.matchingData;
        if (matchingData == null) {
          return const SizedBox.shrink();
        }
        return MatchingQuizWidget(
          number: number,
          data: matchingData,
          title: question.questionKey,
          initialMatches: matchingMatches,
          onMatchesChanged: onMatchingChanged,
          onSubmit: onSubmit == null ? null : (_) => onSubmit!(),
          isSubmitting: isSubmitting,
          isSubmitted: isSubmitted,
          showValidation: isCorrect != null,
        );

      case QuizType.dragAndDrop:
        final dragData = question.dragAndDropData;
        if (dragData == null) {
          return const SizedBox.shrink();
        }
        return DragAndDropQuizWidget(
          number: number,
          data: dragData,
          title: question.questionKey,
          initialDroppedValue: droppedValue,
          onDroppedChanged: onDroppedChanged,
          onSubmit: onSubmit == null ? null : (_) => onSubmit!(),
          isSubmitting: isSubmitting,
          isSubmitted: isSubmitted,
          showValidation: isCorrect != null,
        );

      case QuizType.handwriting:
        return handwritingBuilder?.call(context) ??
            HandwritingQuizWidget(
              // Keeps the typed answer with its quiz when the list changes.
              key: ValueKey('handwriting-${question.id}'),
              number: number,
              question: question,
            );

      case QuizType.multipleChoice:
        return MultipleChoiceQuizWidget(
          number: number,
          question: question,
          selectedOption: selectedAnswer,
          onChanged: onAnswerChanged,
          onSubmit: onSubmit,
          isSubmitting: isSubmitting,
          isSubmitted: isSubmitted,
          isCorrect: isCorrect,
          correctOptionId: correctAnswer,
        );
    }
  }
}
