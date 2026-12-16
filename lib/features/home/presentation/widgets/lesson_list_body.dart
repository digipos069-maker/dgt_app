import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/constants/app_sizes.dart';
import '../../../../localization/app_localizations.dart';
import '../../../../theme/app_colors.dart';
import '../../../../router/navigation_extensions.dart';
import '../../application/lesson_controller.dart';
import '../../application/tutorial_controller.dart';
import '../../domain/models/lesson_model.dart';
import '../pages/lesson_detail_page.dart';
import '../pages/learning_center_page.dart';
import '../pages/quiz_by_lesson_page.dart';
import 'quiz/quiz_button.dart';
import 'lesson_list_skeleton.dart';

class LessonListBody extends ConsumerWidget {
  const LessonListBody({
    required this.courseId,
    this.gradeId,
    this.gradeNumber,
    this.subjectId,
    super.key,
  });

  final String courseId;
  final int? gradeId;
  final int? gradeNumber;
  final int? subjectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final battambangTheme = GoogleFonts.battambangTextTheme(
      theme.textTheme,
    ).apply(fontSizeDelta: 3);
    final lessonId = int.tryParse(courseId);
    final tutorialRequest =
        gradeId == null || subjectId == null || lessonId == null
        ? null
        : TutorialRequest(
            subjectId: subjectId!,
            gradeId: gradeId!,
            lessonId: lessonId,
          );
    final lessonsState = tutorialRequest == null
        ? ref.watch(lessonBundleProvider(courseId))
        : ref.watch(tutorialBundleProvider(tutorialRequest));

    return Theme(
      data: theme.copyWith(textTheme: battambangTheme),
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(
          overscroll: false,
        ),
        child: RefreshIndicator(
          edgeOffset: 56,
          displacement: 72,
          color: theme.colorScheme.primary,
          backgroundColor: theme.colorScheme.surface,
          onRefresh: () => _refreshLessons(ref, tutorialRequest: tutorialRequest),
          child: SafeArea(
          child: Column(
            children: [
              SizedBox(
                height: 56,
                child: _LessonHeader(
                  title: context.l10n.text('lessonsTitle'),
                  onBack: () => context.popOrGoNamed(
                    LearningCenterPage.routeName,
                    queryParameters: {
                      if (gradeId != null) 'gradeId': gradeId.toString(),
                      if (gradeNumber != null)
                        'gradeNumber': gradeNumber.toString(),
                      if (subjectId != null) 'subjectId': subjectId.toString(),
                    },
                  ),
                ),
              ),
              Expanded(
                child: lessonsState.when(
                  skipLoadingOnRefresh: false,
                  data: (bundle) => _LessonListContent(
                    bundle: bundle,
                    courseId: courseId,
                    tutorialRequest: tutorialRequest,
                    gradeId: gradeId,
                    gradeNumber: gradeNumber,
                    subjectId: subjectId,
                  ),
                  error: (_, _) => const _LessonListError(),
                  loading: () => const LessonListSkeleton(),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

  Future<void> _refreshLessons(
    WidgetRef ref, {
    required TutorialRequest? tutorialRequest,
  }) async {
    if (tutorialRequest != null) {
      final provider = tutorialBundleProvider(tutorialRequest);
      ref.invalidate(provider);
      await ref.read(provider.future);
      return;
    }
    final provider = lessonBundleProvider(courseId);
    ref.invalidate(provider);
    await ref.read(provider.future);
  }
}

class _LessonListContent extends ConsumerStatefulWidget {
  const _LessonListContent({
    required this.bundle,
    required this.courseId,
    this.tutorialRequest,
    this.gradeId,
    this.gradeNumber,
    this.subjectId,
  });

  final CourseLessonBundle bundle;
  final String courseId;
  final TutorialRequest? tutorialRequest;
  final int? gradeId;
  final int? gradeNumber;
  final int? subjectId;

  @override
  ConsumerState<_LessonListContent> createState() => _LessonListContentState();
}

class _LessonListContentState extends ConsumerState<_LessonListContent> {
  static const int _initialLimit = 10;
  static const int _scrollLimit = 5;
  late int _visibleCount;
  late final ScrollController _scrollController;
  bool _isLoadingMore = false;
  Timer? _loadMoreTimer;

  @override
  void initState() {
    super.initState();
    _visibleCount = _initialLimit.clamp(0, widget.bundle.lessons.length);
    _scrollController = ScrollController()..addListener(_onScroll);
  }

  @override
  void didUpdateWidget(covariant _LessonListContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    _isLoadingMore = false;
    if (oldWidget.bundle.lessons.length != widget.bundle.lessons.length) {
      _loadMoreTimer?.cancel();
      _visibleCount = widget.bundle.lessons.length;
    }
  }

  @override
  void dispose() {
    _loadMoreTimer?.cancel();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_isLoadingMore || widget.bundle.isFetchingMore) return;

    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      _loadMore();
    }
  }

  void _loadMore() {
    if (_isLoadingMore || widget.bundle.isFetchingMore) return;

    // 1. If server pagination has more items, trigger API loadMore
    if (widget.bundle.hasMore && widget.tutorialRequest != null) {
      setState(() {
        _isLoadingMore = true;
      });
      ref
          .read(tutorialBundleProvider(widget.tutorialRequest!).notifier)
          .loadMore();
      return;
    }

    // 2. If client-side has buffered items not yet revealed
    if (_visibleCount < widget.bundle.lessons.length) {
      setState(() {
        _isLoadingMore = true;
      });

      _loadMoreTimer?.cancel();
      _loadMoreTimer = Timer(const Duration(milliseconds: 300), () {
        if (!mounted) return;
        setState(() {
          _visibleCount = (_visibleCount + _scrollLimit).clamp(
            0,
            widget.bundle.lessons.length,
          );
          _isLoadingMore = false;
        });
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final lessons = widget.bundle.lessons
        .take(_visibleCount)
        .toList(growable: false);
    final showLoading = widget.bundle.isFetchingMore || _isLoadingMore;
    final totalItemCount = 1 + lessons.length + (showLoading ? 1 : 0);

    return ListView.builder(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(
        parent: ClampingScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(
        10,
        AppSizes.spacing32,
        10,
        AppSizes.pageBottomPadding,
      ),
      itemCount: totalItemCount,
      itemBuilder: (context, index) {
        final Widget item;
        if (index == 0) {
          item = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _LessonSummaryCard(
                bundle: widget.bundle,
                courseId: widget.courseId,
              ),
              const SizedBox(height: AppSizes.spacing32),
              Text(
                context.l10n.text('lessonsTitle'),
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: Theme.of(context).colorScheme.secondary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: AppSizes.spacing16),
            ],
          );
        } else if (index <= lessons.length) {
          final lesson = lessons[index - 1];
          final isLast = index == lessons.length && !widget.bundle.hasMore;
          item = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: AppSizes.spacing16),
                child: _LessonTile(
                  lesson: lesson,
                  gradeId: widget.gradeId,
                  gradeNumber: widget.gradeNumber,
                  subjectId: widget.subjectId,
                ),
              ),
              if (isLast) ...[
                const SizedBox(height: AppSizes.spacing8),
                _LessonEndQuizCard(courseId: widget.courseId),
                const SizedBox(height: AppSizes.spacing16),
              ],
            ],
          );
        } else {
          item = const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSizes.spacing24),
            child: Center(
              child: SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
                ),
              ),
            ),
          );
        }

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: item,
          ),
        );
      },
    );
  }
}

