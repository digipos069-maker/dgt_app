import 'package:flutter/foundation.dart';

import 'handwriting_answer_text.dart';

/// A photo that is ready to upload (always JPG).
class HandwritingImage {
  const HandwritingImage({required this.bytes, required this.filename});

  static const maxCount = 3;
  static const maxBytes = 5 * 1024 * 1024;
  static const maxSide = 1800;

  final Uint8List bytes;
  final String filename;
}

/// What the student has written but may not have sent yet.
class HandwritingDraft {
  const HandwritingDraft({this.text = '', this.images = const []});

  /// In the [HandwritingAnswerText] format.
  final String text;
  final List<HandwritingImage> images;

  bool get isBlank => text.trim().isEmpty && images.isEmpty;

  bool get isTooLong => text.length > HandwritingAnswerText.maxLength;

  HandwritingDraft copyWith({String? text, List<HandwritingImage>? images}) {
    return HandwritingDraft(
      text: text ?? this.text,
      images: images ?? this.images,
    );
  }

  /// Photos are compared by identity: they are never edited in place.
  @override
  bool operator ==(Object other) =>
      other is HandwritingDraft &&
      other.text == text &&
      listEquals(other.images, images);

  @override
  int get hashCode => Object.hash(text, Object.hashAll(images));
}
