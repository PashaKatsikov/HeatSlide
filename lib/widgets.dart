import 'package:flutter/material.dart';

import 'theme.dart';

/// A tappable button with the molten-lava look and a press animation.
class LavaButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final VoidCallback onTap;
  final bool primary;
  final double fontSize;
  final EdgeInsets padding;

  const LavaButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.primary = true,
    this.fontSize = 20,
    this.padding = const EdgeInsets.symmetric(horizontal: 26, vertical: 16),
  });

  @override
  State<LavaButton> createState() => _LavaButtonState();
}

class _LavaButtonState extends State<LavaButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 0.96 : 1.0,
        duration: const Duration(milliseconds: 90),
        child: Container(
          padding: widget.padding,
          decoration: BoxDecoration(
            gradient: widget.primary
                ? HS.lavaGradient
                : const LinearGradient(
                    colors: [Color(0xFF2A2026), Color(0xFF1A1418)],
                  ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: widget.primary
                  ? Colors.white.withValues(alpha: 0.35)
                  : HS.ember.withValues(alpha: 0.5),
              width: 1.4,
            ),
            boxShadow: widget.primary
                ? HS.glow(HS.lava, blur: 22, spread: 1)
                : HS.glow(Colors.black, blur: 12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.icon != null) ...[
                Icon(widget.icon,
                    color: widget.primary ? Colors.white : HS.ember,
                    size: widget.fontSize + 4),
                const SizedBox(width: 10),
              ],
              Text(
                widget.label,
                style: HS.heading(
                  widget.fontSize,
                  color: widget.primary ? Colors.white : HS.ember,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A semi-transparent obsidian panel used for stat/info cards.
class GlassPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const GlassPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: HS.panel.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: HS.ember.withValues(alpha: 0.28), width: 1.2),
        boxShadow: HS.glow(Colors.black, blur: 16),
      ),
      child: child,
    );
  }
}
