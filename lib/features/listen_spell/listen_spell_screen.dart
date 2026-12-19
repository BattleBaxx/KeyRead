import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/audio/piper_tts_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/keycap_button.dart';
import '../../data/database/user_database.dart';
import '../../data/models/word_entry.dart';
import '../../data/repositories/words_repository.dart';
import '../word_breakdown/widgets/phonics_tile.dart';
import 'listen_spell_session.dart';

const int _kSessionSize = 10;

/// Full-screen Listen & Spell audio quiz.
///
/// Plays a word at default `1.0x` speed (with optional `0.75x Slow` playback
/// and hint), hides its spelling while the user types and checks their answer,
/// then reveals phonics chunks, meaning, and records SRS mastery.
class ListenSpellScreen extends ConsumerStatefulWidget {
  const ListenSpellScreen({super.key});

  @override
  ConsumerState<ListenSpellScreen> createState() => _ListenSpellScreenState();
}

class _ListenSpellScreenState extends ConsumerState<ListenSpellScreen> {
  final TextEditingController _inputController = TextEditingController();
  final FocusNode _inputFocusNode = FocusNode();

  ListenSpellSession? _session;
  bool _loading = true;
  bool _loadError = false;
  bool _showHint = false;
  int _loadGeneration = 0;
  PiperTtsService? _ttsService;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadSession());
  }

  @override
  void dispose() {
    _loadGeneration++;
    _stopTts();
    _inputController.dispose();
    _inputFocusNode.dispose();
    super.dispose();
  }

  void _stopTts() {
    final tts = _ttsService;
    if (tts == null) return;
    unawaited(
      tts.stop().catchError((Object error) {
        debugPrint('ListenSpellScreen: failed to stop TTS: $error');
      }),
    );
  }

  Future<void> _speakWord(
    WordEntry entry, {
    bool slow = false,
    int? expectedGeneration,
  }) async {
    try {
      var tts = _ttsService;
      if (tts == null) {
        final loaded = await ref.read(piperTtsServiceProvider.future);
        _ttsService = loaded;
        tts = loaded;
      }
      if (!mounted) return;
      if (expectedGeneration != null && expectedGeneration != _loadGeneration) {
        return;
      }
      final session = _session;
      if (session == null ||
          session.isComplete ||
          session.current.id != entry.id) {
        return;
      }
      await tts.speakIpa(
        entry.fullIpa,
        slow: slow,
        activeId: 'listen_spell_${entry.id}',
      );
    } catch (error) {
      debugPrint('ListenSpellScreen: failed to speak "${entry.word}": $error');
    }
  }

  Future<void> _loadSession() async {
    final generation = ++_loadGeneration;
    try {
      final repo = await ref.read(wordsRepositoryProvider.future);
      var words = await repo.getRandomTrickyWords(_kSessionSize);
      if (words.isEmpty) {
        words = await repo.getRandomFilteredWords(_kSessionSize);
      }
      if (!mounted || generation != _loadGeneration) return;
      final session = words.isEmpty ? null : ListenSpellSession(words);
      setState(() {
        _session = session;
        _loadError = false;
        _loading = false;
        _showHint = false;
      });
      if (session != null && !session.isComplete) {
        unawaited(
          _speakWord(
            session.current,
            slow: false,
            expectedGeneration: generation,
          ),
        );
      }
    } catch (error) {
      debugPrint('ListenSpellScreen: failed to load session: $error');
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _session = null;
        _loadError = true;
        _loading = false;
      });
    }
  }

  Future<void> _recordResult(String word, {required bool gotIt}) async {
    try {
      final userDb = await ref.read(userDatabaseProvider.future);
      await userDb.recordPracticeResult(word, gotIt: gotIt);
    } catch (error) {
      debugPrint(
        'ListenSpellScreen: failed to record result for "$word": $error',
      );
    }
  }

  void _checkAnswer() {
    final session = _session;
    if (session == null || session.isComplete || session.hasSubmittedCurrent) {
      return;
    }
    final input = _inputController.text;
    if (input.trim().isEmpty) return;

    final word = session.current.word;
    final isCorrect = session.submitAnswer(input);
    _inputFocusNode.unfocus();
    setState(() {});
    unawaited(_recordResult(word, gotIt: isCorrect));
  }

  void _toggleHint() {
    final session = _session;
    if (session == null || session.isComplete) return;
    setState(() => _showHint = true);
  }

  void _nextCard() {
    final session = _session;
    if (session == null || session.isComplete || !session.hasSubmittedCurrent) {
      return;
    }
    _stopTts();
    _inputController.clear();
    final generation = ++_loadGeneration;
    setState(() {
      session.next();
      _showHint = false;
    });
    if (!session.isComplete) {
      unawaited(
        _speakWord(
          session.current,
          slow: false,
          expectedGeneration: generation,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      backgroundColor: palette.surface,
      appBar: AppBar(
        backgroundColor: palette.surface,
        elevation: 0,
        title: Text(
          'Listen & Spell',
          style: AppTypography.titleMd.copyWith(color: palette.onSurface),
        ),
        leading: IconButton(
          tooltip: 'Back',
          icon: Icon(Icons.arrow_back, color: palette.onSurface),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 448),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.pageMargin,
                vertical: AppSpacing.gutterMd,
              ),
              child: _buildBody(palette),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(AppPalette palette) {
    if (_loading) {
      return Center(
        child: CircularProgressIndicator(color: palette.cobalt),
      );
    }

    final session = _session;
    if (session == null) {
      return _buildErrorOrEmpty(palette, isError: _loadError);
    }

    if (session.isComplete) {
      return _buildSummary(palette, session);
    }

    return _buildQuiz(palette, session);
  }

  Widget _buildQuiz(AppPalette palette, ListenSpellSession session) {
    final entry = session.current;
    final submitted = session.hasSubmittedCurrent;
    final isCorrect = session.lastAnswerCorrect ?? false;
    final isLastCard = session.cardNumber == session.totalCards;
    final progressValue =
        (session.cardNumber - (submitted ? 0 : 1)) / session.totalCards;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              '${session.cardNumber} / ${session.totalCards}',
              style: AppTypography.labelSm.copyWith(
                color: palette.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: AppSpacing.gutterSm),
            Expanded(
              child: LinearProgressIndicator(
                value: progressValue,
                backgroundColor: palette.surfaceContainer,
                color: palette.cobalt,
                minHeight: 4,
                borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.gutterLg),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildAudioCard(palette, entry),
                if (_showHint) ...[
                  const SizedBox(height: AppSpacing.gutterMd),
                  _buildHintStrip(palette, session.hintForCurrent()),
                ],
                const SizedBox(height: AppSpacing.gutterLg),
                _buildInputRow(palette, submitted: submitted),
                if (submitted) ...[
                  const SizedBox(height: AppSpacing.gutterLg),
                  _buildFeedbackBanner(
                    palette,
                    entry: entry,
                    isCorrect: isCorrect,
                  ),
                  const SizedBox(height: AppSpacing.gutterMd),
                  _buildRevealCard(palette, entry),
                  const SizedBox(height: AppSpacing.gutterLg),
                  KeycapButton(
                    key: const Key('listen_spell_next'),
                    variant: KeycapVariant.cobalt,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.gutterLg,
                      vertical: AppSpacing.gutterMd,
                    ),
                    semanticLabel: isLastCard ? 'See Results' : 'Next',
                    onTap: _nextCard,
                    child: Text(
                      isLastCard ? 'See Results' : 'Next',
                      style: AppTypography.labelLg.copyWith(
                        color: palette.onPrimary,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.gutterLg),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAudioCard(AppPalette palette, WordEntry entry) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.gutterLg),
      decoration: BoxDecoration(
        color: palette.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: palette.outlineVariant, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Hear the word and type its spelling',
            style: AppTypography.bodyMd.copyWith(
              color: palette.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.gutterMd),
          KeycapButton(
            key: const Key('listen_spell_play'),
            variant: KeycapVariant.cobalt,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.gutterLg,
              vertical: AppSpacing.gutterMd,
            ),
            semanticLabel: 'Listen',
            onTap: () => unawaited(_speakWord(entry, slow: false)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.volume_up_rounded, color: palette.onPrimary),
                const SizedBox(width: AppSpacing.gutterSm),
                Text(
                  'Listen',
                  style: AppTypography.labelLg.copyWith(
                    color: palette.onPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.gutterMd),
          Row(
            children: [
              Expanded(
                child: KeycapButton(
                  key: const Key('listen_spell_play_slow'),
                  variant: KeycapVariant.neutral,
                  height: 48,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.gutterSm,
                  ),
                  semanticLabel: '0.75x Slow',
                  onTap: () => unawaited(_speakWord(entry, slow: true)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.slow_motion_video_rounded,
                        color: palette.onSurface,
                        size: 18,
                      ),
                      const SizedBox(width: AppSpacing.gutterXs),
                      Flexible(
                        child: Text(
                          '0.75x Slow',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelSm.copyWith(
                            color: palette.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.gutterSm),
              Expanded(
                child: KeycapButton(
                  key: const Key('listen_spell_hint'),
                  variant: KeycapVariant.neutral,
                  height: 48,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.gutterSm,
                  ),
                  semanticLabel: 'Hint',
                  onTap: _toggleHint,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.lightbulb_outline_rounded,
                        color: palette.onSurface,
                        size: 18,
                      ),
                      const SizedBox(width: AppSpacing.gutterXs),
                      Flexible(
                        child: Text(
                          'Hint',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelSm.copyWith(
                            color: palette.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHintStrip(AppPalette palette, String hintText) {
    return Container(
      key: const Key('listen_spell_hint_text'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.gutterMd,
        vertical: AppSpacing.gutterSm,
      ),
      decoration: BoxDecoration(
        color: palette.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppSpacing.radiusDefault),
        border: Border.all(color: palette.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(
            Icons.lightbulb_rounded,
            size: 18,
            color: palette.cobalt,
          ),
          const SizedBox(width: AppSpacing.gutterSm),
          Expanded(
            child: Text(
              hintText,
              style: AppTypography.bodyMd.copyWith(
                color: palette.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputRow(AppPalette palette, {required bool submitted}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: TextField(
            key: const Key('listen_spell_input'),
            controller: _inputController,
            focusNode: _inputFocusNode,
            enabled: !submitted,
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _checkAnswer(),
            style: AppTypography.bodyLg.copyWith(color: palette.onSurface),
            decoration: InputDecoration(
              hintText: 'Type the spelling...',
              hintStyle: AppTypography.bodyLg.copyWith(
                color: palette.onSurfaceVariant,
              ),
              filled: true,
              fillColor: submitted
                  ? palette.surfaceContainerLow
                  : palette.surfaceContainerLowest,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.gutterMd,
                vertical: AppSpacing.gutterMd,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusDefault),
                borderSide: BorderSide(color: palette.outlineVariant, width: 2),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusDefault),
                borderSide: BorderSide(color: palette.outlineVariant, width: 2),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusDefault),
                borderSide: BorderSide(color: palette.cobalt, width: 2),
              ),
              disabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusDefault),
                borderSide: BorderSide(color: palette.outlineVariant, width: 1),
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.gutterSm),
        KeycapButton(
          key: const Key('listen_spell_check'),
          variant: submitted ? KeycapVariant.neutral : KeycapVariant.emerald,
          height: 56,
          borderRadius: AppSpacing.radiusDefault,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gutterLg,
          ),
          backgroundColor: submitted ? palette.surfaceContainer : null,
          borderColor: submitted ? palette.outlineVariant : null,
          lipColor: submitted ? palette.outlineVariant : null,
          semanticLabel: 'Check',
          onTap: submitted ? null : _checkAnswer,
          child: Text(
            'Check',
            style: AppTypography.labelLg.copyWith(
              color: submitted ? palette.onSurfaceVariant : palette.onTertiary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFeedbackBanner(
    AppPalette palette, {
    required WordEntry entry,
    required bool isCorrect,
  }) {
    final bgColor = isCorrect ? palette.emeraldTint : palette.coralTint;
    final accentColor = isCorrect ? palette.emerald : palette.coral;
    final textColor =
        isCorrect ? palette.onSurface : palette.onSecondaryContainer;
    final message = isCorrect ? 'Correct!' : 'Correct spelling: ${entry.word}';

    return Container(
      key: const Key('listen_spell_feedback'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.gutterMd,
        vertical: AppSpacing.gutterMd,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(AppSpacing.radiusDefault),
        border: Border.all(color: accentColor, width: 2),
      ),
      child: Row(
        children: [
          Icon(
            isCorrect ? Icons.check_circle_rounded : Icons.cancel_rounded,
            color: accentColor,
          ),
          const SizedBox(width: AppSpacing.gutterSm),
          Expanded(
            child: Text(
              message,
              style: AppTypography.titleMd.copyWith(color: textColor),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRevealCard(AppPalette palette, WordEntry entry) {
    final compact = entry.chunks.length >= 5;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.gutterMd),
      decoration: BoxDecoration(
        color: palette.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: palette.outlineVariant, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (entry.chunks.isNotEmpty) ...[
            Wrap(
              alignment: WrapAlignment.center,
              spacing: AppSpacing.gutterSm,
              runSpacing: AppSpacing.gutterSm,
              children: [
                for (final chunk in entry.chunks)
                  PhonicsTile(
                    chunk: chunk,
                    compact: compact,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.gutterMd),
          ],
          Text(
            entry.simpleMeaning,
            style: AppTypography.bodyMd.copyWith(
              color: palette.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildSummary(AppPalette palette, ListenSpellSession session) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${session.correctCount} / ${session.totalCards}',
          style: AppTypography.headlineSm.copyWith(
            color: palette.onSurface,
            fontWeight: FontWeight.w800,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.gutterXs),
        Text(
          'words spelled correctly',
          style: AppTypography.bodyMd.copyWith(
            color: palette.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.gutterLg),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.gutterSm,
          runSpacing: AppSpacing.gutterSm,
          children: [
            for (final correct in session.results)
              Icon(
                correct ? Icons.check_circle : Icons.cancel,
                color: correct ? palette.emerald : palette.coral,
                size: 28,
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.section),
        KeycapButton(
          key: const Key('listen_spell_done'),
          variant: KeycapVariant.cobalt,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gutterLg,
            vertical: AppSpacing.gutterMd,
          ),
          semanticLabel: 'Done',
          onTap: () => Navigator.of(context).pop(),
          child: Text(
            'Done',
            style: AppTypography.labelLg.copyWith(
              color: palette.onPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildErrorOrEmpty(AppPalette palette, {required bool isError}) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          isError
              ? 'Could not load quiz words'
              : 'No words available',
          style: AppTypography.titleMd.copyWith(
            color: palette.onSurface,
          ),
          textAlign: TextAlign.center,
        ),
        if (isError) ...[
          const SizedBox(height: AppSpacing.gutterSm),
          Text(
            'Please try again later.',
            style: AppTypography.bodyMd.copyWith(
              color: palette.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
        const SizedBox(height: AppSpacing.gutterLg),
        KeycapButton(
          key: const Key('listen_spell_done'),
          variant: KeycapVariant.cobalt,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gutterLg,
            vertical: AppSpacing.gutterMd,
          ),
          semanticLabel: 'Done',
          onTap: () => Navigator.of(context).pop(),
          child: Text(
            'Done',
            style: AppTypography.labelLg.copyWith(
              color: palette.onPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
