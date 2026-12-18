import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/keycap_button.dart';
import '../../../data/models/word_entry.dart';
import '../../word_breakdown/widgets/phonics_tile.dart';

/// Flashcard widget for a practice session.
///
/// Shows the word on the front face. Tapping reveals the phonics breakdown,
/// definition, and two rating buttons (Got it / Didn't get it).
class PracticeCard extends StatefulWidget {
  const PracticeCard({
    super.key,
    required this.entry,
    required this.onGotIt,
    required this.onDidntGetIt,
    this.onPlay,
  });

  final WordEntry entry;
  final VoidCallback onGotIt;
  final VoidCallback onDidntGetIt;
  final VoidCallback? onPlay;

  @override
  State<PracticeCard> createState() => _PracticeCardState();
}

class _PracticeCardState extends State<PracticeCard> {
  bool _revealed = false;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      child: _revealed ? _buildBack(palette) : _buildFront(palette),
    );
  }

  Widget _buildFront(AppPalette palette) {
    return Material(
      key: const ValueKey('practice_card_front'),
      color: palette.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        side: BorderSide(color: palette.cobalt, width: 2),
      ),
      child: InkWell(
        key: const Key('practice_card_tap'),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        onTap: () => setState(() => _revealed = true),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.gutterLg),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                widget.entry.word,
                style: AppTypography.headlineSm.copyWith(
                  color: palette.onSurface,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.gutterSm),
              Text(
                'Tap to reveal',
                style: AppTypography.labelSm.copyWith(
                  color: palette.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBack(AppPalette palette) {
    return Material(
      key: const ValueKey('practice_card_back'),
      color: palette.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        side: BorderSide(color: palette.cobalt, width: 2),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.gutterLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.entry.word,
                    style: AppTypography.headlineSm.copyWith(
                      color: palette.onSurface,
                    ),
                  ),
                ),
                if (widget.onPlay != null) ...[
                  const SizedBox(width: AppSpacing.gutterSm),
                  KeycapButton(
                    key: const Key('practice_play_button'),
                    variant: KeycapVariant.cobalt,
                    width: 44,
                    height: 44,
                    semanticLabel: 'Play ${widget.entry.word}',
                    onTap: widget.onPlay,
                    child: Icon(
                      Icons.volume_up,
                      color: palette.onPrimary,
                      size: 20,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.gutterSm),
            Wrap(
              spacing: AppSpacing.gutterSm,
              runSpacing: AppSpacing.gutterSm,
              children: [
                for (final chunk in widget.entry.chunks)
                  PhonicsTile(
                    chunk: chunk,
                    compact: true,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.gutterSm),
            Divider(
              color: palette.surfaceContainer,
              thickness: 1,
              height: 1,
            ),
            const SizedBox(height: AppSpacing.gutterSm),
            Text(
              widget.entry.simpleMeaning,
              style: AppTypography.bodyMd.copyWith(
                fontStyle: FontStyle.italic,
                color: palette.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.gutterLg),
            Row(
              children: [
                Expanded(
                  child: KeycapButton(
                    key: const Key('practice_got_it'),
                    variant: KeycapVariant.cobalt,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.gutterMd,
                      vertical: AppSpacing.gutterSm,
                    ),
                    semanticLabel: 'Got it',
                    onTap: widget.onGotIt,
                    child: Text(
                      '✓  Got it',
                      style: AppTypography.labelSm.copyWith(
                        color: palette.onPrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.gutterSm),
                Expanded(
                  child: KeycapButton(
                    key: const Key('practice_didnt_get_it'),
                    variant: KeycapVariant.neutral,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.gutterMd,
                      vertical: AppSpacing.gutterSm,
                    ),
                    semanticLabel: "Didn't get it",
                    onTap: widget.onDidntGetIt,
                    child: Text(
                      '✗  Didn\'t get it',
                      style: AppTypography.labelSm.copyWith(
                        color: palette.onSurface,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
