import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../core/utils/app_exception.dart';

/// The translation key of the message to show when an answer cannot be sent
/// or read.
String handwritingErrorKey(Object error) {
  if (error is AppException) {
    return switch (error.statusCode) {
      400 => 'handwritingErrorInvalid',
      401 => 'handwritingErrorSignIn',
      413 => 'handwritingErrorImageTooLarge',
      429 =>
        error.message.toLowerCase().contains('handwriting')
            ? 'handwritingErrorHandwritingLimit'
            : 'handwritingErrorQuizLimit',
      _ => 'handwritingErrorGeneric',
    };
  }
  if (error is TimeoutException ||
      error is SocketException ||
      error is http.ClientException) {
    return 'handwritingErrorNetwork';
  }
  return 'handwritingErrorGeneric';
}
