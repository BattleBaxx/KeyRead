import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/word_entry.dart';
import '../../data/repositories/words_repository.dart';
import '../word_breakdown/word_breakdown_screen.dart';
import 'phrase_tokenizer.dart';

/// Lets users paste or type a sentence and tap any dictionary word in it to
/// open its phonics breakdown.
class PhraseReaderScreen extends ConsumerStatefulWidget {
  const PhraseReaderScreen({
    super.key,
    this.debounceDuration = const Duration(milliseconds: 250),
  });

  /// Delay before batch-querying `words.db` after the input changes.
  final Duration debounceDuration;

  static const String samplePhrase =
      'Please check the receipt at the pharmacy on Wednesday.';

  @override
  ConsumerState<PhraseReaderScreen> createState() => _PhraseReaderScreenState();
}

class _PhraseReaderScreenState extends ConsumerState<PhraseReaderScreen> {
  final TextEditingController _controller = TextEditingController();

  List<PhraseToken> _tokens = const [];
  Map<String, List<WordEntry>> _entriesByWord = const {};
  bool _isLookingUp = false;
  bool _lookupFailed = false;
  Timer? _debounceTimer;
  int _lookupGeneration = 0;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _controller.removeListener(_onTextChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    _debounceTimer?.cancel();
    final text = _controller.text;
    final tokens = tokenizePhrase(text);
    final uniqueWords = <String>{
      for (final token in tokens)
        if (token.lookupWord != null) token.lookupWord!,
    }.toList();

    final generation = ++_lookupGeneration;

    if (uniqueWords.isEmpty) {
      setState(() {
        _tokens = tokens;
        _entriesByWord = const {};
        _isLookingUp = false;
        _lookupFailed = false;
      });
      return;
    }

    setState(() {
      _tokens = tokens;
      _isLookingUp = true;
      _lookupFailed = false;
    });

    _debounceTimer = Timer(widget.debounceDuration, () {
      _runLookup(uniqueWords, generation);
    });
  }

  Future<void> _runLookup(List<String> words, int generation) async {
    try {
      final repo = await ref.read(wordsRepositoryProvider.future);
      if (!mounted || generation != _lookupGeneration) return;

      final results = await repo.getWords(words);
      if (!mounted || generation != _lookupGeneration) return;

      setState(() {
        _entriesByWord = results;
        _isLookingUp = false;
        _lookupFailed = false;
      });
    } catch (_) {
      if (!mounted || generation != _lookupGeneration) return;
      setState(() {
        _entriesByWord = const {};
        _isLookingUp = false;
        _lookupFailed = true;
      });
    }
  }

  void _applySamplePhrase() {
    _controller.value = const TextEditingValue(
      text: PhraseReaderScreen.samplePhrase,
      selection: TextSelection.collapsed(
        offset: PhraseReaderScreen.samplePhrase.length,
      ),
    );
  }

  void _clearPhrase() {
    _controller.clear();
  }

