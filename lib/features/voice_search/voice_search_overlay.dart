import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/asr/offline_asr_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/keycap_button.dart';
import '../../data/models/word_entry.dart';
import '../../data/repositories/words_repository.dart';
import '../word_breakdown/widgets/phonics_tile.dart';

/// Opens the Voice Search modal bottom-sheet overlay (`docs/design/voice_search_homophones`).
///
/// Returns the selected word headword when resolved or picked, or `null` if
/// dismissed.
Future<String?> showVoiceSearchOverlay(BuildContext context) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: AppColors.lightOnSurface.withValues(alpha: 0.40),
    builder: (ctx) => const VoiceSearchOverlay(),
  );
}

/// Candidate card data shown in the "Did you mean?" section (either homophones
/// sharing `fullIpa` or prefix suggestions).
class _VoiceCandidate {
  const _VoiceCandidate({
    required this.word,
    required this.displayText,
    required this.subtitle,
    required this.isTricky,
  });

  final String word;
  final String displayText;
  final String subtitle;
  final bool isTricky;
}

/// Voice Search Overlay wired to [OfflineAsrService].
///
/// - Shows live partial transcripts while listening.
/// - Supports endpoint auto-stop and manual stop button.
/// - Handles denied and permanently-denied microphone permission states
///   gracefully with retry / open-settings controls.
/// - Resolves the spoken word against `WordsRepository`:
///   - When multiple homophones share the exact `fullIpa` (e.g. `night` /
///     `knight`), shows the 2-column "Did you mean?" homophone picker matching
///     `docs/design/voice_search_homophones/code.html`.
///   - When a single exact match is found with no homophones, navigates
///     directly to the resolved word.
///   - When no exact match exists, displays prefix suggestions to pick from.
class VoiceSearchOverlay extends ConsumerStatefulWidget {
  const VoiceSearchOverlay({
    super.key,
    this.onWordResolved,
  });

  /// Optional callback invoked when a word is chosen; defaults to
  /// `Navigator.of(context).pop(word)`.
  final ValueChanged<String>? onWordResolved;

  @override
  ConsumerState<VoiceSearchOverlay> createState() => _VoiceSearchOverlayState();
}

