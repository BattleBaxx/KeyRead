import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/database/user_database.dart';
import '../../../data/repositories/words_repository.dart';

/// Instant search bar with prefix autocomplete (`WordsRepository.searchPrefix`).
///
/// Suggestions float in an overlay dropdown anchored under the field instead
/// of being inserted into the page layout, so they never push the rest of the
/// screen past its bounds (which caused the striped overflow warning when the
/// keyboard was open). The dropdown shrinks and scrolls to fit the space left
/// above the keyboard.
class InstantSearchBar extends ConsumerStatefulWidget {
  const InstantSearchBar({
    super.key,
    required this.onWordSelected,
    this.autofocus = false,
    this.showHelperText = true,
    this.debounceDuration = const Duration(milliseconds: 300),
  });

  final ValueChanged<String> onWordSelected;
  final bool autofocus;
  final bool showHelperText;
  final Duration debounceDuration;

  @override
  ConsumerState<InstantSearchBar> createState() => _InstantSearchBarState();
}

class _InstantSearchBarState extends ConsumerState<InstantSearchBar> {
  static const double _maxDropdownHeight = 320;

  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final OverlayPortalController _dropdownController = OverlayPortalController();
  final LayerLink _fieldLink = LayerLink();
  final GlobalKey _fieldKey = GlobalKey();
  final Object _tapRegionGroup = Object();