class _LessonHeader extends StatelessWidget {
  const _LessonHeader({required this.title, required this.onBack});

  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      color: theme.colorScheme.surface.withValues(alpha: 0.92),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSizes.spacing16,
        vertical: AppSizes.spacing8,
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: onBack,
            icon: const Icon(Icons.arrow_back),
            color: theme.colorScheme.secondary,
          ),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.secondary,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          IconButton(
            onPressed: () {},
            icon: const Icon(Icons.bookmark_border),
            color: theme.colorScheme.secondary,
          ),
        ],
      ),
    );
  }
}

void _openLessonQuiz(BuildContext context, String courseId) {
  final parsed = int.tryParse(courseId);
  final digits = RegExp(r'\d+').firstMatch(courseId)?.group(0);
  final digitsId = digits != null ? int.tryParse(digits) : null;
  final lessonId = (parsed != null && parsed > 0)
      ? parsed
      : (digitsId != null && digitsId > 0)
          ? digitsId
          : 10;
  try {
    context.pushNamed(
      QuizByLessonPage.routeName,
      pathParameters: {'lessonId': lessonId.toString()},
    );
  } on Object catch (_) {
    try {
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          builder: (_) => QuizByLessonPage(lessonId: lessonId),
        ),
      );
    } on Object catch (_) {
      try {
        context.push('/quiz-by-lesson/$lessonId');
      } on Object catch (_) {}
    }
  }
}

class _LessonSummaryCard extends StatelessWidget {
  const _LessonSummaryCard({
    required this.bundle,
    required this.courseId,
  });

  final CourseLessonBundle bundle;
  final String courseId;

