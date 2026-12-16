import 'package:flutter/foundation.dart';

import '../domain/models/handwriting_draft.dart';
import '../domain/models/handwriting_submission.dart';

enum HandwritingUploadStatus { none, uploading, uploaded, failed }

typedef HandwritingUpload =
    Future<HandwritingSubmission> Function(int quizId, HandwritingDraft draft);

/// Keeps the handwriting answers of one exam test and uploads them as drafts.
///
/// A new upload replaces the old draft on the server, so uploads for the same
/// question never overlap and the newest id always belongs to the newest text.
class ExamHandwritingUploader extends ChangeNotifier {
  ExamHandwritingUploader({required HandwritingUpload upload})
    : _upload = upload;

  final HandwritingUpload _upload;
  final _answers = <int, _ExamAnswer>{};
  bool _isDisposed = false;

  HandwritingDraft draftOf(int quizId) =>
      _answers[quizId]?.draft ?? const HandwritingDraft();

  void setDraft(int quizId, HandwritingDraft draft) {
    _answers.putIfAbsent(quizId, _ExamAnswer.new).draft = draft;
    _notify();
  }

  bool get hasAnswers => _answers.values.any((a) => !a.draft.isBlank);

  HandwritingUploadStatus statusOf(int quizId) {
    final answer = _answers[quizId];
    if (answer == null || answer.draft.isBlank) {
      return HandwritingUploadStatus.none;
    }
    if (answer.running != null) return HandwritingUploadStatus.uploading;
    if (answer.isUploaded) return HandwritingUploadStatus.uploaded;
    return answer.error == null
        ? HandwritingUploadStatus.none
        : HandwritingUploadStatus.failed;
  }

  Object? errorOf(int quizId) => _answers[quizId]?.error;

  /// The uploaded answer, or null when the current one is blank or has not
  /// reached the server.
  HandwritingSubmission? submissionOf(int quizId) {
    final answer = _answers[quizId];
    if (answer == null || answer.draft.isBlank || !answer.isUploaded) {
      return null;
    }
    return answer.submission;
  }

  /// Uploads the answer if it changed. Errors are kept in [errorOf].
  Future<void> sync(int quizId) {
    final answer = _answers[quizId];
    if (answer == null) return Future.value();
    return answer.running ??= _run(quizId, answer).whenComplete(() {
      answer.running = null;
      _notify();
    });
  }

  /// Uploads everything that is missing and returns the quizzes that failed.
  Future<List<int>> syncAll() async {
    await Future.wait(_answers.keys.toList().map(sync));
    return [
      for (final MapEntry(key: quizId, value: answer) in _answers.entries)
        if (!answer.draft.isBlank && !answer.isUploaded) quizId,
    ];
  }

  Future<void> _run(int quizId, _ExamAnswer answer) async {
    // Leave `running` time to be set before listeners look at the status.
    await null;
    answer.error = null;
    // Loops when the student changed the answer during the upload.
    while (!answer.draft.isBlank && !answer.isUploaded && !_isDisposed) {
      final draft = answer.draft;
      _notify();
      try {
        answer.submission = await _upload(quizId, draft);
        answer.uploadedDraft = draft;
      } on Object catch (error) {
        answer.error = error;
        return;
      }
    }
  }

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}

class _ExamAnswer {
  HandwritingDraft draft = const HandwritingDraft();
  HandwritingDraft? uploadedDraft;
  HandwritingSubmission? submission;
  Object? error;
  Future<void>? running;

  bool get isUploaded => submission != null && uploadedDraft == draft;
}
