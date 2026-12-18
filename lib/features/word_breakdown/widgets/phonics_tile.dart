import 'package:material_ui/material_ui.dart';

import '../../../core/preferences/reading_preferences_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/phonics_chunk.dart';

/// A segment of parsed display text from a [PhonicsChunk.display] string.
class DisplaySegment {
  const DisplaySegment({required this.text, required this.isSilent});

  /// The visible characters (never contains `[` or `]`).
  final String text;

  /// Whether these characters were enclosed in `[...]` silent-letter brackets.
  final bool isSilent;

  @override
  bool operator ==(Object other) {
    return other is DisplaySegment &&
        other.text == text &&
        other.isSilent == isSilent;
  }

  @override
  int get hashCode => Object.hash(text, isSilent);

  @override
  String toString() =>
      'DisplaySegment("$text", isSilent: $isSilent)';
}

/// Parses bracketed silent letters in [display] (e.g. `[l]ow[e]d`, `cei[p]t`,
/// `[k]ni[gh]t`) into ordered [DisplaySegment]s with all `[` and `]` stripped.
List<DisplaySegment> parseSilentLetterSegments(String display) {
  final segments = <DisplaySegment>[];
  final buffer = StringBuffer();
  var inBrackets = false;

  void flush(bool silent) {
    if (buffer.isEmpty) return;
    segments.add(DisplaySegment(text: buffer.toString(), isSilent: silent));
    buffer.clear();
  }

  for (var i = 0; i < display.length; i++) {
    final char = display[i];
    if (char == '[') {
      if (!inBrackets) {
        flush(false);
        inBrackets = true;
      }
    } else if (char == ']') {
      if (inBrackets) {
        flush(true);
        inBrackets = false;
      }
    } else {
      buffer.write(char);
    }
  }
  flush(inBrackets);
  return segments;
}

/// Visual highlight state of a [PhonicsTile].
enum PhonicsTileHighlight {
  /// Default resting state (or selected tricky tint when [isSelected] is true).
  none,

  /// Cobalt active state when tapped individually.
  cobalt,

  /// Emerald active state during full-word playback sequence.
  emerald,
}

/// Elevated 3D keycap tile representing one [PhonicsChunk].
///
/// Features:
/// - Bottom lip shadow (`0 5px 0 #C4C5D7` for normal, `0 6px 0 #A73A00` for
///   tricky).
/// - Downward press animation (`translateY`) + `AppHaptics.lightImpact()`.
/// - Silent-letter parser rendering bracketed letters visually muted/dimmed
///   with dotted underline and zero raw `[` `]` brackets.
/// - Tricky indicator badge (`!`) when `chunk.isTricky == true`.
class PhonicsTile extends StatefulWidget {
  const PhonicsTile({
    super.key,
    required this.chunk,
    this.onTap,
    this.isSelected = false,
    this.highlight = PhonicsTileHighlight.none,
    this.compact = false,
  });

  final PhonicsChunk chunk;

  /// Callback invoked when the tile is tapped. When `null`, the tile renders
  /// as read-only (no press animation, no haptics, and taps propagate to
  /// parent widgets).
  final VoidCallback? onTap;
  final bool isSelected;
  final PhonicsTileHighlight highlight;

  /// When `true` (e.g. for long words with 5+ chunks), uses slightly more
  /// compact padding and font scaling so the row/wrap fits cleanly without
  /// vertical scrolling.
  final bool compact;

  @override
  State<PhonicsTile> createState() => _PhonicsTileState();
}

class _PhonicsTileState extends State<PhonicsTile> {
  bool _isPressed = false;

