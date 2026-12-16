import 'dart:convert';
import 'dart:io';

import 'package:dgt_app/features/home/data/resource_api_service.dart';
import 'package:dgt_app/features/home/data/resource_repository.dart';
import 'package:dgt_app/features/home/domain/models/handwriting_submission.dart';
import 'package:dgt_app/features/home/presentation/widgets/exam_test_detail_body.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support/handwriting_fakes.dart';

/// A server with one mixed test: a choice question (id 34) and a handwriting
/// question (id 35).
class _ExamServer {
  bool failSubmit = false;
  Map<String, Object?>? submitted;
  Map<String, Object?> result = _result(score: 50, pendingCount: 1);
  Map<String, Object?>? attempt;

  static Map<String, Object?> _result({
    required num score,
    required int pendingCount,
    bool passed = false,
  }) => {
    'attemptId': 3,
    'score': score,
    'totalScore': 100,
    'passingScore': 50,
    'passed': passed,
    'pendingCount': pendingCount,
    'results': [
      {'quizId': 34, 'answered': true, 'isCorrect': true, 'correctAnswer': 'A'},
      {
        'quizId': 35,
        'answered': true,
        'isCorrect': false,
        'pending': true,
        'submissionId': 12,
      },
    ],
  };

  late final repository = ResourceRepository(
    apiService: ResourceApiService(client: MockClient(_handle)),
  );

  Future<http.Response> _handle(http.Request request) async {
    final path = request.url.path;
    if (path.endsWith('/submit')) {
      if (failSubmit) return http.Response('{}', 500);
      submitted = jsonDecode(request.body) as Map<String, Object?>;
      return _json({'data': result});
    }
    if (path.endsWith('/exam-test-attempts')) {
      expect(request.url.queryParameters['examTestId'], '11');
      return _json({
        'data': [?attempt],
      });
    }
    return _json({
      'data': {
        'id': 11,
        'title': 'Mixed',
        'durationMinutes': 60,
        'passingScore': 50,
        'totalScore': 100,
        'quizzes': [
          {
            'id': 34,
            'type': 'MULTIPLE_CHOICE',
            'question': 'Pick',
            'quizData': {
              'options': [
                {'id': 'A', 'text': 'first'},
                {'id': 'B', 'text': 'second'},
              ],
              'correctAnswer': 'A',
            },
            'points': 10,
            'orderId': 1,
          },
          {
            'id': 35,
            'type': 'HANDWRITING',
            'question': 'Write',
            'quizData': <String, Object?>{},
            'textExplain': 'The solution is 2',
            'points': 10,
            'orderId': 2,
          },
        ],
      },
    });
  }

  static http.Response _json(Object body) => http.Response(
    jsonEncode(body),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

void main() {
  late HandwritingTestBed bed;
  late _ExamServer server;

  setUp(() async {
    bed = HandwritingTestBed();
    await bed.setUp();
    server = _ExamServer();
  });

  Future<void> startTest(WidgetTester tester) async {
    tester.view.physicalSize = const Size(500, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      bed.app(
        const ExamTestDetailBody(testId: '11'),
        extra: [resourceRepositoryProvider.overrideWithValue(server.repository)],
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(khmer.text('examTestStart')));
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> answerBoth(WidgetTester tester, String text) async {
    await tester.tap(find.text('first'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), text);
    await tester.pump();
  }

  Future<void> submit(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.send_rounded));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('uploads a draft on leaving, and only when it changed', (
    tester,
  ) async {
    await startTest(tester);
    await answerBoth(tester, 'មួយ');
    expect(bed.repository.sent, isEmpty);

    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    expect(bed.repository.sent.single.examTestId, 11);
    expect(bed.repository.sent.single.draft.text, 'មួយ');
    expect(find.text(khmer.text('handwritingUploaded')), findsOneWidget);
    expect(find.text('The solution is 2'), findsNothing);

    await tester.tap(find.byType(TextField));
    await tester.pump();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump(const Duration(milliseconds: 50));
    expect(bed.repository.sent, hasLength(1));

    await tester.enterText(find.byType(TextField), 'ពីរ');
    await tester.pump();
    await submit(tester);
    expect(bed.repository.sent, hasLength(2));
    expect(server.submitted!['answers'], [
      {'quizId': 34, 'answer': 'A'},
      {
        'quizId': 35,
        'answer': {'submissionId': 13},
      },
    ]);
    await close(tester);
  });

  testWidgets('waits for the score before pass or fail', (tester) async {
    await startTest(tester);
    await answerBoth(tester, 'មួយ');
    await submit(tester);

    final waiting = khmer.text('examTestPending');
    expect(find.text(waiting), findsWidgets);
    expect(find.text(khmer.text('examTestPassed')), findsNothing);
    expect(find.text(khmer.text('examTestFailed')), findsNothing);
    // One right answer, and the waiting one is not counted as wrong.
    expect(find.text('0'), findsNWidgets(2), reason: 'wrong and skipped');
    expect(find.text('The solution is 2'), findsNothing);

    bed.repository.current = submissionWith(
      status: HandwritingStatus.graded,
      score: 8,
      feedback: 'ល្អ',
    );
    server.attempt = {
      'id': 3,
      'examTestId': 11,
      'score': 90,
      'totalScore': 100,
      'passed': true,
      'pendingCount': 0,
    };
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('90'), findsOneWidget);
    expect(find.text(khmer.text('examTestPassed')), findsOneWidget);
    expect(find.text('8 / 10'), findsOneWidget);
    expect(find.text('The solution is 2'), findsOneWidget);
    expect(find.text(waiting), findsNothing);
    await close(tester);
  });

  testWidgets('offers to try again when the upload fails', (tester) async {
    bed.repository.submitError = const SocketException('offline');
    await startTest(tester);
    await answerBoth(tester, 'មួយ');
    await submit(tester);

    expect(
      find.text(khmer.text('examTestUploadFailedTitle')),
      findsOneWidget,
    );
    expect(server.submitted, isNull);

    bed.repository.submitError = null;
    await tester.tap(find.text(khmer.text('examTestRetry')));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(server.submitted!['answers'], hasLength(2));
    await close(tester);
  });

  testWidgets('going back after a failed submit keeps the answers', (
    tester,
  ) async {
    server.failSubmit = true;
    await startTest(tester);
    await answerBoth(tester, 'មួយ');
    await submit(tester);
    await tester.tap(find.text(khmer.text('examTestBackToTest')));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('មួយ'), findsOneWidget);
    expect(find.byIcon(Icons.send_rounded), findsOneWidget);

    server.failSubmit = false;
    await submit(tester);
    expect(server.submitted!['answers'], hasLength(2));
    await close(tester);
  });

  testWidgets('typed text comes back after the app was closed', (tester) async {
    await startTest(tester);
    await tester.enterText(find.byType(TextField), 'ពាក់កណ្តាល');
    await tester.pump(const Duration(seconds: 1));
    await close(tester);

    await startTest(tester);
    expect(find.text('ពាក់កណ្តាល'), findsOneWidget);
    await close(tester);
  });
}
