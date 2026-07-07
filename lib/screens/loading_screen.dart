import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../assets.dart';
import '../theme.dart';
import 'menu_screen.dart';

class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key});

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen> with TickerProviderStateMixin {
  late final AnimationController _progressCtrl;
  late final Animation<double> _progress;
  late final AnimationController _dotsCtrl;

  bool _assetsReady = false;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();

    _dotsCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();

    // Progress climbs to 90% while things load; the final jump to 100% only
    // happens right before we actually launch into the game.
    _progressCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );
    _progress = Tween<double>(begin: 0.0, end: 0.9).animate(
      CurvedAnimation(parent: _progressCtrl, curve: Curves.easeInOut),
    );
    _progressCtrl.addStatusListener((status) {
      if (status == AnimationStatus.completed) _tryFinish();
    });
    _progressCtrl.forward();

    WidgetsBinding.instance.addPostFrameCallback((_) => _preload());
  }

  Future<void> _preload() async {
    final assets = <String>[
      A.logo,
      A.verticalLoading,
      A.horizontalLoading,
      ...A.backgrounds,
      ...kObjects.map((o) => o.asset),
    ];
    await Future.wait(
      assets.map((p) => precacheImage(AssetImage(p), context)),
    );
    if (!mounted) return;
    _assetsReady = true;
    _tryFinish();
  }

  Future<void> _tryFinish() async {
    if (_navigated) return;
    if (!_assetsReady || _progressCtrl.status != AnimationStatus.completed) return;
    _navigated = true;

    // Fill the bar completely only at the very last moment before launch.
    final finalCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    final finalAnim = Tween<double>(begin: 0.9, end: 1.0).animate(
      CurvedAnimation(parent: finalCtrl, curve: Curves.easeOut),
    );
    setState(() {}); // ensure listeners rebuild
    finalCtrl.addListener(() => setState(() => _displayOverride = finalAnim.value));
    await finalCtrl.forward();
    await Future.delayed(const Duration(milliseconds: 260));
    finalCtrl.dispose();

    if (!mounted) return;

    // The game itself is strictly portrait.
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 550),
        pageBuilder: (_, _, _) => const MenuScreen(),
        transitionsBuilder: (_, anim, _, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  double? _displayOverride;

  @override
  void dispose() {
    _progressCtrl.dispose();
    _dotsCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HS.obsidian,
      body: OrientationBuilder(
        builder: (context, orientation) {
          final isPortrait = orientation == Orientation.portrait;
          final bgAsset = isPortrait ? A.verticalLoading : A.horizontalLoading;
          return Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(bgAsset, fit: BoxFit.cover),
              // Subtle darkening at the bottom so the bar stays readable.
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.center,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Color(0xCC000000)],
                  ),
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: EdgeInsets.only(
                    bottom: isPortrait ? 64 : 34,
                    left: 28,
                    right: 28,
                  ),
                  child: _buildLoadingUi(context, isPortrait),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildLoadingUi(BuildContext context, bool isPortrait) {
    final maxBarWidth = isPortrait ? 340.0 : 460.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _dotsCtrl,
          builder: (context, _) {
            final dotCount = (_dotsCtrl.value * 4).floor() % 4;
            return Text(
              'Loading${'.' * dotCount}',
              style: HS.heading(isPortrait ? 22 : 20, color: HS.ember).copyWith(
                letterSpacing: 2.0,
              ),
            );
          },
        ),
        const SizedBox(height: 14),
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxBarWidth),
          child: AnimatedBuilder(
            animation: _progress,
            builder: (context, _) {
              final value = _displayOverride ?? _progress.value;
              return _ProgressBar(value: value);
            },
          ),
        ),
        const SizedBox(height: 10),
        AnimatedBuilder(
          animation: _progress,
          builder: (context, _) {
            final value = _displayOverride ?? _progress.value;
            return Text(
              '${(value * 100).round()}%',
              style: HS.body(13, color: Colors.white.withValues(alpha: 0.85)),
            );
          },
        ),
      ],
    );
  }
}

class _ProgressBar extends StatelessWidget {
  final double value;
  const _ProgressBar({required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 18,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: HS.ember.withValues(alpha: 0.6), width: 1.4),
        boxShadow: HS.glow(Colors.black, blur: 10),
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: value.clamp(0.0, 1.0),
            child: Container(
              decoration: BoxDecoration(
                gradient: HS.lavaGradient,
                borderRadius: BorderRadius.circular(9),
                boxShadow: HS.glow(HS.lava, blur: 14, spread: 1),
              ),
              child: value > 0.04
                  ? Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        width: 6,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}
