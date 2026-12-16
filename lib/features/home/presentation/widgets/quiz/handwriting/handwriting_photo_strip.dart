import 'package:flutter/material.dart';

import '../../../../../../core/constants/app_sizes.dart';
import '../../../../../../localization/app_localizations.dart';
import '../../../../domain/models/handwriting_draft.dart';

/// Optional photos of paper work: preview, remove, camera and gallery.
class HandwritingPhotoStrip extends StatelessWidget {
  const HandwritingPhotoStrip({
    required this.images,
    required this.onTakePhoto,
    required this.onPickPhotos,
    required this.onRemove,
    super.key,
  });

  final List<HandwritingImage> images;

  /// Null disables the button.
  final VoidCallback? onTakePhoto;
  final VoidCallback? onPickPhotos;
  final ValueChanged<HandwritingImage>? onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final isFull = images.length >= HandwritingImage.maxCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n
              .text('handwritingPhotos')
              .replaceAll('{count}', '${images.length}')
              .replaceAll('{max}', '${HandwritingImage.maxCount}'),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSizes.spacing8),
        Wrap(
          spacing: AppSizes.spacing8,
          runSpacing: AppSizes.spacing8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final image in images)
              _PhotoPreview(
                key: ObjectKey(image),
                image: image,
                onRemove: onRemove == null ? null : () => onRemove!(image),
              ),
            if (!isFull) ...[
              IconButton.outlined(
                tooltip: l10n.text('handwritingTakePhoto'),
                onPressed: onTakePhoto,
                icon: const Icon(Icons.photo_camera_outlined),
              ),
              IconButton.outlined(
                tooltip: l10n.text('handwritingChoosePhoto'),
                onPressed: onPickPhotos,
                icon: const Icon(Icons.photo_library_outlined),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _PhotoPreview extends StatelessWidget {
  const _PhotoPreview({required this.image, required this.onRemove, super.key});

  static const _size = 84.0;

  final HandwritingImage image;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: _size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSizes.spacing12),
            child: Image.memory(
              image.bytes,
              fit: BoxFit.cover,
              cacheWidth: (_size * MediaQuery.devicePixelRatioOf(context))
                  .round(),
              errorBuilder: (_, _, _) =>
                  const Icon(Icons.broken_image_outlined),
            ),
          ),
          if (onRemove != null)
            Align(
              alignment: AlignmentDirectional.topEnd,
              child: IconButton.filled(
                tooltip: context.l10n.text('handwritingRemovePhoto'),
                onPressed: onRemove,
                iconSize: 16,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: 28,
                  height: 28,
                ),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black54,
                  foregroundColor: Colors.white,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.close),
              ),
            ),
        ],
      ),
    );
  }
}
