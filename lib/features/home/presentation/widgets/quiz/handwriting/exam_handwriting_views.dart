import 'package:flutter/material.dart';

import '../../../../../../core/constants/app_sizes.dart';
import '../../../../../../localization/app_localizations.dart';
import '../../../../../../theme/app_colors.dart';
import '../../../../application/exam_handwriting_uploader.dart';
import '../../../../domain/models/handwriting_draft.dart';
import '../../../../domain/models/handwriting_submission.dart';
import '../../../../domain/models/quiz_models.dart';
import '../quiz_question_header.dart';
import 'handwriting_answer_editor.dart';
import 'handwriting_result_views.dart';

/// A handwriting question while the test is running: only the editor and
/// whether the answer has reached the server.
class ExamHandwritingEditor extends StatelessWidget {
  const ExamHandwritingEditor({
    required this.number,
    required this.question,
    required this.initialDraft,
    required this.uploadStatus,
    required this.onChanged,
    required this.onEditingDone,
    this.enabled = true,
    super.key,
  });

  final int number;
  final QuizQuestionModel question;
  final HandwritingDraft initialDraft;
  final HandwritingUploadStatus uploadStatus;
  final ValueChanged<HandwritingDraft> onChanged;
  final VoidCallback onEditingDone;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        QuizQuestionHeader(number: number, question: question),
        const SizedBox(height: AppSizes.spacing16),
        HandwritingAnswerEditor(
          initialDraft: initialDraft,
          onChanged: onChanged,
          onEditingDone: onEditingDone,
          enabled: enabled,
        ),
        if (uploadStatus != HandwritingUploadStatus.none) ...[
          const SizedBox(height: AppSizes.spacing8),
          _UploadStatusRow(status: uploadStatus),
        ],
      ],
    );
  }
}

class _UploadStatusRow extends StatelessWidget {
  const _UploadStatusRow({required this.status});

  final HandwritingUploadStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (icon, color, key) = switch (status) {
      HandwritingUploadStatus.uploaded => (
        Icons.cloud_done_outlined,
        AppColors.success,
        'handwritingUploaded',
      ),
      HandwritingUploadStatus.failed => (
        Icons.cloud_off_outlined,
        theme.colorScheme.error,
        'handwritingUploadLater',
      ),
      HandwritingUploadStatus.uploading || HandwritingUploadStatus.none => (
        Icons.cloud_upload_outlined,
        theme.colorScheme.onSurfaceVariant,
        'handwritingUploading',
      ),
    };

    return Row(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: AppSizes.spacing8),
        Expanded(
          child: Text(
            context.l10n.text(key),
            style: theme.textTheme.bodySmall?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

/// A handwriting question after the test: waiting, scored, or a note when no
/// answer was sent.
class ExamHandwritingReview extends StatelessWidget {
  const ExamHandwritingReview({
    required this.number,
    required this.question,
    required this.submission,
    required this.wasAnswered,
    super.key,
  });

  final int number;
  final QuizQuestionModel question;

  /// Null when the answer is not part of the submitted test.
  final HandwritingSubmission? submission;
  final bool wasAnswered;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final submission = this.submission;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        QuizQuestionHeader(number: number, question: question),
        const SizedBox(height: AppSizes.spacing16),
        if (submission != null)
          HandwritingSubmissionView(question: question, submission: submission)
        else
          Text(
            context.l10n.text(
              wasAnswered ? 'handwritingNotSent' : 'examTestUnanswered',
            ),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}
