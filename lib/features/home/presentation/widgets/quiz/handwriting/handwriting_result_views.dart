import 'package:flutter/material.dart';

import '../../../../../../core/constants/app_sizes.dart';
import '../../../../../../core/widgets/mixed_latex_text.dart';
import '../../../../../../localization/app_localizations.dart';
import '../../../../../../theme/app_colors.dart';
import '../../../../domain/models/handwriting_submission.dart';
import '../../../../domain/models/quiz_models.dart';
import '../../../../domain/models/resource_document_model.dart';
import '../../resource_video_viewer.dart';
import '../quiz_explanation_card.dart';

/// An answer that was sent: "waiting for a score", or the score with the
/// feedback and explanation. The explanation gives away the solution, so it
/// appears only together with the score.
class HandwritingSubmissionView extends StatelessWidget {
  const HandwritingSubmissionView({
    required this.question,
    required this.submission,
    super.key,
  });

  final QuizQuestionModel question;
  final HandwritingSubmission submission;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final explanation = question.textExplain?.trim() ?? '';
    final videoUrl = question.videoExplainUrl?.trim() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (submission.isScored)
          _ScoreCard(submission: submission)
        else
          const _WaitingCard(),
        if (submission.answerText.trim().isNotEmpty) ...[
          const SizedBox(height: AppSizes.spacing12),
          _LabeledText(
            label: l10n.text('handwritingYourAnswer'),
            text: submission.answerText,
          ),
        ],
        if (submission.isScored) ...[
          if (submission.transcript.isNotEmpty) ...[
            const SizedBox(height: AppSizes.spacing12),
            _LabeledText(
              label: l10n.text('handwritingTranscript'),
              text: submission.transcript,
            ),
          ],
          if (submission.feedback.isNotEmpty) ...[
            const SizedBox(height: AppSizes.spacing12),
            _LabeledText(
              label: l10n.text('handwritingFeedback'),
              text: submission.feedback,
            ),
          ],
          if (explanation.isNotEmpty) ...[
            const SizedBox(height: AppSizes.spacing12),
            QuizExplanationCard(text: explanation),
          ],
          if (videoUrl.isNotEmpty) ...[
            const SizedBox(height: AppSizes.spacing12),
            _ExplanationVideo(url: videoUrl),
          ],
        ],
      ],
    );
  }
}

class _WaitingCard extends StatelessWidget {
  const _WaitingCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;

    return _StatusCard(
      color: theme.colorScheme.secondary,
      child: Row(
        children: [
          Icon(Icons.hourglass_top, color: theme.colorScheme.secondary),
          const SizedBox(width: AppSizes.spacing12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.text('handwritingWaiting'),
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.secondary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: AppSizes.spacing4),
                Text(
                  l10n.text('handwritingWaitingHint'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ScoreCard extends StatelessWidget {
  const _ScoreCard({required this.submission});

  final HandwritingSubmission submission;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final score = formatHandwritingScore(submission.score!);
    final maxScore = formatHandwritingScore(submission.maxScore);

    return _StatusCard(
      color: AppColors.success,
      child: Row(
        children: [
          Text(
            '$score / $maxScore',
            style: theme.textTheme.headlineSmall?.copyWith(
              color: AppColors.success,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(width: AppSizes.spacing12),
          Expanded(
            child: Text(
              context.l10n.text(
                submission.isScoredByTeacher
                    ? 'handwritingScoredByTeacher'
                    : 'handwritingScoredByAi',
              ),
              textAlign: TextAlign.end,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.color, required this.child});

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSizes.spacing16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppSizes.cardRadius),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: child,
    );
  }
}

class _LabeledText extends StatelessWidget {
  const _LabeledText({required this.label, required this.text});

  final String label;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.secondary,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: AppSizes.spacing4),
        MixedLatexText(
          text: text,
          allowHtml: false,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurface,
            height: 1.6,
          ),
        ),
      ],
    );
  }
}

/// Loads the video only when the student asks for it.
class _ExplanationVideo extends StatefulWidget {
  const _ExplanationVideo({required this.url});

  final String url;

  @override
  State<_ExplanationVideo> createState() => _ExplanationVideoState();
}

class _ExplanationVideoState extends State<_ExplanationVideo> {
  bool _isOpen = false;

  @override
  Widget build(BuildContext context) {
    if (!_isOpen) {
      return OutlinedButton.icon(
        onPressed: () => setState(() => _isOpen = true),
        icon: const Icon(Icons.play_circle_outline),
        label: Text(context.l10n.text('handwritingWatchExplanation')),
      );
    }
    return ResourceVideoViewer(
      document: ResourceDocumentModel(
        id: '',
        year: 0,
        title: '',
        description: '',
        subjectId: '',
        subjectName: '',
        type: ResourceDocumentType.video,
        sourceUrl: widget.url,
        pageCount: 0,
        durationLabel: '',
      ),
    );
  }
}
