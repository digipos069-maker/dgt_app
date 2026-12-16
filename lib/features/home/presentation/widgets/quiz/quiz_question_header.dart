import 'package:flutter/material.dart';

import 'package:dgt_app/core/constants/app_sizes.dart';
import 'package:dgt_app/core/widgets/mixed_latex_text.dart';
import 'package:dgt_app/features/home/domain/models/quiz_models.dart';
import 'package:dgt_app/localization/app_localizations.dart';

/// Numbered question text with its optional image.
class QuizQuestionHeader extends StatelessWidget {
  const QuizQuestionHeader({
    required this.number,
    required this.question,
    super.key,
  });

  final int number;
  final QuizQuestionModel question;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final imageUrl = question.questionImageUrl?.trim() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MixedLatexText(
          text: context.l10n.text(question.questionKey),
          prefix: '${context.l10n.text('questionPrefix')}$number. ',
          prefixStyle: TextStyle(
            color: theme.colorScheme.secondary,
            fontWeight: FontWeight.w900,
          ),
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (imageUrl.isNotEmpty) ...[
          const SizedBox(height: AppSizes.spacing12),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSizes.cardRadius),
            child: Image.network(
              imageUrl,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) =>
                  const SizedBox.shrink(),
            ),
          ),
        ],
      ],
    );
  }
}
