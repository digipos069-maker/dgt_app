enum HandwritingStatus {
  /// Uploaded for an exam test that is not submitted yet.
  draft,

  /// Waiting for a score.
  pending,

  /// Scored by AI.
  graded,

  /// Scored by a teacher.
  reviewed;

  /// An unknown status is treated as waiting, so no score is ever invented.
  static HandwritingStatus parse(Object? value) {
    final name = value?.toString().toLowerCase();
    return values.firstWhere(
      (status) => status.name == name,
      orElse: () => HandwritingStatus.pending,
    );
  }
}

/// One answer from `/api/quiz/handwriting`.
class HandwritingSubmission {
  const HandwritingSubmission({
    required this.id,
    required this.quizId,
    required this.status,
    this.examTestId,
    this.attemptId,
    this.maxScore = 0,
    this.answerText = '',
    this.score,
    this.feedback = '',
    this.transcript = '',
    this.createdAt,
  });

  /// Reads `{ "data": {...} }`. Returns null for `{ "data": null }`.
  static HandwritingSubmission? tryParse(Map<String, dynamic> json) {
    final data = json.containsKey('data') ? json['data'] : json;
    if (data is! Map<String, dynamic>) return null;
    final id = _readInt(data['id']);
    final quizId = _readInt(data['quizId']);
    if (id == null || quizId == null) {
      throw const FormatException('Invalid handwriting submission');
    }

    return HandwritingSubmission(
      id: id,
      quizId: quizId,
      status: HandwritingStatus.parse(data['status']),
      examTestId: _readInt(data['examTestId']),
      attemptId: _readInt(data['attemptId']),
      maxScore: _readDouble(data['maxScore']) ?? 0,
      answerText: data['answerText']?.toString() ?? '',
      score: _readDouble(data['score']),
      feedback: data['feedback']?.toString().trim() ?? '',
      transcript: data['transcript']?.toString().trim() ?? '',
      createdAt: DateTime.tryParse(data['createdAt']?.toString() ?? ''),
    );
  }

  final int id;
  final int quizId;
  final HandwritingStatus status;
  final int? examTestId;
  final int? attemptId;
  final double maxScore;
  final String answerText;
  final double? score;
  final String feedback;

  /// What the AI read from the photos.
  final String transcript;
  final DateTime? createdAt;

  bool get isScored =>
      score != null &&
      (status == HandwritingStatus.graded ||
          status == HandwritingStatus.reviewed);

  bool get isScoredByTeacher => status == HandwritingStatus.reviewed;
}

/// `7.0` → `7`, `7.50` → `7.5`.
String formatHandwritingScore(double score) {
  return score
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'\.?0+$'), '');
}

int? _readInt(Object? value) {
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '');
}

double? _readDouble(Object? value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '');
}
