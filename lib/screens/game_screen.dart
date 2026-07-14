import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../assets.dart';
import '../bridge/insight.dart';
import '../storage.dart';
import '../theme.dart';
import '../widgets.dart';

enum RoundPhase { playing, revealing, gameOver }

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with TickerProviderStateMixin {
  final Random _rng = Random();

  int _score = 0;
  int _streak = 0;
  int _maxStreak = 0;
  int _lives = 3;
  int _level = 1;
  int _correct = 0;
  final Set<String> _discovered = {};

  late GameObject _target;
  List<GameObject> _options = [];
  final Set<String> _wrongIds = {};
  String? _correctPickedId;
  RoundPhase _phase = RoundPhase.playing;
  DateTime _roundStart = DateTime.now();
  int _lastGain = 0;

  late final AnimationController _floatCtrl;
  late final AnimationController _revealCtrl;

  @override
  void initState() {
    super.initState();
    Insight.screen('game');
    Insight.tag('level', '$_level');
    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat(reverse: true);
    _revealCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _newRound();
  }

  @override
  void dispose() {
    _floatCtrl.dispose();
    _revealCtrl.dispose();
    super.dispose();
  }

  int get _optionCount => (2 + (_level - 1) ~/ 3).clamp(2, kObjects.length);

  String get _backgroundAsset => A.backgrounds[(_level ~/ 4) % A.backgrounds.length];

  void _newRound() {
    final pool = List<GameObject>.from(kObjects)..shuffle(_rng);
    _target = pool.first;
    final count = _optionCount;
    final distractors = pool.skip(1).take(count - 1).toList();
    final opts = <GameObject>[_target, ...distractors]..shuffle(_rng);
    setState(() {
      _options = opts;
      _wrongIds.clear();
      _correctPickedId = null;
      _phase = RoundPhase.playing;
      _roundStart = DateTime.now();
    });
  }

  void _onPick(GameObject picked) {
    if (_phase != RoundPhase.playing) return;
    if (_wrongIds.contains(picked.id)) return;

    if (picked.id == _target.id) {
      _handleCorrect();
    } else {
      _handleWrong(picked);
    }
  }

  void _handleCorrect() {
    final elapsed = DateTime.now().difference(_roundStart).inMilliseconds;
    final speedBonus = (elapsed < 3500) ? ((3500 - elapsed) ~/ 250) : 0;
    final streakBonus = _streak * 3;
    final gain = 10 + streakBonus + speedBonus;

    _streak += 1;
    _maxStreak = max(_maxStreak, _streak);
    _correct += 1;
    _discovered.add(_target.id);

    setState(() {
      _score += gain;
      _lastGain = gain;
      _correctPickedId = _target.id;
      _phase = RoundPhase.revealing;
    });
    _revealCtrl.forward(from: 0);

    Future.delayed(const Duration(milliseconds: 950), () {
      if (!mounted) return;
      setState(() => _level += 1);
      _newRound();
    });
  }

  void _handleWrong(GameObject picked) {
    setState(() {
      _wrongIds.add(picked.id);
      _streak = 0;
      _lives -= 1;
    });
    if (_lives <= 0) {
      _endGame();
    }
  }

  Future<void> _endGame() async {
    setState(() => _phase = RoundPhase.gameOver);
    await GameStorage.instance.submitGame(
      score: _score,
      streak: _maxStreak,
      correct: _correct,
      levels: _correct,
      discovered: _discovered,
    );
  }

  void _restart() {
    setState(() {
      _score = 0;
      _streak = 0;
      _maxStreak = 0;
      _lives = 3;
      _level = 1;
      _correct = 0;
      _discovered.clear();
    });
    _newRound();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 600),
            child: Image.asset(
              _backgroundAsset,
              key: ValueKey(_backgroundAsset),
              fit: BoxFit.cover,
            ),
          ),
          Container(color: Colors.black.withValues(alpha: 0.45)),
          SafeArea(
            child: Column(
              children: [
                _buildHud(),
                Expanded(child: _buildSilhouette()),
                _buildPrompt(),
                _buildOptions(),
                const SizedBox(height: 12),
              ],
            ),
          ),
          if (_phase == RoundPhase.gameOver) _buildGameOver(),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- HUD
  Widget _buildHud() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
      child: Row(
        children: [
          _iconButton(Icons.close_rounded, () => Navigator.of(context).pop()),
          const SizedBox(width: 10),
          Row(
            children: List.generate(3, (i) {
              final alive = i < _lives;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Icon(
                  alive ? Icons.favorite : Icons.favorite_border,
                  color: alive ? HS.danger : Colors.white24,
                  size: 24,
                  shadows: alive ? HS.glow(HS.danger, blur: 10) : null,
                ),
              );
            }),
          ),
          const Spacer(),
          _scorePill(),
        ],
      ),
    );
  }

  Widget _scorePill() {
    return GlassPanel(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.stars_rounded, color: HS.gold, size: 20),
          const SizedBox(width: 6),
          Text('$_score', style: HS.heading(20, color: Colors.white)),
        ],
      ),
    );
  }

  Widget _iconButton(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: HS.panel.withValues(alpha: 0.7),
          shape: BoxShape.circle,
          border: Border.all(color: HS.ember.withValues(alpha: 0.3)),
        ),
        child: Icon(icon, color: HS.ember, size: 22),
      ),
    );
  }

  // ------------------------------------------------------------ Silhouette
  Widget _buildSilhouette() {
    final revealed = _phase == RoundPhase.revealing;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: Column(
        children: [
          _levelChip(),
          const SizedBox(height: 8),
          Expanded(
            child: Center(
              child: FittedBox(
                fit: BoxFit.contain,
                child: AnimatedBuilder(
                  animation: Listenable.merge([_floatCtrl, _revealCtrl]),
                  builder: (context, _) {
                    final dy = (_floatCtrl.value - 0.5) * 16;
                    final pulse = revealed ? (1 + 0.06 * sin(_revealCtrl.value * pi)) : 1.0;
                    return Transform.translate(
                      offset: Offset(0, dy),
                      child: Transform.scale(
                        scale: pulse,
                        child: _silhouettePlate(revealed),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _silhouettePlate(bool revealed) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: RadialGradient(
          colors: [
            HS.lava.withValues(alpha: revealed ? 0.42 : 0.20),
            Colors.transparent,
          ],
          radius: 0.75,
        ),
        shape: BoxShape.circle,
      ),
      child: SizedBox(
        width: 220,
        height: 220,
        child: revealed ? _RevealedObject(_target) : _Silhouette(_target),
      ),
    );
  }

  Widget _levelChip() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: HS.ember.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('LEVEL $_level', style: HS.heading(14, color: HS.ember)),
          if (_streak >= 2) ...[
            const SizedBox(width: 10),
            const Icon(Icons.local_fire_department, color: HS.lavaBright, size: 16),
            const SizedBox(width: 2),
            Text('x$_streak', style: HS.heading(14, color: HS.lavaBright)),
          ],
        ],
      ),
    );
  }

  // --------------------------------------------------------------- Prompt
  Widget _buildPrompt() {
    final revealing = _phase == RoundPhase.revealing;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: revealing
          ? Column(
              key: const ValueKey('revealed'),
              children: [
                Text(_target.name, style: HS.heading(22, color: HS.gold)),
                Text('+$_lastGain', style: HS.heading(16, color: HS.lavaBright)),
              ],
            )
          : Text(
              'Which relic matches the silhouette?',
              key: const ValueKey('ask'),
              textAlign: TextAlign.center,
              style: HS.body(15, color: Colors.white.withValues(alpha: 0.92)),
            ),
    );
  }

  // -------------------------------------------------------------- Options
  Widget _buildOptions() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final count = _options.length;
        final columns = count <= 4 ? 2 : 3;
        const spacing = 12.0;
        final horizontalPad = 20.0;
        final available = constraints.maxWidth - horizontalPad * 2 - spacing * (columns - 1);
        final tile = (available / columns).clamp(70.0, 150.0);
        return Padding(
          padding: EdgeInsets.symmetric(horizontal: horizontalPad),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: spacing,
            runSpacing: spacing,
            children: _options.map((o) {
              return _OptionTile(
                object: o,
                size: tile,
                isWrong: _wrongIds.contains(o.id),
                isCorrect: _correctPickedId == o.id,
                dimmed: _phase == RoundPhase.revealing && _correctPickedId != o.id,
                onTap: () => _onPick(o),
              );
            }).toList(),
          ),
        );
      },
    );
  }

  // ------------------------------------------------------------- Game Over
  Widget _buildGameOver() {
    final storage = GameStorage.instance;
    final isRecord = _score >= storage.bestScore && _score > 0;
    return Container(
      color: Colors.black.withValues(alpha: 0.82),
      child: Center(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: GlassPanel(
              padding: const EdgeInsets.all(26),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isRecord ? Icons.emoji_events_rounded : Icons.local_fire_department_rounded,
                    color: HS.gold,
                    size: 56,
                    shadows: HS.glow(HS.gold, blur: 20),
                  ),
                  const SizedBox(height: 10),
                  Text(isRecord ? 'NEW RECORD!' : 'GAME OVER',
                      style: HS.heading(26, color: Colors.white)),
                  const SizedBox(height: 18),
                  _resultRow('Score', '$_score'),
                  _resultRow('Best', '${storage.bestScore}'),
                  _resultRow('Correct', '$_correct'),
                  _resultRow('Best streak', '$_maxStreak'),
                  const SizedBox(height: 24),
                  LavaButton(
                    label: 'PLAY AGAIN',
                    icon: Icons.refresh_rounded,
                    onTap: _restart,
                  ),
                  const SizedBox(height: 12),
                  LavaButton(
                    label: 'MENU',
                    primary: false,
                    fontSize: 16,
                    icon: Icons.home_rounded,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _resultRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: HS.body(16, color: HS.textDim)),
          const SizedBox(width: 40),
          Text(value, style: HS.heading(18, color: HS.ember)),
        ],
      ),
    );
  }
}