  @override
  void didUpdateWidget(covariant PhonicsTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onTap == null && _isPressed) {
      _isPressed = false;
    }
  }

  void _handleTapDown(TapDownDetails _) {
    setState(() => _isPressed = true);
  }

  void _handleTapUp(TapUpDetails _) {
    setState(() => _isPressed = false);
  }

  void _handleTapCancel() {
    setState(() => _isPressed = false);
  }

  void _handleTap() {
    final onTap = widget.onTap;
    if (onTap == null) return;
    AppHaptics.lightImpact();
    onTap();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isTricky = widget.chunk.isTricky;
    final highlight = widget.highlight;
    final isSelectedTricky =
        isTricky && widget.isSelected && highlight == PhonicsTileHighlight.none;

    final isDepressed =
        _isPressed ||
        highlight != PhonicsTileHighlight.none ||
        isSelectedTricky;

    final double translateY;
    final double shadowHeight;
    final Color backgroundColor;
    final Color borderColor;
    final Color lipColor;
    final Color normalTextColor;
    final Color silentTextColor;

    if (highlight == PhonicsTileHighlight.emerald) {
      translateY = 4.0;
      shadowHeight = 1.0;
      backgroundColor = palette.emerald;
      borderColor = palette.emeraldLip;
      lipColor = palette.emeraldLip;
      normalTextColor = palette.onTertiary;
      silentTextColor = isDark
          ? palette.onTertiary.withValues(alpha: 0.72)
          : palette.emeraldTint;
    } else if (highlight == PhonicsTileHighlight.cobalt) {
      translateY = 4.0;
      shadowHeight = 1.0;
      backgroundColor = palette.cobalt;
      borderColor = palette.cobaltLip;
      lipColor = palette.cobaltLip;
      normalTextColor = palette.onPrimary;
      silentTextColor =
          isDark ? palette.onPrimaryContainer : palette.primaryContainer;
    } else if (isTricky) {
      translateY = isDepressed ? 5.0 : 0.0;
      shadowHeight = isDepressed ? 1.0 : 6.0;
      backgroundColor = isSelectedTricky
          ? palette.coralTint
          : palette.surfaceContainerLowest;
      borderColor = palette.coral;
      lipColor = palette.coralLip;
      normalTextColor = isSelectedTricky
          ? palette.onSecondaryContainer
          : palette.onSurface;
      silentTextColor = palette.silentInk;
    } else {
      translateY = isDepressed ? 4.0 : 0.0;
      shadowHeight = isDepressed ? 1.0 : 5.0;
      backgroundColor = palette.surfaceContainerLowest;
      borderColor = palette.outlineVariant;
      lipColor = palette.keycapLip;
      normalTextColor = palette.onSurface;
      silentTextColor = palette.silentInk;
    }

    final segments = parseSilentLetterSegments(widget.chunk.display);
    final baseTextStyle = widget.compact
        ? AppTypography.headlineSm
        : AppTypography.headlineLgMobile;

    final semanticLabel = isTricky
        ? '${widget.chunk.written}, tricky part'
        : widget.chunk.written;

    final tileBody = AnimatedContainer(
      duration: AppSpacing.keycapPressDuration,
      curve: AppSpacing.keycapPressCurve,
      transform: Matrix4.translationValues(0, translateY, 0),
      constraints: BoxConstraints(
        minHeight: widget.compact ? 72.0 : 96.0,
        minWidth: widget.compact ? 56.0 : 68.0,
      ),
      decoration: BoxDecoration(
        color: backgroundColor,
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
        alignment: Alignment.center,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal:
                  widget.compact ? AppSpacing.gutterSm : AppSpacing.gutterMd,
              vertical:
                  widget.compact ? AppSpacing.gutterMd : AppSpacing.gutterLg,
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: RichText(
                key: ValueKey('phonics_tile_text_${widget.chunk.chunkOrder}'),
                textAlign: TextAlign.center,
                text: TextSpan(
                  style: baseTextStyle.copyWith(color: normalTextColor),
                  children: [
                    for (final seg in segments)
                      TextSpan(
                        text: seg.text,
                        style: seg.isSilent
                            ? baseTextStyle.copyWith(
                                color: silentTextColor,
                                decoration: TextDecoration.underline,
                                decorationStyle: TextDecorationStyle.dotted,
                                decorationColor: silentTextColor,
                                decorationThickness: 2.0,
                              )
                            : baseTextStyle.copyWith(color: normalTextColor),
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (isTricky)
            Positioned(
              top: -10,
              right: 10,
              child: Container(
                key: ValueKey('tricky_badge_${widget.chunk.chunkOrder}'),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.gutterSm,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: palette.coral,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                ),
                child: Text(
                  '!',
                  style: AppTypography.labelSm.copyWith(
                    color: isDark ? palette.onSecondary : palette.onSurface,
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    if (widget.onTap == null) {
      return Semantics(
        label: semanticLabel,
        excludeSemantics: true,
        child: tileBody,
      );
    }

    return Semantics(
      button: true,
      selected: widget.isSelected,
      label: semanticLabel,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _handleTapDown,
        onTapUp: _handleTapUp,
        onTapCancel: _handleTapCancel,
        onTap: _handleTap,
        child: tileBody,
      ),
    );
  }
}
