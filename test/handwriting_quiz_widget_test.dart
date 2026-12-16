import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dgt_app/features/home/domain/models/handwriting_draft.dart';
import 'package:dgt_app/features/home/domain/models/handwriting_submission.dart';
import 'package:dgt_app/features/home/presentation/widgets/quiz/handwriting/handwriting_text_controller.dart';
import 'package:dgt_app/features/home/presentation/widgets/quiz/quiz_question_dispatcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'support/handwriting_fakes.dart';

const _draftKey = 'handwriting_draft_student_lesson_35';

void main() {
  late HandwritingTestBed bed;

  setUp(() async {
    bed = HandwritingTestBed();
    await bed.setUp();
  });

  Future<void> pumpQuiz(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      bed.app(
        Scaffold(
          body: SingleChildScrollView(
            child: QuizQuestionDispatcher(
              number: 1,
              question: handwritingQuiz,
              selectedAnswer: null,
              onAnswerChanged: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Removes the quiz, so its polling timer stops before the test ends.
  Future<void> closeQuiz(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  HandwritingTextController controllerOf(WidgetTester tester) =>
      tester.widget<TextField>(find.byType(TextField)).controller!
          as HandwritingTextController;

  final sendButton = find.text(khmer.text('submitQuiz'));
  final waitingText = find.text(khmer.text('handwritingWaiting'));

  group('editor', () {
    testWidgets('shows the editor, without the explanation', (tester) async {
      await pumpQuiz(tester);

      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('បន្ថែមរូបមន្ត'), findsOneWidget);
      expect(find.text('The solution is 2'), findsNothing);
    });

    testWidgets('puts a formula into Khmer text as real math', (tester) async {
      bed.formulaBox.result = r'x^2=\frac{1}{2}';
      await pumpQuiz(tester);

      await tester.enterText(find.byType(TextField), 'គេមាន ');
      await tester.tap(find.text('បន្ថែមរូបមន្ត'));
      await tester.pumpAndSettle();

      expect(controllerOf(tester).answerText, r'គេមាន $x^2=\frac{1}{2}$');
      expect(
        find.descendant(
          of: find.byType(TextField),
          matching: find.byType(Math),
        ),
        findsOneWidget,
      );
      expect(find.textContaining(r'\frac'), findsNothing);
    });

    testWidgets('tapping a formula opens it again', (tester) async {
      bed.formulaBox.result = 'x^2';
      await pumpQuiz(tester);
      await tester.tap(find.text('បន្ថែមរូបមន្ត'));
      await tester.pumpAndSettle();

      bed.formulaBox.result = 'x^3';
      await tester.tap(find.byType(Math));
      await tester.pumpAndSettle();

      expect(bed.formulaBox.openedWith, ['', 'x^2']);
      expect(controllerOf(tester).answerText, r'$x^3$');
    });

    testWidgets('cancel leaves the answer as it was', (tester) async {
      await pumpQuiz(tester);
      await tester.enterText(find.byType(TextField), 'ក');
      await tester.tap(find.text('បន្ថែមរូបមន្ត'));
      await tester.pumpAndSettle();

      expect(controllerOf(tester).answerText, 'ក');
    });

    testWidgets('takes at most 3 photos and can remove one', (tester) async {
      final jpeg = Uint8List.fromList(img.encodeJpg(img.Image(width: 4, height: 4)));
      HandwritingImage photo(String name) =>
          HandwritingImage(bytes: jpeg, filename: name);
      await pumpQuiz(tester);

      bed.images.next = [photo('1.jpg')];
      await tester.tap(find.byIcon(Icons.photo_camera_outlined));
      await tester.pumpAndSettle();
      bed.images.next = [photo('2.jpg'), photo('3.jpg')];
      await tester.tap(find.byIcon(Icons.photo_library_outlined));
      await tester.pumpAndSettle();

      expect(bed.images.lastLimit, 2);
      expect(find.byType(Image), findsNWidgets(3));
      expect(find.byIcon(Icons.photo_camera_outlined), findsNothing);

      await tester.tap(find.byIcon(Icons.close).first);
      await tester.pumpAndSettle();
      expect(find.byType(Image), findsNWidgets(2));

      // Photos alone are a valid answer.
      await tester.tap(sendButton);
      await tester.pump();
      await tester.pump();
      expect(bed.repository.sent.single.draft.images, hasLength(2));
      await closeQuiz(tester);
    });
  });

  group('sending', () {
    testWidgets('disables the button, then waits for a score', (tester) async {
      bed.repository.submitGate = Completer();
      await pumpQuiz(tester);

      await tester.tap(sendButton);
      await tester.pump();
      expect(bed.repository.sent, isEmpty, reason: 'an empty answer');

      await tester.enterText(find.byType(TextField), 'ចម្លើយ');
      await tester.pump();
      await tester.tap(sendButton);
      await tester.pump();
      await tester.pump();
      expect(bed.repository.sent.single.draft.text, 'ចម្លើយ');
      expect(bed.repository.sent.single.examTestId, isNull);
      expect(sendButton, findsNothing, reason: 'shows a spinner instead');
      expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);

      bed.repository.submitGate!.complete();
      await tester.pump();
      await tester.pump();
      expect(waitingText, findsOneWidget);
      expect(find.text('ចម្លើយ'), findsOneWidget);
      expect(find.text('The solution is 2'), findsNothing);
      expect(bed.preferences.getString(_draftKey), isNull);
      await closeQuiz(tester);
    });

    testWidgets('keeps the text when sending fails', (tester) async {
      bed.repository.submitError = const SocketException('offline');
      await pumpQuiz(tester);
      await tester.enterText(find.byType(TextField), 'កុំបាត់');
      await tester.pump();
      await tester.tap(sendButton);
      await tester.pumpAndSettle();

      expect(find.text(khmer.text('handwritingErrorNetwork')), findsOneWidget);
      expect(controllerOf(tester).answerText, 'កុំបាត់');
      expect(bed.preferences.getString(_draftKey), 'កុំបាត់');

      // Still there after leaving the lesson and coming back.
      await closeQuiz(tester);
      await pumpQuiz(tester);
      expect(controllerOf(tester).answerText, 'កុំបាត់');
    });

    testWidgets('saves typed text when the lesson is closed', (tester) async {
      await pumpQuiz(tester);
      await tester.enterText(find.byType(TextField), 'ពាក់កណ្តាល');
      await closeQuiz(tester);
      expect(bed.preferences.getString(_draftKey), 'ពាក់កណ្តាល');
    });
  });

  group('waiting and scored', () {
    testWidgets('checks every 5 seconds until there is a score', (tester) async {
      bed.repository.latest = submissionWith();
      await pumpQuiz(tester);
      expect(waitingText, findsOneWidget);
      expect(find.byType(TextField), findsNothing);

      await tester.pump(const Duration(seconds: 5));
      await tester.pump();
      expect(bed.repository.fetchCount, 1);
      expect(waitingText, findsOneWidget);

      bed.repository.current = submissionWith(
        status: HandwritingStatus.graded,
        score: 7.5,
        feedback: r'ល្អណាស់ $x=2$',
      );
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text('7.5 / 10'), findsOneWidget);
      expect(find.text(khmer.text('handwritingScoredByAi')), findsOneWidget);
      expect(find.text(khmer.text('handwritingFeedback')), findsOneWidget);
      expect(find.text('The solution is 2'), findsOneWidget);

      await tester.pump(const Duration(minutes: 5));
      expect(bed.repository.fetchCount, 2, reason: 'stops after the score');
    });

    testWidgets('does not check in the background', (tester) async {
      bed.repository.latest = submissionWith();
      await pumpQuiz(tester);

      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump(const Duration(minutes: 5));
      expect(bed.repository.fetchCount, 0);

      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump(const Duration(milliseconds: 1));
      expect(bed.repository.fetchCount, 1, reason: 'checks on return');
      await closeQuiz(tester);
    });

    testWidgets('stops checking when the screen closes', (tester) async {
      bed.repository.latest = submissionWith();
      await pumpQuiz(tester);
      await closeQuiz(tester);
      await tester.pump(const Duration(minutes: 5));
      expect(bed.repository.fetchCount, 0);
    });

    testWidgets('shows a teacher score and allows another try', (tester) async {
      bed.repository.latest = submissionWith(
        status: HandwritingStatus.reviewed,
        score: 9,
        answerText: r'ចាស់ $x$',
      );
      await pumpQuiz(tester);
      expect(find.text('9 / 10'), findsOneWidget);
      expect(
        find.text(khmer.text('handwritingScoredByTeacher')),
        findsOneWidget,
      );

      await tester.tap(find.text(khmer.text('quizTryAgain')));
      await tester.pumpAndSettle();
      expect(controllerOf(tester).answerText, r'ចាស់ $x$');

      await tester.enterText(find.byType(TextField), 'ថ្មី');
      await tester.pump();
      await tester.tap(sendButton);
      await tester.pump();
      await tester.pump();
      expect(bed.repository.sent.single.draft.text, 'ថ្មី');
      expect(waitingText, findsOneWidget);
      await closeQuiz(tester);
    });
  });
}