/// Renders an object as a dark silhouette with a magma glow behind it.
class _Silhouette extends StatelessWidget {
  final GameObject object;
  const _Silhouette(this.object);

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(object.asset, fit: BoxFit.contain);
    return Stack(
      alignment: Alignment.center,
      children: [
        ImageFiltered(
          imageFilter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: ColorFiltered(
            colorFilter: const ColorFilter.mode(HS.magma, BlendMode.srcIn),
            child: image,
          ),
        ),
        ColorFiltered(
          colorFilter: const ColorFilter.mode(Color(0xFF0A0709), BlendMode.srcIn),
          child: image,
        ),
      ],
    );
  }
}

/// The activated (revealed) object with a bright energy halo.
class _RevealedObject extends StatelessWidget {
  final GameObject object;
  const _RevealedObject(this.object);

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(object.asset, fit: BoxFit.contain);
    return Stack(
      alignment: Alignment.center,
      children: [
        ImageFiltered(
          imageFilter: ui.ImageFilter.blur(sigmaX: 26, sigmaY: 26),
          child: ColorFiltered(
            colorFilter: ColorFilter.mode(HS.lava.withValues(alpha: 0.9), BlendMode.srcIn),
            child: image,
          ),
        ),
        image,
      ],
    );
  }
}

/// A selectable answer tile framed like a lava-lit stone slot.
class _OptionTile extends StatefulWidget {
  final GameObject object;
  final double size;
  final bool isWrong;
  final bool isCorrect;
  final bool dimmed;
  final VoidCallback onTap;

