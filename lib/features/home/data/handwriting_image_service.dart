import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import '../domain/models/handwriting_draft.dart';

final handwritingImageServiceProvider = Provider<HandwritingImageService>(
  (ref) => HandwritingImageService(),
);

/// Takes or picks photos of paper work and makes them ready to upload: JPG,
/// with the longest side at most [HandwritingImage.maxSide].
class HandwritingImageService {
  HandwritingImageService({ImagePicker? picker})
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  static const _quality = 85;

  Future<List<HandwritingImage>> takePhoto() async {
    final file = await _picker.pickImage(
      source: ImageSource.camera,
      maxWidth: HandwritingImage.maxSide.toDouble(),
      maxHeight: HandwritingImage.maxSide.toDouble(),
      imageQuality: _quality,
      requestFullMetadata: false,
    );
    return _prepare([?file]);
  }

  /// At most [limit] photos are returned, even where the system picker does
  /// not enforce it.
  Future<List<HandwritingImage>> pickFromGallery({required int limit}) async {
    final maxSide = HandwritingImage.maxSide.toDouble();
    // The multiple picker does not accept a limit of 1.
    final files = limit <= 1
        ? [
            ?await _picker.pickImage(
              source: ImageSource.gallery,
              maxWidth: maxSide,
              maxHeight: maxSide,
              imageQuality: _quality,
              requestFullMetadata: false,
            ),
          ]
        : await _picker.pickMultiImage(
            limit: limit,
            maxWidth: maxSide,
            maxHeight: maxSide,
            imageQuality: _quality,
            requestFullMetadata: false,
          );
    return _prepare(files.take(limit));
  }

  Future<List<HandwritingImage>> _prepare(Iterable<XFile> files) async {
    final images = <HandwritingImage>[];
    for (final file in files) {
      final stamp = DateTime.now().microsecondsSinceEpoch;
      images.add(
        HandwritingImage(
          bytes: await toUploadJpeg(await file.readAsBytes()),
          filename: 'answer_$stamp.jpg',
        ),
      );
    }
    return images;
  }

  /// The picker already resizes and usually returns JPG. Anything else (PNG,
  /// or HEIC on some phones) is decoded by the system and saved as JPG.
  @visibleForTesting
  static Future<Uint8List> toUploadJpeg(Uint8List bytes) async {
    if (_isJpeg(bytes) && bytes.length <= HandwritingImage.maxBytes) {
      return bytes;
    }

    const maxSide = HandwritingImage.maxSide;
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final codec = await ui.instantiateImageCodecWithSize(
      buffer,
      getTargetSize: (width, height) {
        if (width <= maxSide && height <= maxSide) {
          return const ui.TargetImageSize();
        }
        return width >= height
            ? const ui.TargetImageSize(width: maxSide)
            : const ui.TargetImageSize(height: maxSide);
      },
    );
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    try {
      final pixels = await image.toByteData();
      if (pixels == null) throw const FormatException('Unreadable image');
      return await compute(_encodeJpeg, (
        pixels: pixels.buffer.asUint8List(),
        width: image.width,
        height: image.height,
      ));
    } finally {
      image.dispose();
    }
  }

  static bool _isJpeg(Uint8List bytes) =>
      bytes.length > 2 && bytes[0] == 0xFF && bytes[1] == 0xD8;

  static Uint8List _encodeJpeg(
    ({Uint8List pixels, int width, int height}) source,
  ) {
    final photo = img.Image.fromBytes(
      width: source.width,
      height: source.height,
      bytes: source.pixels.buffer,
      numChannels: 4,
    );
    // JPG has no transparency; without a white page it would turn black.
    final page = img.Image(width: source.width, height: source.height)
      ..clear(img.ColorRgb8(255, 255, 255));
    img.compositeImage(page, photo);
    return img.encodeJpg(page, quality: _quality);
  }
}
