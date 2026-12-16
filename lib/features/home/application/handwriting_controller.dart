import 'dart:developer' as developer;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/app_exception.dart';
import '../../../core/utils/backoff_poller.dart';
import '../../auth/application/auth_controller.dart';
import '../data/handwriting_draft_storage.dart';
import '../data/handwriting_repository.dart';
import '../domain/models/handwriting_draft.dart';
import '../domain/models/handwriting_submission.dart';
import 'handwriting_error.dart';

class HandwritingQuizState {
  const HandwritingQuizState({
    this.submission,
    this.isWritingAgain = false,
    this.isSending = false,
    this.errorKey,
  });

  /// The newest answer, or null when the student has not answered yet.
  final HandwritingSubmission? submission;

  /// True after "try again", until the new answer is sent.
  final bool isWritingAgain;
  final bool isSending;

  /// Translation key of the last sending error.
  final String? errorKey;

  bool get showsEditor => submission == null || isWritingAgain;
}

/// The state of one handwriting quiz in a lesson or basic lesson, by quiz id.
final handwritingQuizControllerProvider = AsyncNotifierProvider.autoDispose
    .family<HandwritingQuizController, HandwritingQuizState, int>(
      HandwritingQuizController.new,
      retry: (_, _) => null,
    );

class HandwritingQuizController extends AsyncNotifier<HandwritingQuizState> {
  HandwritingQuizController(this.quizId);

  final int quizId;
  late BackoffPoller _poller;

  @override
  Future<HandwritingQuizState> build() async {
    final token = ref.watch(
      authControllerProvider.select((state) => state.value?.token),
    );
    final poller = BackoffPoller(onPoll: _checkScore);
    _poller = poller;
    ref.onDispose(poller.dispose);

    if (token == null || token.isEmpty) return const HandwritingQuizState();

    final submission = await ref
        .watch(handwritingRepositoryProvider)
        .fetchLatest(quizId: quizId, token: token);
    if (ref.mounted && submission != null && !submission.isScored) {
      poller.start();
    }
    return HandwritingQuizState(submission: submission);
  }

  /// Returns true when the answer reached the server.
  Future<bool> send(HandwritingDraft draft) async {
    final current = state.value;
    if (current == null || current.isSending) return false;

    final draftStorage = ref.read(handwritingDraftStorageProvider);
    final repository = ref.read(handwritingRepositoryProvider);
    // Finish the upload even if the student leaves the lesson meanwhile.
    final link = ref.keepAlive();
    state = AsyncData(
      HandwritingQuizState(
        submission: current.submission,
        isWritingAgain: current.isWritingAgain,
        isSending: true,
      ),
    );
    try {
      final submission = await repository.submit(
        quizId: quizId,
        draft: draft,
        token: _requireToken(),
      );
      await draftStorage.clear(quizId);
      if (!ref.mounted) return true;
      state = AsyncData(HandwritingQuizState(submission: submission));
      if (!submission.isScored) _poller.start();
      return true;
    } on Object catch (error, stackTrace) {
      developer.log(
        'Handwriting answer submission failed',
        name: 'dgt.quiz',
        error: error,
        stackTrace: stackTrace,
      );
      if (ref.mounted) {
        state = AsyncData(
          HandwritingQuizState(
            submission: current.submission,
            isWritingAgain: current.isWritingAgain,
            errorKey: handwritingErrorKey(error),
          ),
        );
      }
      return false;
    } finally {
      link.close();
    }
  }

  void writeAgain() => _setWritingAgain(true);

  void cancelWritingAgain() => _setWritingAgain(false);

  void _setWritingAgain(bool value) {
    final current = state.value;
    if (current == null || current.isSending) return;
    state = AsyncData(
      HandwritingQuizState(
        submission: current.submission,
        isWritingAgain: value,
      ),
    );
  }

  /// Returns true while the answer still waits for a score.
  Future<bool> _checkScore() async {
    final waiting = state.value?.submission;
    if (waiting == null || waiting.isScored) return false;

    final updated = await ref
        .read(handwritingRepositoryProvider)
        .fetchById(submissionId: waiting.id, token: _requireToken());
    if (!ref.mounted) return false;
    final current = state.value;
    if (current == null || current.submission?.id != updated.id) return false;
    if (updated.isScored) {
      state = AsyncData(
        HandwritingQuizState(
          submission: updated,
          isWritingAgain: current.isWritingAgain,
          isSending: current.isSending,
        ),
      );
    }
    return !updated.isScored;
  }

  String _requireToken() {
    final token = ref.read(authControllerProvider).value?.token;
    if (token == null || token.isEmpty) {
      throw const AppException('Authentication is required', statusCode: 401);
    }
    return token;
  }
}
