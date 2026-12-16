import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../../core/constants/app_sizes.dart';
import '../../../../../../localization/app_localizations.dart';
import '../../../../data/handwriting_image_service.dart';
import '../../../../domain/models/handwriting_answer_text.dart';
import '../../../../domain/models/handwriting_draft.dart';
import 'formula_editor_sheet.dart';
import 'handwriting_photo_strip.dart';
import 'handwriting_text_controller.dart';

/// Where the student writes: a text area with formulas, and optional photos.
/// Used by lessons and exam tests; sending is up to the parent.
class HandwritingAnswerEditor extends ConsumerStatefulWidget {
  const HandwritingAnswerEditor({
    required this.initialDraft,
    required this.onChanged,
    this.onEditingDone,
    this.enabled = true,
    super.key,
  });

  /// Read once; later changes come only from the student.
  final HandwritingDraft initialDraft;
  final ValueChanged<HandwritingDraft> onChanged;

  /// Called when the student leaves the answer, but not while the formula box
  /// or the photo picker is open.
  final VoidCallback? onEditingDone;
  final bool enabled;

  @override
  ConsumerState<HandwritingAnswerEditor> createState() =>
      _HandwritingAnswerEditorState();
}

class _HandwritingAnswerEditorState
    extends ConsumerState<HandwritingAnswerEditor> {
  static const _minLines = 5;

  /// The length counter appears only near the limit.
  static const _counterFrom = HandwritingAnswerText.maxLength - 1000;

  late final HandwritingTextController _controller;
  late HandwritingDraft _draft;
  final _focusNode = FocusNode();

  /// The formula box or photo picker is open.
  bool _isPicking = false;

  @override
  void initState() {
    super.initState();
    _draft = widget.initialDraft;
    _controller = HandwritingTextController(answerText: _draft.text)
      ..onFormulaTap = _editFormula
      ..addListener(_onTextChanged);
    _focusNode.addListener(_onFocusChanged);
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    // Also called when only the cursor moves.
    final text = _controller.answerText;
    if (text != _draft.text) _update(_draft.copyWith(text: text));
  }

  void _onFocusChanged() {
    if (!_focusNode.hasFocus && !_isPicking) widget.onEditingDone?.call();
  }

  void _update(HandwritingDraft draft) {
    setState(() => _draft = draft);
    widget.onChanged(draft);
  }

  Future<void> _addFormula() async {
    final latex = await _openFormulaBox();
    if (latex != null && latex.isNotEmpty) _controller.insertFormula(latex);
  }

  Future<void> _editFormula(String character) async {
    if (!widget.enabled || _isPicking) return;
    final latex = await _openFormulaBox(
      initialLatex: HandwritingTextController.latexOf(character) ?? '',
    );
    if (latex != null) _controller.replaceFormula(character, latex);
  }

  Future<String?> _openFormulaBox({String initialLatex = ''}) async {
    _isPicking = true;
    _focusNode.unfocus();
    try {
      final latex = await ref.read(formulaEditorLauncherProvider)(
        context,
        initialLatex: initialLatex,
      );
      return mounted ? latex : null;
    } finally {
      _isPicking = false;
      if (mounted) _focusNode.requestFocus();
    }
  }

  Future<void> _addPhotos({required bool fromCamera}) async {
    final remaining = HandwritingImage.maxCount - _draft.images.length;
    if (remaining <= 0 || _isPicking) return;
    final service = ref.read(handwritingImageServiceProvider);
    setState(() => _isPicking = true);
    _focusNode.unfocus();
    try {
      final images = fromCamera
          ? await service.takePhoto()
          : await service.pickFromGallery(limit: remaining);
      if (!mounted) return;
      if (images.any((i) => i.bytes.length > HandwritingImage.maxBytes)) {
        _showError('handwritingErrorImageTooLarge');
      } else if (images.isNotEmpty) {
        _update(_draft.copyWith(images: [..._draft.images, ...images]));
      }
    } on Object catch (error, stackTrace) {
      developer.log(
        'Could not add a photo',
        name: 'dgt.quiz',
        error: error,
        stackTrace: stackTrace,
      );
      _showError('handwritingPhotoFailed');
    } finally {
      if (mounted) {
        setState(() => _isPicking = false);
        widget.onEditingDone?.call();
      }
    }
  }

  void _removePhoto(HandwritingImage image) {
    _update(
      _draft.copyWith(
        images: _draft.images.where((i) => !identical(i, image)).toList(),
      ),
    );
    if (!_focusNode.hasFocus) widget.onEditingDone?.call();
  }

  void _showError(String key) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(context.l10n.text(key)),
          backgroundColor: Theme.of(context).colorScheme.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final length = _draft.text.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The button belongs to the field: tapping it keeps the cursor.
        TextFieldTapRegion(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              onPressed: widget.enabled && !_isPicking ? _addFormula : null,
              icon: const Icon(Icons.functions),
              label: Text(l10n.text('handwritingAddFormula')),
            ),
          ),
        ),
        const SizedBox(height: AppSizes.spacing8),
        TextField(
          controller: _controller,
          focusNode: _focusNode,
          enabled: widget.enabled,
          minLines: _minLines,
          maxLines: null,
          keyboardType: TextInputType.multiline,
          textInputAction: TextInputAction.newline,
          inputFormatters: const [UnknownFormulaFormatter()],
          onTapOutside: (_) => _focusNode.unfocus(),
          // Lines grow with fractions and Khmer vowels instead of clipping.
          strutStyle: StrutStyle.disabled,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurface,
            height: 1.6,
          ),
          decoration: InputDecoration(
            hintText: l10n.text('handwritingHint'),
            hintMaxLines: 3,
            counterText: length >= _counterFrom
                ? '$length/${HandwritingAnswerText.maxLength}'
                : null,
            errorText: _draft.isTooLong
                ? l10n.text('handwritingErrorTooLong')
                : null,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppSizes.spacing16),
            ),
          ),
        ),
        const SizedBox(height: AppSizes.spacing12),
        HandwritingPhotoStrip(
          images: _draft.images,
          onTakePhoto: widget.enabled && !_isPicking
              ? () => _addPhotos(fromCamera: true)
              : null,
          onPickPhotos: widget.enabled && !_isPicking
              ? () => _addPhotos(fromCamera: false)
              : null,
          onRemove: widget.enabled ? _removePhoto : null,
        ),
      ],
    );
  }
}
