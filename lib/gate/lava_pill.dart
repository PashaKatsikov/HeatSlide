import 'package:flutter/material.dart';

import '../theme.dart';

// ============================================================
// LavaPill / EmberLink — buttons for the gray-shell screens
// ============================================================
// Distinct visual language from the game's LavaButton so the shell
// screens read as "system UI" while the game reads as "game UI". Both
// use a molten gold-to-crimson gradient tuned for legibility over the
// dark artwork backgrounds shipped in Heat_Slide_additional_assets.
//
// The label is pinned with `height: 1.0` and `CrossAxisAlignment.center`
// to avoid the baseline-drift bug documented in
// .cursor/rules/gray_part_pitfalls.md §13.
// ============================================================

/// A primary gradient pill used for "Accept" / "Retry".
class LavaPillButton extends StatefulWidget {
  const LavaPillButton({
    super.key,
    required this.label,
    required this.onTap,
    this.width,
    this.compact = false,
  });

  final String label;
  final VoidCallback onTap;
  final double? width;
  final bool compact;

  @override
  State<LavaPillButton> createState() => _LavaPillButtonState();
}

class _LavaPillButtonState extends State<LavaPillButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _glow;
  double _scale = 1.0;

  @override
  void initState() {
    super.initState();
    _glow = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _glow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double vPad = widget.compact ? 12 : 16;
    final double fontSize = widget.compact ? 17 : 20;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _scale = 0.95),
      onTapCancel: () => setState(() => _scale = 1.0),
      onTapUp: (_) {
        setState(() => _scale = 1.0);
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _scale,
        duration: const Duration(milliseconds: 90),
        child: AnimatedBuilder(
          animation: _glow,
          builder: (context, _) {
            return Container(
              width: widget.width,
              padding: EdgeInsets.symmetric(horizontal: 24, vertical: vPad),
              decoration: BoxDecoration(
                gradient: HS.lavaGradient,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.4),
                  width: 1.4,
                ),
                boxShadow: [
                  BoxShadow(
                    color:
                        HS.lava.withValues(alpha: 0.35 + _glow.value * 0.35),
                    blurRadius: 18 + _glow.value * 8,
                    spreadRadius: 0.5,
                  ),
                  const BoxShadow(
                    color: Color(0x66000000),
                    blurRadius: 10,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    widget.label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: fontSize,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                      height: 1.0,
                      shadows: const [
                        Shadow(
                          color: Colors.black45,
                          blurRadius: 6,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Secondary "Skip" button — muted but still a proper tap target,
/// not just a text link. Meets WCAG contrast against the dark art.
class EmberSkipButton extends StatefulWidget {
  const EmberSkipButton({
    super.key,
    required this.label,
    required this.onTap,
    this.width,
    this.compact = false,
  });

  final String label;
  final VoidCallback onTap;
  final double? width;
  final bool compact;

  @override
  State<EmberSkipButton> createState() => _EmberSkipButtonState();
}

class _EmberSkipButtonState extends State<EmberSkipButton> {
  double _scale = 1.0;

  @override
  Widget build(BuildContext context) {
    final double vPad = widget.compact ? 11 : 15;
    final double fontSize = widget.compact ? 15 : 17;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _scale = 0.95),
      onTapCancel: () => setState(() => _scale = 1.0),
      onTapUp: (_) {
        setState(() => _scale = 1.0);
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _scale,
        duration: const Duration(milliseconds: 90),
        child: Container(
          width: widget.width,
          padding: EdgeInsets.symmetric(horizontal: 22, vertical: vPad),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: HS.ember.withValues(alpha: 0.55),
              width: 1.4,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x55000000),
                blurRadius: 10,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                widget.label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: HS.ember,
                  fontSize: fontSize,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.9,
                  height: 1.0,
                  shadows: const [
                    Shadow(
                      color: Colors.black54,
                      blurRadius: 4,
                      offset: Offset(0, 1),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