  @override
  Widget build(BuildContext context) {
    const background = Color(0xFFE0F2FE);
    const foreground = AppColors.secondary;
    final theme = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppSizes.featureCardRadius),
        border: Border.all(color: AppColors.primary, width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            top: -40,
            right: -40,
            child: _BlurCircle(size: 128, opacity: 0.30),
          ),
          Positioned(
            left: -44,
            bottom: -46,
            child: _BlurCircle(size: 160, opacity: 0.20),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSizes.spacing24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.school, color: AppColors.secondary),
                    ),
                    QuizButton(
                      onPressed: () => _openLessonQuiz(context, courseId),
                      label: context.l10n.text('testYourKnowledge'),
                      icon: Icons.quiz_outlined,
                    ),
                  ],
                ),
                const SizedBox(height: AppSizes.spacing20),
                Text(
                  context.l10n.text(bundle.titleKey),
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: AppSizes.spacing8),
                Text(
                  context.l10n.text(bundle.descriptionKey),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: AppColors.secondary.withValues(alpha: 0.82),
                    height: 1.5,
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

class _LessonEndQuizCard extends StatelessWidget {
  const _LessonEndQuizCard({required this.courseId});

  final String courseId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppSizes.cardRadius),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.7),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(AppSizes.spacing20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.brandButton.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.emoji_events_outlined,
                  size: 24,
                  color: AppColors.brandButton,
                ),
              ),
              const SizedBox(width: AppSizes.spacing12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.text('finalSummaryQuizTitle'),
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.secondary,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: AppSizes.spacing4),
                    Text(
                      context.l10n.text('finalSummaryQuizSubtitle'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSizes.spacing16),
          Align(
            alignment: Alignment.centerRight,
            child: QuizButton(
              onPressed: () => _openLessonQuiz(context, courseId),
              label: context.l10n.text('testYourKnowledge'),
              icon: Icons.quiz_outlined,
            ),
          ),
        ],
      ),
    );
  }
}

class _LessonTile extends StatelessWidget {
  const _LessonTile({
    required this.lesson,
    this.gradeId,
    this.gradeNumber,
    this.subjectId,
  });

  final LessonModel lesson;
  final int? gradeId;
  final int? gradeNumber;
  final int? subjectId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLocked = lesson.type == LessonType.locked;

    return Material(
      color: isLocked
          ? theme.colorScheme.surfaceContainerLow
          : theme.colorScheme.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(AppSizes.cardRadius),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSizes.cardRadius),
        onTap: isLocked
            ? null
            : () => context.pushNamed(
                LessonDetailPage.routeName,
                pathParameters: {
                  'courseId': lesson.courseId,
                  'lessonId': lesson.id,
                },
                queryParameters: {
                  if (lesson.slug.isNotEmpty) 'slug': lesson.slug,
                  if (gradeId != null) 'gradeId': gradeId.toString(),
                  if (gradeNumber != null)
                    'gradeNumber': gradeNumber.toString(),
                  if (subjectId != null) 'subjectId': subjectId.toString(),
                },
              ),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSizes.cardRadius),
            border: Border.all(
              color: isLocked
                  ? theme.colorScheme.outlineVariant.withValues(alpha: 0.35)
                  : theme.colorScheme.surfaceContainerHighest,
              width: 2,
            ),
            boxShadow: isLocked
                ? null
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          padding: const EdgeInsets.all(AppSizes.spacing16),
          child: Row(
            children: [
              _LessonIcon(lesson: lesson),
              const SizedBox(width: AppSizes.spacing16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lesson.title?.isNotEmpty == true
                          ? lesson.title!
                          : context.l10n.text(lesson.titleKey),
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.colorScheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (lesson.type != LessonType.video) ...[
                      const SizedBox(height: AppSizes.spacing4),
                      Text(
                        _lessonMeta(context, lesson),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (lesson.isCompleted) const _CompletedBadge(),
            ],
          ),
        ),
      ),
    );
  }

  String _lessonMeta(BuildContext context, LessonModel lesson) {
    final typeKey = switch (lesson.type) {
      LessonType.video => 'lessonTypeVideo',
      LessonType.reading => 'lessonTypeReading',
      LessonType.locked => 'lessonTypeLocked',
    };
    return context.l10n.text(typeKey);
  }
}

class _LessonIcon extends StatelessWidget {
  const _LessonIcon({required this.lesson});

  final LessonModel lesson;

  @override
  Widget build(BuildContext context) {
    final colors = switch (lesson.type) {
      LessonType.video => (
        Theme.of(context).colorScheme.primaryContainer,
        Theme.of(context).colorScheme.onPrimaryContainer,
      ),
      LessonType.reading => (
        Theme.of(context).colorScheme.secondaryContainer,
        Theme.of(context).colorScheme.onSecondaryContainer,
      ),
      LessonType.locked => (
        Theme.of(context).colorScheme.surfaceContainerHighest,
        Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    };

    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(color: colors.$1, shape: BoxShape.circle),
      child: Icon(lesson.icon, color: colors.$2),
    );
  }
}

class _CompletedBadge extends StatelessWidget {
  const _CompletedBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 32,
      decoration: const BoxDecoration(
        color: Color(0xFFC0EDD0),
        shape: BoxShape.circle,
      ),
      child: const Icon(Icons.check, color: Color(0xFF002112), size: 18),
    );
  }
}

class _BlurCircle extends StatelessWidget {
  const _BlurCircle({required this.size, required this.opacity});

  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: opacity),
        shape: BoxShape.circle,
      ),
    );
  }
}

class _LessonListError extends StatelessWidget {
  const _LessonListError();

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: ClampingScrollPhysics(),
      ),
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: Text(context.l10n.text('authFailed'))),
        ),
      ],
    );
  }
}