  List<String> _historyMatches = const [];
  List<String> _dictSuggestions = const [];
  List<String> _fullHistory = const [];
  bool _hasFocus = false;
  bool _hasText = false;
  int _queryGeneration = 0;
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_handleFocusChange);
    _controller.addListener(_handleTextChanged);
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _focusNode.removeListener(_handleFocusChange);
    _controller.removeListener(_handleTextChanged);
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _handleFocusChange() {
    if (!mounted) return;
    setState(() => _hasFocus = _focusNode.hasFocus);
    if (_focusNode.hasFocus) {
      _loadHistoryIfEmpty();
    } else {
      _clearSuggestions();
    }
  }

  void _setLists(List<String> history, List<String> dict) {
    setState(() {
      _historyMatches = history;
      _dictSuggestions = dict;
    });
    if (history.isEmpty && dict.isEmpty) {
      _dropdownController.hide();
    } else {
      _dropdownController.show();
    }
  }

  void _clearSuggestions() {
    _debounceTimer?.cancel();
    _fullHistory = const [];
    _setLists(const [], const []);
  }

  Future<void> _loadHistoryIfEmpty() async {
    if (_controller.text.isNotEmpty) return;
    try {
      final db = await ref.read(userDatabaseProvider.future);
      final history = await db.getRecentHistory(limit: 20);
      if (!mounted) return;
      _fullHistory = history;
      // Re-check: user may have started typing while history was loading.
      if (_controller.text.isEmpty) {
        _setLists(history.take(5).toList(), const []);
      }
    } catch (error) {
      debugPrint('InstantSearchBar: failed to load history: $error');
    }
  }

  void _handleTextChanged() {
    final hasText = _controller.text.isNotEmpty;
    if (hasText != _hasText && mounted) {
      setState(() => _hasText = hasText);
    }

    _debounceTimer?.cancel();
    final query = _controller.text.trim();
    final gen = ++_queryGeneration;

    if (query.isEmpty) {
      if (mounted) {
        _setLists(
          _focusNode.hasFocus ? _fullHistory.take(5).toList() : const [],
          const [],
        );
      }
      return;
    }

    _debounceTimer = Timer(widget.debounceDuration, () {
      _runSearch(query, gen);
    });
  }

  Future<void> _runSearch(String query, int gen) async {
    final lower = query.toLowerCase();
    final historyMatches = _fullHistory
        .where((w) => w.startsWith(lower))
        .take(2)
        .toList();

    try {
      final repo = await ref.read(wordsRepositoryProvider.future);
      if (!mounted || gen != _queryGeneration) return;

      final dictLimit = historyMatches.isEmpty ? 6 : 5;
      final fetchLimit = dictLimit + historyMatches.length;
      final dictResults = await repo.searchPrefix(query, limit: fetchLimit);
      if (!mounted || gen != _queryGeneration) return;

      final historySet = historyMatches.toSet();
      final dedupedDict = dictResults
          .where((w) => !historySet.contains(w))
          .take(dictLimit)
          .toList();

      _setLists(historyMatches, dedupedDict);
    } catch (error) {
      debugPrint('InstantSearchBar: search failed for "$query": $error');
      if (mounted && gen == _queryGeneration) {
        _setLists(historyMatches, const []);
      }
    }
  }

  void _submit(String value) {
    final trimmed = value.trim().toLowerCase();
    if (trimmed.isEmpty) return;
    _focusNode.unfocus();
    _clearSuggestions();
    widget.onWordSelected(trimmed);
  }

  void _handleTapOutside(PointerDownEvent event) {
    _focusNode.unfocus();
    _dropdownController.hide();
  }

  /// Height left between the bottom of the field and the top of the keyboard
  /// (or screen bottom), capped at [_maxDropdownHeight].
  double _availableDropdownHeight(BuildContext overlayContext) {
    final box = _fieldKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return _maxDropdownHeight;
    final media = MediaQuery.of(overlayContext);
    final fieldBottom = box.localToGlobal(Offset(0, box.size.height)).dy;
    final available = media.size.height -
        media.viewInsets.bottom -
        media.padding.bottom -
        fieldBottom -
        AppSpacing.gutterSm -
        AppSpacing.gutterLg;
    return available.clamp(0.0, _maxDropdownHeight);
  }

  Widget _buildDropdown(BuildContext overlayContext) {
    final palette = context.palette;
    final box = _fieldKey.currentContext?.findRenderObject() as RenderBox?;
    final width = (box != null && box.hasSize) ? box.size.width : null;
    final maxHeight = _availableDropdownHeight(overlayContext);
    if (maxHeight < 48) return const SizedBox.shrink();

    return Align(
      alignment: AlignmentDirectional.topStart,
      child: CompositedTransformFollower(
        link: _fieldLink,
        showWhenUnlinked: false,
        targetAnchor: Alignment.bottomLeft,
        followerAnchor: Alignment.topLeft,
        offset: const Offset(0, AppSpacing.gutterSm),
        child: TapRegion(
          groupId: _tapRegionGroup,
          child: SizedBox(
            width: width,
            child: Container(
              key: const Key('prefix_suggestions_list'),
              constraints: BoxConstraints(maxHeight: maxHeight),
              decoration: BoxDecoration(
                color: palette.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                border: Border.all(
                  color: palette.outlineVariant,
                  width: 2,
                ),
                boxShadow: KeycapStyle.lipShadow(
                  lipColor: palette.keycapLip,
                  height: 3.0,
                ),
              ),
              child: Material(
                type: MaterialType.transparency,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd - 2),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_historyMatches.isNotEmpty)
                          ListView.separated(
                            padding: EdgeInsets.zero,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _historyMatches.length,
                            separatorBuilder: (_, _) => Divider(
                              height: 1,
                              thickness: 1,
                              color: palette.surfaceContainer,
                            ),
                            itemBuilder: (context, i) {
                              final word = _historyMatches[i];
                              return InkWell(
                                key: ValueKey('history_suggestion_$word'),
                                onTap: () => _submit(word),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.gutterLg,
                                    vertical: AppSpacing.gutterMd,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.access_time,
                                        size: 18,
                                        color: palette.cobalt,
                                      ),
                                      const SizedBox(width: AppSpacing.gutterSm),
                                      Expanded(
                                        child: Text(
                                          word,
                                          style: AppTypography.titleMd.copyWith(
                                            color: palette.onSurface,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const SizedBox(width: AppSpacing.gutterSm),
                                      Icon(
                                        Icons.north_west,
                                        size: 18,
                                        color: palette.cobalt,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        if (_historyMatches.isNotEmpty && _dictSuggestions.isNotEmpty)
                          Divider(
                            key: const Key('history_dict_divider'),
                            height: 2,
                            thickness: 2,
                            color: palette.surfaceContainer,
                          ),
                        if (_dictSuggestions.isNotEmpty)
                          ListView.separated(
                            padding: EdgeInsets.zero,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _dictSuggestions.length,
                            separatorBuilder: (_, _) => Divider(
                              height: 1,
                              thickness: 1,
                              color: palette.surfaceContainer,
                            ),
                            itemBuilder: (context, i) {
                              final suggestion = _dictSuggestions[i];
                              return InkWell(
                                key: ValueKey('suggestion_$suggestion'),
                                onTap: () => _submit(suggestion),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.gutterLg,
                                    vertical: AppSpacing.gutterMd,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          suggestion,
                                          style: AppTypography.titleMd.copyWith(
                                            color: palette.onSurface,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const SizedBox(width: AppSpacing.gutterSm),
                                      Icon(
                                        Icons.north_west,
                                        size: 18,
                                        color: palette.cobalt,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        OverlayPortal(
          controller: _dropdownController,
          overlayChildBuilder: _buildDropdown,
          child: CompositedTransformTarget(
            link: _fieldLink,
            child: TapRegion(
              groupId: _tapRegionGroup,
              onTapOutside: _handleTapOutside,
              child: AnimatedContainer(
                key: _fieldKey,
                duration: AppSpacing.keycapPressDuration,
                height: 56,
                padding: EdgeInsets.only(
                  left: AppSpacing.gutterLg,
                  right: _hasText ? AppSpacing.gutterXs : AppSpacing.gutterLg,
                ),
                decoration: BoxDecoration(
                  color: _hasFocus
                      ? palette.surfaceContainerLowest
                      : palette.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                  border: Border.all(
                    color: _hasFocus ? palette.cobalt : palette.outlineVariant,
                    width: 2,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.search,
                      color: palette.cobalt,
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
                        style: AppTypography.bodyLg.copyWith(
                          color: palette.onSurface,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Type a word...',
                          hintStyle: AppTypography.bodyLg.copyWith(
                            color: palette.onSurfaceVariant,
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ),
                    if (_hasText)
                      IconButton(
                        key: const Key('clear_search_button'),
                        tooltip: 'Clear search',
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        onPressed: () {
                          _controller.clear();
                        },
                        icon: Icon(
                          Icons.close,
                          size: 18,
                          semanticLabel: 'Clear search',
                          color: palette.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (widget.showHelperText) ...[
          const SizedBox(height: AppSpacing.gutterSm),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.gutterSm,
            ),
            child: Text(
              'Type any word to see how to say it.',
              style: AppTypography.labelSm.copyWith(
                color: palette.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