  void _openWord(String lookupWord) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WordBreakdownScreen(word: lookupWord),
      ),
    );
  }

  bool _hasTrickyChunk(List<WordEntry> entries) {
    return entries.any(
      (entry) => entry.chunks.any((chunk) => chunk.isTricky),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final hasText = _controller.text.isNotEmpty;
    final hasWordTokens = _tokens.any((t) => t.isWord);

    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(context, palette),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 448),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.pageMargin,
                      vertical: AppSpacing.gutterMd,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildInputCard(palette),
                        const SizedBox(height: AppSpacing.gutterSm),
                        _buildActionRow(palette, hasText: hasText),
                        const SizedBox(height: AppSpacing.gutterLg),
                        if (!hasText)
                          _buildEmptyPrompt(palette)
                        else ...[
                          _buildTokensCard(palette),
                          if (hasWordTokens && !_lookupFailed) ...[
                            const SizedBox(height: AppSpacing.gutterMd),
                            _buildLegendRow(palette),
                          ],
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, AppPalette palette) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.gutterSm,
        vertical: AppSpacing.gutterXs,
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back',
            icon: const Icon(Icons.arrow_back),
            color: palette.onSurface,
            onPressed: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: Text(
              'Read a Phrase',
              style: AppTypography.headlineSm.copyWith(
                color: palette.onSurface,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputCard(AppPalette palette) {
    return Container(
      decoration: BoxDecoration(
        color: palette.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(
          color: palette.outlineVariant,
          width: 2,
        ),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.gutterLg,
        vertical: AppSpacing.gutterMd,
      ),
      child: TextField(
        key: const Key('phrase_input'),
        controller: _controller,
        minLines: 2,
        maxLines: 5,
        textInputAction: TextInputAction.newline,
        style: AppTypography.bodyLg.copyWith(
          color: palette.onSurface,
        ),
        decoration: InputDecoration(
          hintText: 'Paste or type a sentence...',
          hintStyle: AppTypography.bodyLg.copyWith(
            color: palette.onSurfaceVariant,
          ),
          border: InputBorder.none,
          isDense: true,
          contentPadding: EdgeInsets.zero,
        ),
      ),
    );
  }

  Widget _buildActionRow(AppPalette palette, {required bool hasText}) {
    return Row(
      children: [
        OutlinedButton.icon(
          key: const Key('phrase_sample_button'),
          onPressed: _applySamplePhrase,
          icon: Icon(
            Icons.auto_awesome_outlined,
            size: 18,
            color: palette.cobalt,
          ),
          label: Text(
            'Try a sample',
            style: AppTypography.labelLg.copyWith(
              color: palette.cobalt,
            ),
          ),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(48, 48),
            side: BorderSide(color: palette.cobalt, width: 1.5),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.gutterLg,
            ),
          ),
        ),
        const Spacer(),
        if (hasText)
          TextButton.icon(
            key: const Key('phrase_clear_button'),
            onPressed: _clearPhrase,
            icon: Icon(
              Icons.close,
              size: 18,
              color: palette.onSurfaceVariant,
            ),
            label: Text(
              'Clear',
              style: AppTypography.labelLg.copyWith(
                color: palette.onSurfaceVariant,
              ),
            ),
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.gutterMd,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildEmptyPrompt(AppPalette palette) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.gutterXl),
      decoration: BoxDecoration(
        color: palette.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(
          color: palette.outlineVariant,
          width: 1.5,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.touch_app_outlined,
            size: 32,
            color: palette.cobalt,
          ),
          const SizedBox(height: AppSpacing.gutterSm),
          Text(
            'Tap any highlighted word below to see its sounds.',
            style: AppTypography.bodyMd.copyWith(
              color: palette.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildTokensCard(AppPalette palette) {
    return Container(
      key: const Key('phrase_tokens_view'),
      padding: const EdgeInsets.all(AppSpacing.gutterLg),
      decoration: BoxDecoration(
        color: palette.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(
          color: palette.outlineVariant,
          width: 2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_isLookingUp) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
              child: LinearProgressIndicator(
                minHeight: 3,
                color: palette.cobalt,
                backgroundColor: palette.surfaceContainer,
              ),
            ),
            const SizedBox(height: AppSpacing.gutterMd),
          ],
          if (_lookupFailed)
            Text(
              'Could not look up words right now. Please try again.',
              key: const Key('phrase_error_text'),
              style: AppTypography.bodyMd.copyWith(
                color: palette.error,
              ),
            )
          else
            Wrap(
              spacing: AppSpacing.gutterSm,
              runSpacing: AppSpacing.gutterSm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: _buildTokenWidgets(palette),
            ),
        ],
      ),
    );
  }

  List<Widget> _buildTokenWidgets(AppPalette palette) {
    final widgets = <Widget>[];
    var i = 0;

    while (i < _tokens.length) {
      final token = _tokens[i];
      if (!token.isWord) {
        for (final piece in _splitNonWhitespace(token.raw)) {
          widgets.add(_buildNonWordText(piece, palette));
        }
        i++;
        continue;
      }

      final wordWidget = _buildWordToken(token, i, palette);
      String? attachedPunctuation;
      final trailingPieces = <String>[];

      if (i + 1 < _tokens.length && !_tokens[i + 1].isWord) {
        final nextRaw = _tokens[i + 1].raw;
        final parts = _splitLeadingPunctuation(nextRaw);
        attachedPunctuation = parts.attached;
        trailingPieces.addAll(parts.remainder);
        i++;
      }

      if (attachedPunctuation != null) {
        widgets.add(
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              wordWidget,
              _buildNonWordText(attachedPunctuation, palette),
            ],
          ),
        );
      } else {
        widgets.add(wordWidget);
      }

      for (final piece in trailingPieces) {
        widgets.add(_buildNonWordText(piece, palette));
      }

      i++;
    }

    return widgets;
  }

  List<String> _splitNonWhitespace(String raw) {
    return raw
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
  }

  ({String? attached, List<String> remainder}) _splitLeadingPunctuation(
    String raw,
  ) {
    if (raw.isEmpty || RegExp(r'^\s').hasMatch(raw)) {
      return (attached: null, remainder: _splitNonWhitespace(raw));
    }

    final match = RegExp(r'^\S+').firstMatch(raw);
    if (match == null) {
      return (attached: null, remainder: const []);
    }

    final attached = match.group(0)!;
    final rest = raw.substring(match.end);
    return (attached: attached, remainder: _splitNonWhitespace(rest));
  }

  Widget _buildNonWordText(String text, AppPalette palette) {
    return Text(
      text,
      style: AppTypography.bodyLg.copyWith(
        color: palette.onSurfaceVariant,
      ),
    );
  }

  Widget _buildWordToken(PhraseToken token, int index, AppPalette palette) {
    final lookupWord = token.lookupWord!;
    final entries = _entriesByWord[lookupWord];

    if (entries == null || entries.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.gutterXs,
          vertical: AppSpacing.gutterSm,
        ),
        child: Text(
          token.raw,
          style: AppTypography.bodyLg.copyWith(
            color: palette.onSurfaceVariant,
          ),
        ),
      );
    }

    final isTricky = _hasTrickyChunk(entries);
    final backgroundColor =
        isTricky ? palette.coralTint : palette.surfaceContainerLowest;
    final borderColor = isTricky ? palette.coral : palette.cobalt;

    return Semantics(
      button: true,
      label: 'Inspect ${token.raw}',
      excludeSemantics: true,
      child: Material(
        color: backgroundColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          side: BorderSide(
            color: borderColor,
            width: 1.5,
          ),
        ),
        child: InkWell(
          key: ValueKey('phrase_word_${lookupWord}_$index'),
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          onTap: () => _openWord(lookupWord),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: 48,
              minHeight: 48,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.gutterMd,
                vertical: AppSpacing.gutterSm,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    token.raw,
                    style: AppTypography.labelLg.copyWith(
                      color: palette.onSurface,
                    ),
                  ),
                  if (isTricky) ...[
                    const SizedBox(width: AppSpacing.gutterXs + 2),
                    Container(
                      key: ValueKey('phrase_tricky_dot_${lookupWord}_$index'),
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: palette.coral,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLegendRow(AppPalette palette) {
    return Wrap(
      key: const Key('phrase_legend_row'),
      spacing: AppSpacing.gutterLg,
      runSpacing: AppSpacing.gutterSm,
      children: [
        _buildLegendItem(
          label: 'Tap to inspect',
          backgroundColor: palette.surfaceContainerLowest,
          borderColor: palette.cobalt,
          showDot: false,
          palette: palette,
        ),
        _buildLegendItem(
          label: 'Tricky sounds',
          backgroundColor: palette.coralTint,
          borderColor: palette.coral,
          showDot: true,
          palette: palette,
        ),
      ],
    );
  }

  Widget _buildLegendItem({
    required String label,
    required Color backgroundColor,
    required Color borderColor,
    required bool showDot,
    required AppPalette palette,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 18,
          height: 14,
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: borderColor, width: 1.5),
          ),
          alignment: Alignment.center,
          child: showDot
              ? Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    color: palette.coral,
                    shape: BoxShape.circle,
                  ),
                )
              : null,
        ),
        const SizedBox(width: AppSpacing.gutterXs + 2),
        Text(
          label,
          style: AppTypography.labelSm.copyWith(
            color: palette.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
