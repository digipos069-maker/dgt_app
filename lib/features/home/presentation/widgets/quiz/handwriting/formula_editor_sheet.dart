import 'dart:convert';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../../../../core/constants/app_sizes.dart';
import '../../../../../../localization/app_localizations.dart';
import '../../../../domain/models/handwriting_answer_text.dart';
import '../quiz_button.dart';

/// Opens the formula box. Completes with the finished LaTeX (empty when the
/// student cleared the formula), or null when cancelled.
typedef FormulaEditorLauncher =
    Future<String?> Function(BuildContext context, {String initialLatex});

/// A provider, so tests can replace the WebView.
final formulaEditorLauncherProvider = Provider<FormulaEditorLauncher>(
  (ref) => showFormulaEditorSheet,
);

Future<String?> showFormulaEditorSheet(
  BuildContext context, {
  String initialLatex = '',
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    // Dragging inside the box moves the cursor, not the sheet.
    enableDrag: false,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppSizes.cardRadius),
      ),
    ),
    clipBehavior: Clip.antiAlias,
    builder: (_) => FormulaEditorSheet(initialLatex: initialLatex),
  );
}

/// MathLive in a WebView. All its files are app assets, so it works offline.
class FormulaEditorSheet extends StatefulWidget {
  const FormulaEditorSheet({this.initialLatex = '', super.key});

  final String initialLatex;

  @override
  State<FormulaEditorSheet> createState() => _FormulaEditorSheetState();
}

class _FormulaEditorSheetState extends State<FormulaEditorSheet> {
  static const _pageAsset = 'assets/mathlive/formula_editor.html';

  /// Formula field plus the five key rows of `formula_editor.html`.
  static const _editorHeight = 430.0;

  late final WebViewController _webView;
  bool _isReady = false;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _webView = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel('FormulaBox', onMessageReceived: _onMessage)
      ..setNavigationDelegate(
        NavigationDelegate(
          // The page is local and has no links.
          onNavigationRequest: (request) =>
              request.url.startsWith('file:') || request.url == 'about:blank'
              ? NavigationDecision.navigate
              : NavigationDecision.prevent,
          onWebResourceError: (error) {
            developer.log(
              'Formula box failed to load: ${error.description}',
              name: 'dgt.quiz',
            );
            if (mounted && error.isForMainFrame != false) {
              setState(() => _hasError = true);
            }
          },
        ),
      );
    _load();
  }

  Future<void> _load() async {
    try {
      await _webView.loadFlutterAsset(_pageAsset);
    } on Object catch (error, stackTrace) {
      developer.log(
        'Formula box failed to load',
        name: 'dgt.quiz',
        error: error,
        stackTrace: stackTrace,
      );
      if (mounted) setState(() => _hasError = true);
    }
  }

  void _onMessage(JavaScriptMessage message) {
    if (!mounted) return;
    final data = jsonDecode(message.message);
    if (data is! Map<String, dynamic>) return;
    switch (data['type']) {
      case 'ready':
        final isDark = Theme.of(context).brightness == Brightness.dark;
        _webView.runJavaScript(
          'openFormula(${jsonEncode(widget.initialLatex)}, $isDark)',
        );
        setState(() => _isReady = true);
      case 'submit':
        Navigator.of(
          context,
        ).pop(HandwritingAnswerText.cleanLatex('${data['latex'] ?? ''}'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;

    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSizes.spacing8,
              AppSizes.spacing8,
              AppSizes.spacing12,
              AppSizes.spacing4,
            ),
            child: Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l10n.text('handwritingFormulaCancel')),
                ),
                const Spacer(),
                QuizButton(
                  onPressed: _isReady
                      ? () => _webView.runJavaScript('submitFormula()')
                      : null,
                  label: l10n.text('handwritingFormulaInsert'),
                ),
              ],
            ),
          ),
          // Shrinks on short screens (landscape), where the page switches to
          // smaller keys.
          Flexible(
            child: SizedBox(
              height: _editorHeight,
              child: _hasError
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSizes.spacing24),
                        child: Text(
                          l10n.text('handwritingFormulaLoadFailed'),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.error,
                          ),
                        ),
                      ),
                    )
                  : Stack(
                      children: [
                        WebViewWidget(
                          controller: _webView,
                          gestureRecognizers: {
                            Factory<OneSequenceGestureRecognizer>(
                              EagerGestureRecognizer.new,
                            ),
                          },
                        ),
                        if (!_isReady)
                          const Center(child: CircularProgressIndicator()),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
