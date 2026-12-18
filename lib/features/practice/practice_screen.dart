import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/keycap_button.dart';
import '../../data/repositories/words_repository.dart';
import 'practice_session.dart';
import 'widgets/practice_card.dart';

const int _kSessionSize = 10;

/// Full-screen flashcard practice session.
///
/// Loads [_kSessionSize] random words, renders a [PracticeCard] per word,
/// and shows a score summary when the session is complete.
class PracticeScreen extends ConsumerStatefulWidget {
  const PracticeScreen({super.key});

  @override
  ConsumerState<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends ConsumerState<PracticeScreen> {
  PracticeSession? _session;
  bool _loading = true;
  bool _loadError = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadSession());
  }

  Future<void> _loadSession() async {
    try {
      final repo = await ref.read(wordsRepositoryProvider.future);
      final words = await repo.getRandomFilteredWords(_kSessionSize);
      if (mounted) {
        setState(() {
          _session = words.isEmpty ? null : PracticeSession(words);
          _loading = false;
        });
      }
    } catch (error) {
      debugPrint('PracticeScreen: failed to load session: $error');
      if (mounted) {
        setState(() {
          _session = null;
          _loadError = true;
          _loading = false;
        });
      }
    }
  }

  void _advance(bool gotIt) {
    final session = _session;
    if (session == null) return;
    setState(() => session.advance(gotIt));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.lightSurface,
      appBar: AppBar(
        backgroundColor: AppColors.lightSurface,
        elevation: 0,
        title: Text('Practice', style: AppTypography.titleMd),
        leading: IconButton(
          icon: const Icon(Icons.close, color: AppColors.lightOnSurface),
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
                vertical: AppSpacing.gutterXl,
              ),
              child: _buildBody(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.cobaltElectric),
      );
    }

    final session = _session;
    if (session == null) {
      return _buildError(isError: _loadError);
    }

    if (session.isComplete) {
      return _buildSummary(session);
    }

    return _buildPracticing(session);
  }

  Widget _buildPracticing(PracticeSession session) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              '${session.cardNumber} / ${session.totalCards}',
              style: AppTypography.labelSm.copyWith(
                color: AppColors.lightOnSurfaceVariant,
              ),
            ),
            const SizedBox(width: AppSpacing.gutterSm),
            Expanded(
              child: LinearProgressIndicator(
                value: (session.cardNumber - 1) / session.totalCards,
                backgroundColor: AppColors.lightSurfaceContainer,
                color: AppColors.cobaltElectric,
                minHeight: 4,
                borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.gutterLg),
        Expanded(
          child: PracticeCard(
            key: ValueKey(session.cardNumber),
            entry: session.current,
            onGotIt: () => _advance(true),
            onDidntGetIt: () => _advance(false),
          ),
        ),
      ],
    );
  }

  Widget _buildSummary(PracticeSession session) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${session.gotItCount} / ${session.totalCards}',
          style: AppTypography.headlineSm.copyWith(
            fontWeight: FontWeight.w800,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.gutterXs),
        Text(
          'words you got right',
          style: AppTypography.bodyMd.copyWith(
            color: AppColors.lightOnSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.gutterLg),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.gutterSm,
          runSpacing: AppSpacing.gutterSm,
          children: [
            for (final gotIt in session.results)
              Icon(
                gotIt ? Icons.check_circle : Icons.cancel,
                color: gotIt
                    ? AppColors.cobaltElectric
                    : AppColors.lightOnSurfaceVariant,
                size: 28,
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.section),
        KeycapButton(
          key: const Key('practice_done'),
          variant: KeycapVariant.cobalt,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gutterLg,
            vertical: AppSpacing.gutterMd,
          ),
          semanticLabel: 'Done',
          onTap: () => Navigator.of(context).pop(),
          child: Text(
            'Done',
            style: AppTypography.labelSm.copyWith(
              color: AppColors.lightOnPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildError({bool isError = false}) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          isError ? 'Could not load practice words' : 'No words available',
          style: AppTypography.titleMd,
          textAlign: TextAlign.center,
        ),
        if (isError) ...[
          const SizedBox(height: AppSpacing.gutterSm),
          Text(
            'Please try again later.',
            style: AppTypography.bodyMd.copyWith(
              color: AppColors.lightOnSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
        const SizedBox(height: AppSpacing.gutterLg),
        KeycapButton(
          key: const Key('practice_error_done'),
          variant: KeycapVariant.cobalt,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gutterLg,
            vertical: AppSpacing.gutterMd,
          ),
          semanticLabel: 'Done',
          onTap: () => Navigator.of(context).pop(),
          child: Text(
            'Done',
            style: AppTypography.labelSm.copyWith(
              color: AppColors.lightOnPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
