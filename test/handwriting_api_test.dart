import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dgt_app/core/utils/app_exception.dart';
import 'package:dgt_app/features/home/application/handwriting_error.dart';
import 'package:dgt_app/features/home/data/handwriting_api_service.dart';
import 'package:dgt_app/features/home/data/handwriting_repository.dart';
import 'package:dgt_app/features/home/domain/models/exam_test_model.dart';
import 'package:dgt_app/features/home/domain/models/handwriting_draft.dart';
import 'package:dgt_app/features/home/domain/models/handwriting_submission.dart';
import 'package:dgt_app/features/home/domain/models/quiz_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, dynamic> _answer({
  String status = 'pending',
  Object? score,
  String? feedback,
}) => {
  'data': {
    'id': 12,
    'quizId': 35,
    'examTestId': null,
    'attemptId': null,
    'status': status,
    'maxScore': 10,
    'answerText': 'គេមាន \$x^2=4\$\nដូចនេះ \$x=\\pm 2\$',
    'score': score,
    'feedback': feedback,
    'transcript': null,
    'scoredBy': null,
    'createdAt': '2026-12-16T07:00:00.000Z',
  },
};

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

HandwritingRepository _repository(MockClientHandler handler) =>
    HandwritingRepository(HandwritingApiService(client: MockClient(handler)));

