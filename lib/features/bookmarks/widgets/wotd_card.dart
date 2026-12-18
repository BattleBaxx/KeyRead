import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/keycap_button.dart';
import '../../../data/models/word_entry.dart';
import '../../word_breakdown/widgets/phonics_tile.dart';

/// Home-screen card showing the Word of the Day.
///
/// Tapping anywhere on the card (except the play button) calls [onTap].
/// Tapping the play button calls [onPlay] without navigating — the
/// [KeycapButton]'s inner [GestureDetector] absorbs the pointer event before
/// the outer [InkWell] can claim it.
class WotdCard extends StatelessWidget {
  const WotdCard({
    super.key,
    required this.entry,
    required this.onTap,
    required this.onPlay,
  });

  final WordEntry entry;
  final VoidCallback onTap;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: palette.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        side: BorderSide(color: palette.cobalt, width: 2),
      ),
      child: InkWell(
        key: const Key('wotd_card'),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.gutterLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Label
              Text(
                '✦ WORD OF THE DAY',
                style: AppTypography.labelSm.copyWith(
                  color: palette.cobalt,
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: AppSpacing.gutterXs),
              // Word title
              Text(
                entry.word,
                style: AppTypography.headlineSm.copyWith(
                  color: palette.onSurface,
                ),
              ),
              const SizedBox(height: AppSpacing.gutterSm),
              // Read-only phonics tiles
              Wrap(
                spacing: AppSpacing.gutterSm,
                runSpacing: AppSpacing.gutterSm,
                children: [
                  for (final chunk in entry.chunks)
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
              // Definition + play button
              Row(
                children: [
                  Expanded(
                    child: Text(
                      entry.simpleMeaning,
                      style: AppTypography.bodyMd.copyWith(
                        color: palette.onSurfaceVariant,
                        fontStyle: FontStyle.italic,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.gutterSm),
                  KeycapButton(
                    key: const Key('wotd_play_button'),
                    variant: KeycapVariant.cobalt,
                    width: 40,
                    height: 40,
                    semanticLabel: 'Play ${entry.word}',
                    onTap: onPlay,
                    child: Icon(
                      Icons.volume_up,
                      color: palette.onPrimary,
                      size: 20,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