class _VoiceSearchOverlayState extends ConsumerState<VoiceSearchOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  StreamSubscription<String>? _finalSubscription;
  OfflineAsrService? _asrService;

  List<_VoiceCandidate> _candidates = const [];
  bool _isResolving = false;
  String? _noMatchQuery;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _attachAndStartListening();
    });
  }

  @override
  void dispose() {
    _finalSubscription?.cancel();
    _asrService?.stopListening();
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _attachAndStartListening() async {
    try {
      final service = await ref.read(offlineAsrServiceProvider.future);
      if (!mounted) return;
      _asrService = service;
      _finalSubscription?.cancel();
      _finalSubscription = service.finalTranscripts.listen(_onFinalTranscript);
      setState(() {
        _candidates = const [];
        _noMatchQuery = null;
      });
      await service.startListening();
    } catch (_) {
      // Service initialization error is surfaced by AsyncValue builder.
    }
  }

  Future<void> _toggleListening() async {
    final service = _asrService;
    if (service == null) return;
    if (service.sessionState.value.isListening) {
      await service.stopListening();
    } else {
      setState(() {
        _candidates = const [];
        _noMatchQuery = null;
      });
      await service.startListening();
    }
  }

  void _selectWord(String word) {
    final callback = widget.onWordResolved;
    if (callback != null) {
      callback(word);
    } else {
      Navigator.of(context).pop(word);
    }
  }

  Future<void> _onFinalTranscript(String rawTranscript) async {
    final service = _asrService;
    if (service == null || !mounted) return;

    setState(() {
      _isResolving = true;
      _candidates = const [];
      _noMatchQuery = null;
    });

    final resolution = await service.resolver.resolve(rawTranscript);
    if (!mounted) return;

    if (resolution.normalizedTranscript.isEmpty) {
      setState(() => _isResolving = false);
      return;
    }

    final repository = await ref.read(wordsRepositoryProvider.future);
    if (!mounted) return;

    if (resolution.hasExactMatch) {
      final exactPrimary = resolution.exactMatches.first;
      final homophoneEntries =
          await repository.getHomophonesByIpa(exactPrimary.fullIpa);
      if (!mounted) return;

      // Deduplicate by headword while preserving order (exact word first).
      final byWord = <String, WordEntry>{
        exactPrimary.word: exactPrimary,
      };
      for (final entry in homophoneEntries) {
        byWord.putIfAbsent(entry.word, () => entry);
      }

      if (byWord.length == 1) {
        setState(() => _isResolving = false);
        _selectWord(exactPrimary.word);
        return;
      }

      final candidates = byWord.values.map(_candidateFromEntry).toList();
      setState(() {
        _isResolving = false;
        _candidates = candidates;
      });
      return;
    }

    if (resolution.prefixSuggestions.isNotEmpty) {
      if (resolution.prefixSuggestions.length == 1) {
        setState(() => _isResolving = false);
        _selectWord(resolution.prefixSuggestions.first);
        return;
      }

      final candidates = <_VoiceCandidate>[];
      for (final suggestion in resolution.prefixSuggestions.take(4)) {
        final entries = await repository.getWord(suggestion);
        if (entries.isNotEmpty) {
          candidates.add(_candidateFromEntry(entries.first));
        }
      }
      if (!mounted) return;
      setState(() {
        _isResolving = false;
        _candidates = candidates;
      });
      return;
    }

    setState(() {
      _isResolving = false;
      _noMatchQuery = resolution.normalizedTranscript;
    });
  }

  _VoiceCandidate _candidateFromEntry(WordEntry entry) {
    final displayText = entry.chunks.isEmpty
        ? entry.word
        : entry.chunks.map((c) => c.display).join();
    final isTricky = entry.chunks.any((c) => c.isTricky);
    return _VoiceCandidate(
      word: entry.word,
      displayText: displayText,
      subtitle: entry.simpleMeaning,
      isTricky: isTricky,
    );
  }

  @override
  Widget build(BuildContext context) {
    final asrAsync = ref.watch(offlineAsrServiceProvider);

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.lightSurfaceContainerLowest,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusXl),
        ),
        border: Border(
          top: BorderSide(color: AppColors.lightOutlineVariant, width: 2),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.pageMargin,
        AppSpacing.gutterMd,
        AppSpacing.pageMargin,
        AppSpacing.section,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Sheet Handle & Close button
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const SizedBox(width: 40),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.lightOutlineVariant,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                  ),
                ),
                KeycapButton(
                  key: const Key('close_voice_search_btn'),
                  semanticLabel: 'Close voice search',
                  variant: KeycapVariant.neutral,
                  width: 40,
                  height: 40,
                  onTap: () => Navigator.of(context).pop(),
                  child: const Icon(
                    Icons.close,
                    size: 18,
                    color: AppColors.lightOnSurface,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.gutterXl),
            asrAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.section),
                child: Center(
                  child: CircularProgressIndicator(
                    color: AppColors.cobaltElectric,
                  ),
                ),
              ),
              error: (err, _) => _buildErrorView(
                'Offline voice search could not be loaded.',
              ),
              data: (service) {
                _asrService ??= service;
                return ValueListenableBuilder<AsrSessionState>(
                  valueListenable: service.sessionState,
                  builder: (context, session, _) {
                    if (session.permission ==
                            MicrophonePermissionState.denied ||
                        session.permission ==
                            MicrophonePermissionState.permanentlyDenied) {
                      return _buildPermissionDeniedView(session.permission);
                    }
                    return _buildListeningView(session);
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPermissionDeniedView(MicrophonePermissionState permission) {
    final isPermanent =
        permission == MicrophonePermissionState.permanentlyDenied;
    return Column(
      key: const Key('mic_permission_denied_view'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: AppColors.coralTint,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.coralBright, width: 2),
          ),
          child: const Icon(
            Icons.mic_off,
            color: AppColors.lightSecondary,
            size: 28,
          ),
        ),
        const SizedBox(height: AppSpacing.gutterMd),
        Text(
          isPermanent
              ? 'Microphone access is turned off'
              : 'Microphone permission needed',
          style: AppTypography.titleLg,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.gutterXs),
        Text(
          isPermanent
              ? 'Enable microphone permission in Android Settings to look up words by voice.'
              : 'Allow microphone access so KeyRead can hear the word you say offline.',
          style: AppTypography.bodyMd.copyWith(
            color: AppColors.lightOnSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.gutterLg),
        KeycapButton(
          key: const Key('permission_action_button'),
          variant: KeycapVariant.cobalt,
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutterXl),
          onTap: () async {
            if (isPermanent) {
              await openAppSettings();
            } else {
              await _attachAndStartListening();
            }
          },
          child: Text(
            isPermanent ? 'Open Settings' : 'Allow Microphone',
            style: AppTypography.labelLg.copyWith(
              color: AppColors.lightOnPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildErrorView(String message) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          message,
          style: AppTypography.bodyMd.copyWith(color: AppColors.lightError),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildListeningView(AsrSessionState session) {
    final transcript = session.partialText.trim();
    final String statusHeading;
    if (session.errorMessage != null) {
      statusHeading = session.errorMessage!;
    } else if (session.isListening) {
      statusHeading = 'LISTENING...';
    } else if (_isResolving) {
      statusHeading = 'LOOKING UP...';
    } else {
      statusHeading = 'TAP MIC TO SPEAK AGAIN';
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Pulsing Electric-Blue Microphone + Live Recognized Text
        SizedBox(
          width: 96,
          height: 96,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (session.isListening)
                AnimatedBuilder(
                  animation: _pulseController,
                  builder: (context, _) {
                    final scale = 1.0 + (_pulseController.value * 0.18);
                    final opacity = 0.35 - (_pulseController.value * 0.20);
                    return Transform.scale(
                      scale: scale,
                      child: Container(
                        width: 96,
                        height: 96,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.cobaltElectric.withValues(
                            alpha: opacity,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              Container(
                width: 80,
                height: 80,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.lightPrimaryContainer,
                ),
              ),
              KeycapButton(
                key: const Key('sheet_mic_btn'),
                semanticLabel: session.isListening
                    ? 'Stop listening'
                    : 'Start listening',
                variant: KeycapVariant.cobalt,
                width: 64,
                height: 64,
                onTap: _toggleListening,
                child: Icon(
                  session.isListening ? Icons.mic : Icons.mic_none,
                  color: AppColors.lightOnPrimary,
                  size: 28,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.gutterMd),
        Text(
          statusHeading,
          key: const Key('voice_sheet_heading'),
          style: AppTypography.labelSm.copyWith(
            color: session.errorMessage != null
                ? AppColors.lightError
                : AppColors.cobaltElectric,
            letterSpacing: 0.8,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.gutterXs),
        Text(
          transcript.isEmpty ? 'Say a word...' : '“$transcript”',
          key: const Key('voice_partial_transcript'),
          style: AppTypography.displayLgMobile.copyWith(
            color: transcript.isEmpty
                ? AppColors.lightOnSurfaceVariant
                : AppColors.lightOnSurface,
          ),
          textAlign: TextAlign.center,
        ),
        if (session.isListening) ...[
          const SizedBox(height: AppSpacing.gutterMd),
          KeycapButton(
            key: const Key('voice_stop_button'),
            variant: KeycapVariant.neutral,
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutterLg),
            onTap: () => _asrService?.stopListening(),
            child: Text(
              'Done speaking',
              style: AppTypography.labelSm.copyWith(
                color: AppColors.lightOnSurface,
              ),
            ),
          ),
        ],
        if (_candidates.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.gutterXl),
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.gutterXs,
              ),
              child: Text(
                'DID YOU MEAN?',
                style: AppTypography.labelSm.copyWith(letterSpacing: 0.8),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.gutterSm),
          _buildCandidatesGrid(),
        ],
        if (_noMatchQuery != null && _candidates.isEmpty) ...[
          const SizedBox(height: AppSpacing.gutterLg),
          Text(
            'No match found for “$_noMatchQuery”. Tap the mic to try again.',
            key: const Key('voice_no_match_text'),
            style: AppTypography.bodyMd.copyWith(
              color: AppColors.lightOnSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }

  Widget _buildCandidatesGrid() {
    final rows = <Widget>[];
    for (var i = 0; i < _candidates.length; i += 2) {
      final first = _candidates[i];
      final second = (i + 1 < _candidates.length) ? _candidates[i + 1] : null;
      if (i > 0) {
        rows.add(const SizedBox(height: AppSpacing.gutterMd));
      }
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _HomophoneCard(
                  candidate: first,
                  onTap: () => _selectWord(first.word),
                ),
              ),
              const SizedBox(width: AppSpacing.gutterMd),
              if (second != null)
                Expanded(
                  child: _HomophoneCard(
                    candidate: second,
                    onTap: () => _selectWord(second.word),
                  ),
                )
              else
                const Expanded(child: SizedBox()),
            ],
          ),
        ),
      );
    }
    return Column(
      key: const Key('homophone_picker_grid'),
      mainAxisSize: MainAxisSize.min,
      children: rows,
    );
  }
}

class _HomophoneCard extends StatefulWidget {
  const _HomophoneCard({
    required this.candidate,
    required this.onTap,
  });

  final _VoiceCandidate candidate;
  final VoidCallback onTap;

  @override
  State<_HomophoneCard> createState() => _HomophoneCardState();
}

class _HomophoneCardState extends State<_HomophoneCard> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final isTricky = widget.candidate.isTricky;
    final borderColor =
        isTricky ? AppColors.coralBright : AppColors.lightOutlineVariant;
    final lipColor = isTricky ? AppColors.coralLip : AppColors.keycapLip;
    final restShadow = isTricky ? 6.0 : 5.0;
    final translateY = _isPressed ? (isTricky ? 5.0 : 4.0) : 0.0;
    final shadowHeight = _isPressed ? 1.0 : restShadow;

    final segments = parseSilentLetterSegments(widget.candidate.displayText);

    return GestureDetector(
      key: ValueKey('candidate_${widget.candidate.word}'),
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      onTap: () {
        HapticFeedback.lightImpact();
        widget.onTap();
      },
      child: AnimatedContainer(
        duration: AppSpacing.keycapPressDuration,
        curve: AppSpacing.keycapPressCurve,
        transform: Matrix4.translationValues(0, translateY, 0),
        decoration: BoxDecoration(
          color: AppColors.lightSurfaceContainerLowest,
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          border: Border.all(color: borderColor, width: 2),
          boxShadow: [
            BoxShadow(
              color: lipColor,
              offset: Offset(0, shadowHeight),
              blurRadius: 0,
            ),
          ],
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.gutterLg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RichText(
                    text: TextSpan(
                      style: AppTypography.headlineSm,
                      children: [
                        for (final seg in segments)
                          TextSpan(
                            text: seg.text,
                            style: seg.isSilent
                                ? AppTypography.headlineSm.copyWith(
                                    color: AppColors.silentInk,
                                    decoration: TextDecoration.underline,
                                    decorationStyle: TextDecorationStyle.dotted,
                                    decorationColor: AppColors.silentInk,
                                    decorationThickness: 2.0,
                                  )
                                : AppTypography.headlineSm,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.gutterXs),
                  Text(
                    widget.candidate.subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodyMd.copyWith(
                      color: AppColors.lightOnSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (isTricky)
              Positioned(
                top: -10,
                right: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.gutterSm,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.coralBright,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                  ),
                  child: Text(
                    'Tricky',
                    style: AppTypography.labelSm.copyWith(
                      color: AppColors.lightOnSurface,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
