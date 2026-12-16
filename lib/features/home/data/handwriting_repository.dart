import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_http_client_provider.dart';
import '../../../core/utils/app_exception.dart';
import '../domain/models/handwriting_draft.dart';
import '../domain/models/handwriting_submission.dart';
import 'handwriting_api_service.dart';

final handwritingRepositoryProvider = Provider<HandwritingRepository>(
  (ref) => HandwritingRepository(
    HandwritingApiService(client: ref.watch(apiHttpClientProvider)),
  ),
);

class HandwritingRepository {
  const HandwritingRepository(this._apiService);

  final HandwritingApiService _apiService;

  Future<HandwritingSubmission> submit({
    required int quizId,
    required HandwritingDraft draft,
    required String token,
    int? examTestId,
  }) async {
    final json = await _apiService.submit(
      quizId: quizId,
      draft: draft,
      token: token,
      examTestId: examTestId,
    );
    return _require(json);
  }

  Future<HandwritingSubmission> fetchById({
    required int submissionId,
    required String token,
  }) async {
    final json = await _apiService.fetchById(
      submissionId: submissionId,
      token: token,
    );
    return _require(json);
  }

  /// The student's newest answer to a lesson quiz, or null if there is none.
  Future<HandwritingSubmission?> fetchLatest({
    required int quizId,
    required String token,
  }) async {
    final json = await _apiService.fetchLatest(quizId: quizId, token: token);
    return HandwritingSubmission.tryParse(json);
  }

  HandwritingSubmission _require(Map<String, dynamic> json) {
    final submission = HandwritingSubmission.tryParse(json);
    if (submission == null) {
      throw const AppException('Handwriting response has no data');
    }
    return submission;
  }
}
