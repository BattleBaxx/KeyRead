import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/keycap_button.dart';
import '../../../data/repositories/words_repository.dart';

/// Instant search bar with prefix autocomplete (`WordsRepository.searchPrefix`)
/// and a chunky 3D cobalt microphone button that triggers the Voice Search
/// overlay.
class InstantSearchBar extends ConsumerStatefulWidget {
  const InstantSearchBar({
    super.key,
    required this.onWordSelected,
    required this.onMicTap,
    this.autofocus = false,
    this.showHelperText = true,
  });

  final ValueChanged<String> onWordSelected;
  final VoidCallback onMicTap;
  final bool autofocus;
  final bool showHelperText;

  @override
  ConsumerState<InstantSearchBar> createState() => _InstantSearchBarState();
}

class _InstantSearchBarState extends ConsumerState<InstantSearchBar> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  List<String> _suggestions = const [];
  bool _hasFocus = false;
  int _queryGeneration = 0;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_handleFocusChange);
    _controller.addListener(_handleTextChanged);
  }

  @override
  void dispose() {
    _focusNode.removeListener(_handleFocusChange);
    _controller.removeListener(_handleTextChanged);
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _handleFocusChange() {
    if (!mounted) return;
    setState(() => _hasFocus = _focusNode.hasFocus);
  }

  Future<void> _handleTextChanged() async {
    final query = _controller.text.trim();
    final gen = ++_queryGeneration;
    if (query.isEmpty) {
      if (mounted) {
        setState(() => _suggestions = const []);
      }
      return;
    }

    final repoAsync = ref.read(wordsRepositoryProvider);
    final repo = repoAsync.value;
    if (repo == null) return;

    final results = await repo.searchPrefix(query, limit: 6);
    if (!mounted || gen != _queryGeneration) return;
    setState(() => _suggestions = results);
  }

  void _submit(String value) {
    final trimmed = value.trim().toLowerCase();
    if (trimmed.isEmpty) return;
    _focusNode.unfocus();
    setState(() => _suggestions = const []);
    widget.onWordSelected(trimmed);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: AnimatedContainer(
                duration: AppSpacing.keycapPressDuration,
                height: 56,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.gutterLg,
                ),
                decoration: BoxDecoration(
                  color: _hasFocus
                      ? AppColors.lightSurfaceContainerLowest
                      : AppColors.lightSurfaceContainerLow,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                  border: Border.all(
                    color: _hasFocus
                        ? AppColors.cobaltElectric
                        : AppColors.lightOutlineVariant,
                    width: 2,
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.search,
                      color: AppColors.cobaltElectric,
                      size: 22,
                    ),
                    const SizedBox(width: AppSpacing.gutterSm),
                    Expanded(
                      child: TextField(
                        key: const Key('word_search_input'),
                        controller: _controller,
                        focusNode: _focusNode,
                        autofocus: widget.autofocus,
                        textInputAction: TextInputAction.search,
                        onSubmitted: _submit,
                        style: AppTypography.bodyLg,
                        decoration: InputDecoration(
                          hintText: 'Type a word...',
                          hintStyle: AppTypography.bodyLg.copyWith(
                            color: AppColors.lightOnSurfaceVariant,
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ),
                    if (_controller.text.isNotEmpty)
                      GestureDetector(
                        onTap: () {
                          _controller.clear();
                          setState(() => _suggestions = const []);
                        },
                        child: const Icon(
                          Icons.close,
                          size: 18,
                          color: AppColors.lightOnSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.gutterMd),
            KeycapButton(
              key: const Key('mic_button'),
              semanticLabel: 'Speak a word to look up',
              variant: KeycapVariant.cobalt,
              width: 56,
              height: 56,
              onTap: widget.onMicTap,
              child: const Icon(
                Icons.mic,
                color: AppColors.lightOnPrimary,
                size: 24,
              ),
            ),
          ],
        ),
        if (widget.showHelperText && _suggestions.isEmpty) ...[
          const SizedBox(height: AppSpacing.gutterSm),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.gutterSm,
            ),
            child: Text(
              'Type any word or tap the mic to say it out loud.',
              style: AppTypography.labelSm,
            ),
          ),
        ],
        if (_suggestions.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.gutterSm),
          Container(
            key: const Key('prefix_suggestions_list'),
            decoration: BoxDecoration(
              color: AppColors.lightSurfaceContainerLowest,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              border: Border.all(
                color: AppColors.lightOutlineVariant,
                width: 2,
              ),
              boxShadow: KeycapStyle.lipShadow(
                lipColor: AppColors.keycapLip,
                height: 3.0,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < _suggestions.length; i++) ...[
                  if (i > 0)
                    const Divider(
                      height: 1,
                      thickness: 1,
                      color: AppColors.lightSurfaceContainer,
                    ),
                  InkWell(
                    key: ValueKey('suggestion_${_suggestions[i]}'),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    onTap: () => _submit(_suggestions[i]),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.gutterLg,
                        vertical: AppSpacing.gutterMd,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _suggestions[i],
                            style: AppTypography.titleMd,
                          ),
                          const Icon(
                            Icons.north_west,
                            size: 18,
                            color: AppColors.cobaltElectric,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}
