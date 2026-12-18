import 'package:material_ui/material_ui.dart';

import '../preferences/reading_preferences_provider.dart';
import '../theme/app_theme.dart';

/// Variant styling for a 3D tactile keycap button.
enum KeycapVariant { cobalt, emerald, coral, neutral }

/// Reusable 3D keycap button with bottom lip shadow, downward press animation
/// (`translateY`), and light haptic feedback.
class KeycapButton extends StatefulWidget {
  const KeycapButton({
    super.key,
    required this.onTap,
    required this.child,
    this.variant = KeycapVariant.neutral,
    this.isActive = false,
    this.borderRadius = AppSpacing.radiusFull,
    this.padding = EdgeInsets.zero,
    this.width,
    this.height,
    this.semanticLabel,
    this.backgroundColor,
    this.borderColor,
    this.lipColor,
  });

  final VoidCallback? onTap;
  final Widget child;
  final KeycapVariant variant;
  final bool isActive;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final double? width;
  final double? height;
  final String? semanticLabel;
  final Color? backgroundColor;
  final Color? borderColor;
  final Color? lipColor;

  @override
  State<KeycapButton> createState() => _KeycapButtonState();
}

class _KeycapButtonState extends State<KeycapButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final depressed = _isPressed || widget.isActive;

    final Color bg;
    final Color border;
    final Color lip;
    final double restShadow;
    final double pressTranslate;

    switch (widget.variant) {
      case KeycapVariant.cobalt:
        bg = widget.backgroundColor ?? palette.cobalt;
        border = widget.borderColor ?? palette.cobaltLip;
        lip = widget.lipColor ?? palette.cobaltLip;
        restShadow = 5.0;
        pressTranslate = 4.0;
      case KeycapVariant.emerald:
        bg = widget.backgroundColor ?? palette.emerald;
        border = widget.borderColor ?? palette.emeraldLip;
        lip = widget.lipColor ?? palette.emeraldLip;
        restShadow = 5.0;
        pressTranslate = 4.0;
      case KeycapVariant.coral:
        bg = widget.backgroundColor ?? palette.secondary;
        border = widget.borderColor ?? palette.coralLip;
        lip = widget.lipColor ?? palette.coralLip;
        restShadow = 4.0;
        pressTranslate = 3.0;
      case KeycapVariant.neutral:
        bg = widget.backgroundColor ?? palette.surfaceContainerLowest;
        border = widget.borderColor ?? palette.outlineVariant;
        lip = widget.lipColor ?? palette.keycapLip;
        restShadow = 4.0;
        pressTranslate = 3.0;
    }

    final translateY = depressed ? pressTranslate : 0.0;
    final shadowHeight = depressed ? 1.0 : restShadow;

    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.onTap == null
            ? null
            : (_) => setState(() => _isPressed = true),
        onTapUp: widget.onTap == null
            ? null
            : (_) => setState(() => _isPressed = false),
        onTapCancel: widget.onTap == null
            ? null
            : () => setState(() => _isPressed = false),
        onTap: widget.onTap == null
            ? null
            : () {
                AppHaptics.lightImpact();
                widget.onTap!();
              },
        child: AnimatedContainer(
          duration: AppSpacing.keycapPressDuration,
          curve: AppSpacing.keycapPressCurve,
          width: widget.width,
          height: widget.height,
          padding: widget.padding,
          transform: Matrix4.translationValues(0, translateY, 0),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(widget.borderRadius),
            border: Border.all(color: border, width: 2),
            boxShadow: [
              BoxShadow(
                color: lip,
                offset: Offset(0, shadowHeight),
                blurRadius: 0,
              ),
            ],
          ),
          alignment: Alignment.center,
          child: widget.child,
        ),
      ),
    );
  }
}
