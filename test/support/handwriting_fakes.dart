import 'dart:async';

import 'package:dgt_app/core/services/local_storage_service.dart';
import 'package:dgt_app/features/auth/application/auth_controller.dart';
import 'package:dgt_app/features/auth/domain/models/user_model.dart';
import 'package:dgt_app/features/home/data/handwriting_image_service.dart';
import 'package:dgt_app/features/home/data/handwriting_repository.dart';
import 'package:dgt_app/features/home/domain/models/handwriting_draft.dart';
import 'package:dgt_app/features/home/domain/models/handwriting_submission.dart';
import 'package:dgt_app/features/home/domain/models/quiz_models.dart';
import 'package:dgt_app/features/home/presentation/widgets/quiz/handwriting/formula_editor_sheet.dart';
import 'package:dgt_app/localization/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:shared_preferences/shared_preferences.dart';

const handwritingQuiz = QuizQuestionModel(
  id: '35',
  quizId: 35,
  type: QuizType.handwriting,
  questionKey: 'ដោះស្រាយសមីការ',
  textExplain: 'The solution is 2',
);

final khmer = AppLocalizations(const Locale('km'));

HandwritingSubmission submissionWith({
  int id = 12,
  int quizId = 35,
  HandwritingStatus status = HandwritingStatus.pending,
  double? score,
  String feedback = '',
  String answerText = 'ចម្លើយ',
}) => HandwritingSubmission(
  id: id,
  quizId: quizId,
  status: status,
  maxScore: 10,
  score: score,
  feedback: feedback,
  answerText: answerText,
);

class SignedInAuthController extends AuthController {
  @override
  Future<UserModel?> build() async => const UserModel(
    id: 'student',
    email: 's@example.com',
    username: 'Student',
    token: 'token',
  );
}

/// Records uploads and answers with what the test sets.
class FakeHandwritingRepository implements HandwritingRepository {
  HandwritingSubmission? latest;
  HandwritingSubmission? current;
  Object? submitError;
  Completer<void>? submitGate;
  int nextId = 12;
  int fetchCount = 0;
  final sent = <({int quizId, HandwritingDraft draft, int? examTestId})>[];

  @override
  Future<HandwritingSubmission?> fetchLatest({
    required int quizId,
    required String token,
  }) async => latest;

  @override
  Future<HandwritingSubmission> fetchById({
    required int submissionId,
    required String token,
  }) async {
    fetchCount++;
    return current ?? submissionWith(id: submissionId);
  }

  @override
  Future<HandwritingSubmission> submit({
    required int quizId,
    required HandwritingDraft draft,
    required String token,
    int? examTestId,
  }) async {
    sent.add((quizId: quizId, draft: draft, examTestId: examTestId));
    await submitGate?.future;
    if (submitError case final error?) throw error;
    return submissionWith(
      id: nextId++,
      quizId: quizId,
      answerText: draft.text,
      status: examTestId == null
          ? HandwritingStatus.pending
          : HandwritingStatus.draft,
    );
  }
}

class FakeHandwritingImageService implements HandwritingImageService {
  List<HandwritingImage> next = const [];
  int? lastLimit;

  @override
  Future<List<HandwritingImage>> takePhoto() async => next;

  @override
  Future<List<HandwritingImage>> pickFromGallery({required int limit}) async {
    lastLimit = limit;
    return next;
  }
}

/// Stands in for the MathLive sheet.
class FakeFormulaBox {
  String? result;
  final openedWith = <String>[];

  Future<String?> open(BuildContext context, {String initialLatex = ''}) async {
    openedWith.add(initialLatex);
    return result;
  }
}

class HandwritingTestBed {
  final repository = FakeHandwritingRepository();
  final images = FakeHandwritingImageService();
  final formulaBox = FakeFormulaBox();
  late final SharedPreferences preferences;

  Future<void> setUp([Map<String, Object> stored = const {}]) async {
    SharedPreferences.setMockInitialValues(stored);
    preferences = await SharedPreferences.getInstance();
  }

  List<Override> get overrides => [
    authControllerProvider.overrideWith(SignedInAuthController.new),
    sharedPreferencesProvider.overrideWithValue(preferences),
    handwritingRepositoryProvider.overrideWithValue(repository),
    handwritingImageServiceProvider.overrideWithValue(images),
    formulaEditorLauncherProvider.overrideWithValue(formulaBox.open),
  ];

  Widget app(Widget home, {List<Override> extra = const []}) => ProviderScope(
    overrides: [...overrides, ...extra],
    child: MaterialApp(
      locale: const Locale('km'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: home,
    ),
  );
}
