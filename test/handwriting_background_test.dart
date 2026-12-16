import 'dart:async';
import 'dart:typed_data';

import 'package:dgt_app/core/utils/backoff_poller.dart';
import 'package:dgt_app/features/home/application/exam_handwriting_uploader.dart';
import 'package:dgt_app/features/home/data/handwriting_image_service.dart';
import 'package:dgt_app/features/home/domain/models/handwriting_draft.dart';
import 'package:dgt_app/features/home/domain/models/handwriting_submission.dart';
import 'package:dgt_app/localization/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'support/handwriting_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('polling starts at 5 seconds and slows down to 30', () {
    expect(
      [for (var i = 0; i < 13; i++) BackoffPoller.delayFor(i).inSeconds],
      [5, 5, 5, 5, 5, 5, 10, 15, 20, 25, 30, 30, 30],
    );
  });

  testWidgets('polling goes on after an error', (tester) async {
    var calls = 0;
    final poller = BackoffPoller(
      onPoll: () async {
        calls++;
        if (calls == 1) throw Exception('offline');
        return calls < 3;
      },
    )..start();
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 5));
    expect(calls, 3);
    expect(poller.isRunning, isFalse);
    poller.dispose();
  });

  group('ExamHandwritingUploader', () {
    test('uploads again when the answer changed during the upload', () async {
      final gates = <Completer<HandwritingSubmission>>[];
      final texts = <String>[];
      final uploader = ExamHandwritingUploader(
        upload: (quizId, draft) {
          texts.add(draft.text);
          gates.add(Completer());
          return gates.last.future;
        },
      );
      uploader.setDraft(35, const HandwritingDraft(text: 'a'));
      final done = uploader.syncAll();
      await pumpEventQueue();
      uploader.setDraft(35, const HandwritingDraft(text: 'b'));
      unawaited(uploader.sync(35));
      await pumpEventQueue();
      expect(texts, ['a'], reason: 'uploads must not overlap');

      gates[0].complete(submissionWith(id: 1));
      await pumpEventQueue();
      expect(texts, ['a', 'b']);
      gates[1].complete(submissionWith(id: 2));

      expect(await done, isEmpty);
      expect(uploader.submissionOf(35)!.id, 2);
      expect(uploader.statusOf(35), HandwritingUploadStatus.uploaded);

      uploader.setDraft(35, const HandwritingDraft(text: 'c'));
      expect(uploader.submissionOf(35), isNull, reason: 'an old id');
      uploader.dispose();
    });

    test('reports failures and skips blank answers', () async {
      var isOffline = true;
      final uploader = ExamHandwritingUploader(
        upload: (quizId, draft) async {
          if (isOffline) throw Exception('offline');
          return submissionWith(quizId: quizId);
        },
      );
      uploader.setDraft(1, const HandwritingDraft(text: '  '));
      uploader.setDraft(2, const HandwritingDraft(text: 'a'));
      expect(await uploader.syncAll(), [2]);
      expect(uploader.statusOf(2), HandwritingUploadStatus.failed);

      isOffline = false;
      expect(await uploader.syncAll(), isEmpty);
      uploader.dispose();
    });
  });

  testWidgets('photos are resized and saved as JPG', (tester) async {
    final png = img.encodePng(img.Image(width: 3000, height: 1500));
    final jpeg = await tester.runAsync(
      () => HandwritingImageService.toUploadJpeg(Uint8List.fromList(png)),
    );
    final decoded = img.decodeJpg(jpeg!)!;
    expect((decoded.width, decoded.height), (1800, 900));
  });

  test('every new text exists in Khmer and English', () {
    final source = [
      'submitQuiz',
      'handwritingWaiting',
      'handwritingWaitingHint',
      'handwritingFeedback',
      'handwritingScoredByAi',
      'handwritingScoredByTeacher',
      'handwritingNotSent',
      'handwritingUploaded',
      'handwritingUploading',
      'handwritingUploadLater',
      'handwritingErrorNetwork',
      'handwritingErrorGeneric',
      'examTestUploadFailedTitle',
      'examTestSubmitFailedTitle',
      'examTestSubmitFailedMessage',
      'examTestRetry',
      'examTestBackToTest',
      'examTestSubmitWithout',
      'examTestSeeLocalResult',
      'examTestPending',
      'examTestPendingMessage',
      'examTestNotFinal',
      'examTestNotFinalMessage',
    ];
    final english = AppLocalizations(const Locale('en'));
    for (final key in source) {
      expect(khmer.text(key), matches(RegExp('[ក-៿]')), reason: key);
      expect(english.text(key), isNot(key), reason: key);
    }
  });
}