void main() {
  group('reading a submission', () {
    test('reads every field of the documented response', () {
      final submission = HandwritingSubmission.tryParse(_answer())!;

      expect(submission.id, 12);
      expect(submission.quizId, 35);
      expect(submission.maxScore, 10);
      expect(submission.answerText, startsWith('គេមាន'));
      expect(submission.score, isNull);
      expect(submission.feedback, isEmpty);
      expect(submission.transcript, isEmpty);
      expect(submission.createdAt, DateTime.utc(2026, 12, 16, 7));
    });

    test('knows all four statuses', () {
      HandwritingSubmission read(String status, [Object? score]) =>
          HandwritingSubmission.tryParse(
            _answer(status: status, score: score),
          )!;

      expect(read('draft').status, HandwritingStatus.draft);
      expect(read('draft').isScored, isFalse);
      expect(read('pending').status, HandwritingStatus.pending);
      expect(read('pending').isScored, isFalse);
      expect(read('graded', 7.5).status, HandwritingStatus.graded);
      expect(read('graded', 7.5).isScored, isTrue);
      expect(read('graded', 7.5).isScoredByTeacher, isFalse);
      expect(read('reviewed', '8.25').score, 8.25);
      expect(read('reviewed', '8.25').isScored, isTrue);
      expect(read('reviewed', '8.25').isScoredByTeacher, isTrue);
    });

    test('an unknown status waits instead of inventing a score', () {
      final submission = HandwritingSubmission.tryParse(
        _answer(status: 'something-new', score: 5),
      )!;
      expect(submission.isScored, isFalse);
    });

    test('shows decimal scores without extra zeros', () {
      expect(formatHandwritingScore(10), '10');
      expect(formatHandwritingScore(0), '0');
      expect(formatHandwritingScore(7.5), '7.5');
      expect(formatHandwritingScore(8.25), '8.25');
    });
  });

  group('requests', () {
    test('sends only the documented multipart fields', () async {
      late http.Request captured;
      final repository = _repository((request) async {
        captured = request;
        return _json(_answer(), 201);
      });
      final image = HandwritingImage(
        bytes: Uint8List.fromList([0xFF, 0xD8, 0xFF]),
        filename: 'a.jpg',
      );

      await repository.submit(
        quizId: 35,
        draft: HandwritingDraft(text: r'ក $x$', images: [image, image]),
        token: 'token',
        examTestId: 9,
      );

      final body = utf8.decode(captured.bodyBytes, allowMalformed: true);
      final names = RegExp(
        r'form-data; name="(\w+)"',
      ).allMatches(body).map((m) => m.group(1)).toList();
      expect(captured.method, 'POST');
      expect(captured.url.path, '/api/quiz/handwriting');
      expect(captured.headers['Authorization'], 'Bearer token');
      expect(names, ['quizId', 'text', 'examTestId', 'images', 'images']);
      expect(body, contains(r'ក $x$'));
      expect(
        RegExp('content-type: image/jpeg', caseSensitive: false).allMatches(body),
        hasLength(2),
      );
    });

    test('leaves out text and examTestId when there are none', () async {
      late String body;
      final repository = _repository((request) async {
        body = utf8.decode(request.bodyBytes, allowMalformed: true);
        return _json(_answer());
      });

      await repository.submit(
        quizId: 35,
        draft: HandwritingDraft(
          text: ' ',
          images: [HandwritingImage(bytes: Uint8List(1), filename: 'a.jpg')],
        ),
        token: 'token',
      );

      expect(body, isNot(contains('name="text"')));
      expect(body, isNot(contains('name="examTestId"')));
    });

    test('latest returns null when there is no answer yet', () async {
      final repository = _repository((request) async {
        expect(request.url.path, '/api/quiz/handwriting/latest');
        expect(request.url.queryParameters, {'quizId': '35'});
        return _json({'data': null});
      });
      expect(await repository.fetchLatest(quizId: 35, token: 't'), isNull);
    });

    test('maps each error to its own message', () async {
      Future<String> keyFor(int status, String message) async {
        final repository = _repository(
          (_) async => _json({'message': message}, status),
        );
        try {
          await repository.submit(
            quizId: 1,
            draft: const HandwritingDraft(text: 'x'),
            token: 't',
          );
        } on AppException catch (error) {
          return handwritingErrorKey(error);
        }
        fail('no error for $status');
      }

      expect(await keyFor(400, 'Bad'), 'handwritingErrorInvalid');
      expect(await keyFor(401, 'No'), 'handwritingErrorSignIn');
      expect(await keyFor(413, 'Big'), 'handwritingErrorImageTooLarge');
      expect(
        await keyFor(429, 'Quiz limit reached for today'),
        'handwritingErrorQuizLimit',
      );
      expect(
        await keyFor(429, 'Handwriting limit reached for today'),
        'handwritingErrorHandwritingLimit',
      );
      expect(await keyFor(500, 'Oops'), 'handwritingErrorGeneric');
      expect(
        handwritingErrorKey(const SocketException('offline')),
        'handwritingErrorNetwork',
      );
    });
  });

  group('quiz and exam models', () {
    test('reads the quiz type without case', () {
      for (final type in ['HANDWRITING', 'handwriting', 'Handwriting']) {
        final quiz = QuizQuestionModel.fromJson({
          'id': 35,
          'type': type,
          'question': r'ដោះស្រាយសមីការ $x^2=4$',
          'quizData': {'maxScore': 10},
          'textExplain': 'x',
        });
        expect(quiz.type, QuizType.handwriting);
        expect(quiz.quizId, 35);
      }
    });

    test('reads pending answers of a submitted test', () {
      final result = ExamTestSubmitResult.fromJson({
        'data': {
          'attemptId': 3,
          'score': 40,
          'totalScore': 100,
          'passed': false,
          'pendingCount': 1,
          'results': [
            {'quizId': 184, 'answered': true, 'isCorrect': true},
            {
              'quizId': 35,
              'answered': true,
              'isCorrect': false,
              'pending': true,
              'submissionId': 12,
              'earnedPoints': 0,
            },
          ],
        },
      });

      expect(result.pendingCount, 1);
      expect(result.results[184]!.isPending, isFalse);
      expect(result.results[35]!.isPending, isTrue);
      expect(result.results[35]!.submissionId, 12);
    });

    test('an older response without pendingCount is final', () {
      expect(
        ExamTestSubmitResult.fromJson({'data': <String, dynamic>{}}).pendingCount,
        0,
      );
      expect(
        ExamTestAttemptModel.fromJson({'id': 1, 'pendingCount': 2}).pendingCount,
        2,
      );
    });
  });
}
