import 'package:flutter/foundation.dart';

import '../../../core/utils/backoff_poller.dart';
import '../domain/models/exam_test_model.dart';
import '../domain/models/handwriting_submission.dart';

/// Follows a submitted test until all its handwriting answers have a score.
///
/// The server updates the total whenever an answer is scored, so both the
/// attempt and the answers are read again.
class ExamPendingScoreWatcher extends ChangeNotifier {
  ExamPendingScoreWatcher({
    required ExamTestSubmitResult result,
    required Iterable<HandwritingSubmission> submissions,
    required Future<HandwritingSubmission> Function(int submissionId)
    fetchSubmission,
    required Future<ExamTestAttemptModel?> Function(int attemptId) fetchAttempt,
  }) : _attemptId = result.attemptId,
       _pendingCount = result.pendingCount,
       _score = result.score,
       _passed = result.passed,
       _submissions = {for (final s in submissions) s.quizId: s},
       _fetchSubmission = fetchSubmission,
       _fetchAttempt = fetchAttempt {
    _poller = BackoffPoller(onPoll: check);
    if (_isWaiting) _poller.start();
  }

  final int _attemptId;
  final Map<int, HandwritingSubmission> _submissions;
  final Future<HandwritingSubmission> Function(int submissionId)
  _fetchSubmission;
  final Future<ExamTestAttemptModel?> Function(int attemptId) _fetchAttempt;
  late final BackoffPoller _poller;

  int _pendingCount;
  double _score;
  bool _passed;
  bool _isDisposed = false;

  /// Above 0 while [score] and [passed] are not final.
  int get pendingCount => _pendingCount;
  double get score => _score;
  bool get passed => _passed;

  HandwritingSubmission? submissionOf(int quizId) => _submissions[quizId];

  bool get _isWaiting =>
      _pendingCount > 0 || _submissions.values.any((s) => !s.isScored);

  /// Returns true while something still waits for a score.
  ///
  /// With [includeScored], answers that already have a score are read again
  /// too, because a teacher can change the score later.
  Future<bool> check({bool includeScored = false}) async {
    for (final submission in _submissions.values.toList()) {
      if (submission.isScored && !includeScored) continue;
      final updated = await _fetchSubmission(submission.id);
      if (_isDisposed) return false;
      if (updated.isScored) {
        _submissions[submission.quizId] = updated;
        notifyListeners();
      }
    }

    final attempt = await _fetchAttempt(_attemptId);
    if (_isDisposed) return false;
    if (attempt != null &&
        (attempt.pendingCount != _pendingCount ||
            attempt.score != _score ||
            attempt.passed != _passed)) {
      _pendingCount = attempt.pendingCount;
      _score = attempt.score;
      _passed = attempt.passed;
      notifyListeners();
    }
    return _isWaiting;
  }

  @override
  void dispose() {
    _isDisposed = true;
    _poller.dispose();
    super.dispose();
  }
}
