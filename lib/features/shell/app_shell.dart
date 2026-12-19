import 'package:material_ui/material_ui.dart';

import '../../core/ads/ad_banner.dart';
import '../../core/preferences/reading_preferences_provider.dart';
import '../../core/theme/app_theme.dart';
import '../bookmarks/bookmarks_screen.dart';
import '../learn/learn_screen.dart';
import '../progress/progress_screen.dart';

/// Top-level tabs in [AppShell].
enum AppTab { home, learn, progress }

/// Persistent 3-tab shell hosting Home, Learn, and Progress with an
/// [AdBanner] docked above the bottom navigation bar.
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    this.initialTab = AppTab.home,
  });

  final AppTab initialTab;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late AppTab _currentTab;

  @override
  void initState() {
    super.initState();
    _currentTab = widget.initialTab;
  }

  void _selectTab(AppTab tab) {
    if (tab == _currentTab) return;
    AppHaptics.lightImpact();
    setState(() => _currentTab = tab);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Scaffold(
      backgroundColor: palette.surface,
      body: IndexedStack(
        index: _currentTab.index,
        children: [
          const BookmarksScreen(embedded: true),
          const LearnScreen(embedded: true),
          if (_currentTab == AppTab.progress)
            const ProgressScreen(embedded: true)
          else
            const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const AdBanner(safeArea: false),
          _KeyReadBottomBar(
            currentTab: _currentTab,
            onSelect: _selectTab,
          ),
        ],
      ),
    );
  }
}

class _KeyReadBottomBar extends StatelessWidget {
  const _KeyReadBottomBar({
    required this.currentTab,
    required this.onSelect,
  });

  final AppTab currentTab;
  final ValueChanged<AppTab> onSelect;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surfaceContainerLowest,
        border: Border(
          top: BorderSide(
            color: palette.surfaceContainer,
            width: 2,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 448),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.gutterMd,
                vertical: AppSpacing.gutterSm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _NavTabItem(
                      key: const Key('nav_home'),
                      label: 'Home',
                      icon: Icons.menu_book_outlined,
                      activeIcon: Icons.menu_book_rounded,
                      selected: currentTab == AppTab.home,
                      onTap: () => onSelect(AppTab.home),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.gutterSm),
                  Expanded(
                    child: _NavTabItem(
                      key: const Key('nav_learn'),
                      label: 'Learn',
                      icon: Icons.school_outlined,
                      activeIcon: Icons.school_rounded,
                      selected: currentTab == AppTab.learn,
                      onTap: () => onSelect(AppTab.learn),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.gutterSm),
                  Expanded(
                    child: _NavTabItem(
                      key: const Key('nav_progress'),
                      label: 'Progress',
                      icon: Icons.bar_chart_outlined,
                      activeIcon: Icons.bar_chart_rounded,
                      selected: currentTab == AppTab.progress,
                      onTap: () => onSelect(AppTab.progress),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavTabItem extends StatelessWidget {
  const _NavTabItem({
    super.key,
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final fg = selected ? palette.onPrimaryContainer : palette.onSurfaceVariant;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: AnimatedContainer(
            duration: AppSpacing.keycapPressDuration,
            curve: AppSpacing.keycapPressCurve,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.gutterSm,
              vertical: AppSpacing.gutterXs,
            ),
            decoration: BoxDecoration(
              color: selected ? palette.primaryContainer : Colors.transparent,
              borderRadius: BorderRadius.circular(AppSpacing.radiusDefault),
              border: Border.all(
                color: selected ? palette.cobalt : Colors.transparent,
                width: 1.5,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  selected ? activeIcon : icon,
                  color: fg,
                  size: 22,
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelSm.copyWith(
                    color: fg,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
