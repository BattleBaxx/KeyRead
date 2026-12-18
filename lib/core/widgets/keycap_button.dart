import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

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
    final depressed = _isPressed || widget.isActive;

    final Color bg;
    final Color border;
    final Color lip;
    final double restShadow;
    final double pressTranslate;

    switch (widget.variant) {
      case KeycapVariant.cobalt:
        bg = widget.backgroundColor ?? AppColors.cobaltElectric;
        border = widget.borderColor ?? AppColors.cobaltLip;
        lip = widget.lipColor ?? AppColors.cobaltLip;
        restShadow = 5.0;
        pressTranslate = 4.0;
      case KeycapVariant.emerald:
        bg = widget.backgroundColor ?? AppColors.emeraldActive;
        border = widget.borderColor ?? AppColors.emeraldLip;
        lip = widget.lipColor ?? AppColors.emeraldLip;
        restShadow = 5.0;
        pressTranslate = 4.0;
      case KeycapVariant.coral:
        bg = widget.backgroundColor ?? AppColors.lightSecondary;
        border = widget.borderColor ?? AppColors.coralLip;
        lip = widget.lipColor ?? AppColors.coralLip;
        restShadow = 4.0;
        pressTranslate = 3.0;
      case KeycapVariant.neutral:
        bg = widget.backgroundColor ?? AppColors.lightSurfaceContainerLowest;
        border = widget.borderColor ?? AppColors.lightOutlineVariant;
        lip = widget.lipColor ?? AppColors.keycapLip;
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
                HapticFeedback.lightImpact();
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