  const _OptionTile({
    required this.object,
    required this.size,
    required this.isWrong,
    required this.isCorrect,
    required this.dimmed,
    required this.onTap,
  });

  @override
  State<_OptionTile> createState() => _OptionTileState();
}

class _OptionTileState extends State<_OptionTile> with SingleTickerProviderStateMixin {
  late final AnimationController _shake;

  @override
  void initState() {
    super.initState();
    _shake = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
  }

  @override
  void didUpdateWidget(covariant _OptionTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isWrong && !oldWidget.isWrong) {
      _shake.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color border;
    if (widget.isCorrect) {
      border = HS.gold;
    } else if (widget.isWrong) {
      border = HS.danger;
    } else {
      border = HS.ember.withValues(alpha: 0.55);
    }

    return AnimatedBuilder(
      animation: _shake,
      builder: (context, child) {
        final dx = sin(_shake.value * pi * 4) * 8 * (1 - _shake.value);
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: GestureDetector(
        onTap: widget.isWrong ? null : widget.onTap,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 250),
          opacity: widget.isWrong
              ? 0.32
              : widget.dimmed
                  ? 0.4
                  : 1.0,
          child: AnimatedScale(
            duration: const Duration(milliseconds: 250),
            scale: widget.isCorrect ? 1.06 : 1.0,
            child: Container(
              width: widget.size,
              height: widget.size,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF241A1F), Color(0xFF120C10)],
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: border, width: 2),
                boxShadow: widget.isCorrect
                    ? HS.glow(HS.gold, blur: 20, spread: 1)
                    : HS.glow(Colors.black, blur: 8),
              ),
              child: Stack(
                children: [
                  Image.asset(widget.object.asset, fit: BoxFit.contain),
                  if (widget.isWrong)
                    const Center(
                      child: Icon(Icons.close_rounded, color: HS.danger, size: 40),
                    ),
                  if (widget.isCorrect)
                    const Align(
                      alignment: Alignment.bottomRight,
                      child: Icon(Icons.check_circle_rounded, color: HS.gold, size: 26),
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
