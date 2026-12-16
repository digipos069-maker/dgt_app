import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/utils/app_exception.dart';
import '../domain/models/handwriting_draft.dart';

class HandwritingApiService {
  HandwritingApiService({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;

  static const _readTimeout = Duration(seconds: 15);

  /// Up to 3 photos over a slow connection.
  static const _uploadTimeout = Duration(seconds: 60);

  /// `POST /api/quiz/handwriting` (multipart). The API refuses unknown
  /// fields, so only the documented ones are sent.
  Future<Map<String, dynamic>> submit({
    required int quizId,
    required HandwritingDraft draft,
    required String token,
    int? examTestId,
  }) async {
    final request =
        http.MultipartRequest(
            'POST',
            Uri.parse('${ApiConstants.baseUrl}${ApiConstants.handwritingPath}'),
          )
          ..headers.addAll(_headers(token))
          ..fields['quizId'] = '$quizId';
    if (draft.text.trim().isNotEmpty) request.fields['text'] = draft.text;
    if (examTestId != null) request.fields['examTestId'] = '$examTestId';
    for (final image in draft.images) {
      request.files.add(
        http.MultipartFile.fromBytes(
          'images',
          image.bytes,
          filename: image.filename,
          contentType: MediaType('image', 'jpeg'),
        ),
      );
    }

    // The limit covers the whole exchange, not only the response headers.
    final response = await _client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(_uploadTimeout);
    return _readResponse(response);
  }

  /// `GET /api/quiz/handwriting/:id`
  Future<Map<String, dynamic>> fetchById({
    required int submissionId,
    required String token,
  }) {
    return _get(
      Uri.parse(
        '${ApiConstants.baseUrl}${ApiConstants.handwritingPath}/$submissionId',
      ),
      token,
    );
  }

  /// `GET /api/quiz/handwriting/latest?quizId=35`
  Future<Map<String, dynamic>> fetchLatest({
    required int quizId,
    required String token,
  }) {
    return _get(
      Uri.parse(
        '${ApiConstants.baseUrl}${ApiConstants.handwritingPath}/latest'
        '?quizId=$quizId',
      ),
      token,
    );
  }

  Future<Map<String, dynamic>> _get(Uri uri, String token) async {
    final response = await _client
        .get(uri, headers: _headers(token))
        .timeout(_readTimeout);
    return _readResponse(response);
  }

  Map<String, String> _headers(String token) => {
    'Accept': 'application/json',
    'Authorization': 'Bearer $token',
  };

  Map<String, dynamic> _readResponse(http.Response response) {
    final jsonBody = _decodeBody(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AppException(
        _readMessage(jsonBody) ?? 'Handwriting request failed',
        statusCode: response.statusCode,
      );
    }
    if (jsonBody is! Map<String, dynamic>) {
      throw const AppException('Invalid handwriting response format');
    }
    return jsonBody;
  }

  Object? _decodeBody(String body) {
    try {
      return jsonDecode(body);
    } on FormatException {
      return null;
    }
  }

  String? _readMessage(Object? jsonBody) {
    if (jsonBody is! Map<String, dynamic>) return null;
    final message = jsonBody['message'] ?? jsonBody['error'];
    if (message is List) return message.join(', ');
    return message is String && message.trim().isNotEmpty
        ? message.trim()
        : null;
  }
}
