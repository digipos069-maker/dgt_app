import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../../core/constants/app_sizes.dart';
import '../../../../../../localization/app_localizations.dart';
import '../../../../application/handwriting_controller.dart';
import '../../../../application/handwriting_error.dart';
import '../../../../data/handwriting_draft_storage.dart';
import '../../../../domain/models/handwriting_draft.dart';
import '../../../../domain/models/quiz_models.dart';
import '../quiz_button.dart';
import '../quiz_question_header.dart';
import 'handwriting_answer_editor.dart';
import 'handwriting_result_views.dart';

/// A handwriting quiz in a lesson or basic lesson: editor → waiting for a
/// score → score, with "try again". It sends its own answer.
class HandwritingQuizWidget extends ConsumerWidget {
  const HandwritingQuizWidget({
    required this.number,
    required this.question,
    super.key,
  });

  final int number;
  final QuizQuestionModel question;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final quizId = question.quizId;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        QuizQuestionHeader(number: number, question: question),
        const SizedBox(height: AppSizes.spacing16),
        if (quizId == null)
          _ErrorText(l10n.text('quizSubmissionUnavailable'))
        else
          _buildState(context, ref, quizId),
      ],
    );
  }

  Widget _buildState(BuildContext context, WidgetRef ref, int quizId) {
    final l10n = context.l10n;
    final provider = handwritingQuizControllerProvider(quizId);

    return ref
        .watch(provider)
        .when(
          loading: () => const Padding(
            padding: EdgeInsets.all(AppSizes.spacing16),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => Column(
            children: [
              _ErrorText(l10n.text(handwritingErrorKey(error))),
              TextButton.icon(
                onPressed: () => ref.invalidate(provider),
                icon: const Icon(Icons.refresh),
                label: Text(l10n.text('retry')),
              ),
            ],
          ),
          data: (state) {
            if (state.showsEditor) {
              return _Composer(quizId: quizId, state: state);
            }
            final submission = state.submission!;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                HandwritingSubmissionView(
                  question: question,
                  submission: submission,
                ),
                if (submission.isScored) ...[
                  const SizedBox(height: AppSizes.spacing16),
                  Align(
                    alignment: Alignment.centerRight,
                    child: QuizButton(
                      onPressed: ref.read(provider.notifier).writeAgain,
                      icon: Icons.refresh,
                      label: l10n.text('quizTryAgain'),
                    ),
                  ),
                ],
              ],
            );
          },
        );
  }
}

/// The editor with its send button. Typed text is saved on the device.
class _Composer extends ConsumerStatefulWidget {
  const _Composer({required this.quizId, required this.state});

  final int quizId;
  final HandwritingQuizState state;

  @override
  ConsumerState<_Composer> createState() => _ComposerState();
}

class _ComposerState extends ConsumerState<_Composer> {
  static const _saveDelay = Duration(milliseconds: 500);

  late final HandwritingDraftStorage _storage;
  late HandwritingDraft _draft;
  Timer? _saveTimer;

  @override
  void initState() {
    super.initState();
    _storage = ref.read(handwritingDraftStorageProvider);
    final saved = _storage.read(widget.quizId);
    _draft = HandwritingDraft(
      // "Try again" starts from the last answer, so it can be corrected.
      text: saved.isNotEmpty ? saved : widget.state.submission?.answerText ?? '',
    );
  }

  @override
  void dispose() {
    if (_saveTimer?.isActive ?? false) _save();
    super.dispose();
  }

  void _onChanged(HandwritingDraft draft) {
    final textChanged = draft.text != _draft.text;
    setState(() => _draft = draft);
    if (!textChanged) return;
    _saveTimer?.cancel();
    _saveTimer = Timer(_saveDelay, _save);
  }

  void _save() {
    _saveTimer?.cancel();
    unawaited(_storage.write(widget.quizId, _draft.text));
  }

  Future<void> _send() async {
    FocusScope.of(context).unfocus();
    // Saved before sending, so a failed upload can never lose the text.
    _saveTimer?.cancel();
    await _storage.write(widget.quizId, _draft.text);
    if (!mounted) return;
    await ref
        .read(handwritingQuizControllerProvider(widget.quizId).notifier)
        .send(_draft);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = widget.state;
    final canSend = !_draft.isBlank && !_draft.isTooLong;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HandwritingAnswerEditor(
          initialDraft: _draft,
          onChanged: _onChanged,
          enabled: !state.isSending,
        ),
        if (state.errorKey != null) ...[
          const SizedBox(height: AppSizes.spacing12),
          _ErrorText(l10n.text(state.errorKey!)),
        ],
        const SizedBox(height: AppSizes.spacing16),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: AppSizes.spacing8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (state.isWritingAgain)
              TextButton(
                onPressed: state.isSending
                    ? null
                    : ref
                          .read(
                            handwritingQuizControllerProvider(
                              widget.quizId,
                            ).notifier,
                          )
                          .cancelWritingAgain,
                child: Text(l10n.text('handwritingFormulaCancel')),
              ),
            QuizButton(
              onPressed: canSend ? _send : null,
              isLoading: state.isSending,
              icon: Icons.send_outlined,
              label: l10n.text('submitQuiz'),
            ),
          ],
        ),
      ],
    );
  }
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      message,
      style: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.error,
      ),
    );
  }
}
