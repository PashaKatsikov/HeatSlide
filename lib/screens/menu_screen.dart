import 'package:flutter/material.dart';

import '../assets.dart';
import '../bridge/insight.dart';
import '../storage.dart';
import '../theme.dart';
import '../widgets.dart';
import 'game_screen.dart';
import 'web_screen.dart';

const String kPrivacyUrl = 'https://heatsllide.com/privacy-policy.html';
const String kSupportUrl = 'https://heatsllide.com/support.html';

class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _floatCtrl;

  @override
  void initState() {
    super.initState();
    Insight.screen('menu');
    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _floatCtrl.dispose();
    super.dispose();
  }

  void _openWeb(String title, String url) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => WebScreen(title: title, url: url)),
    );
  }

  Future<void> _play() async {
    await Navigator.of(context).push(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 400),
        pageBuilder: (_, _, _) => const GameScreen(),
        transitionsBuilder: (_, anim, _, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
    if (mounted) setState(() {}); // refresh best-score after returning
  }

  @override
  Widget build(BuildContext context) {
    final storage = GameStorage.instance;
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(A.backgrounds[2], fit: BoxFit.cover),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.35),
                  Colors.black.withValues(alpha: 0.78),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                children: [
                  const Spacer(flex: 2),
                  AnimatedBuilder(
                    animation: _floatCtrl,
                    builder: (context, child) {
                      final dy = (_floatCtrl.value - 0.5) * 14;
                      return Transform.translate(offset: Offset(0, dy), child: child);
                    },
                    child: Image.asset(
                      A.logo,
                      width: MediaQuery.of(context).size.width * 0.72,
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Reveal the hidden volcanic relics',
                    textAlign: TextAlign.center,
                    style: HS.body(14, color: HS.ember.withValues(alpha: 0.9)),
                  ),
                  const Spacer(flex: 1),
                  _statsCard(storage),
                  const Spacer(flex: 1),
                  LavaButton(
                    label: 'PLAY',
                    icon: Icons.play_arrow_rounded,
                    fontSize: 26,
                    padding: const EdgeInsets.symmetric(horizontal: 60, vertical: 18),
                    onTap: _play,
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Expanded(
                        child: LavaButton(
                          label: 'Privacy',
                          icon: Icons.privacy_tip_outlined,
                          primary: false,
                          fontSize: 14,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          onTap: () => _openWeb('Privacy Policy', kPrivacyUrl),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: LavaButton(
                          label: 'Support',
                          icon: Icons.support_agent_outlined,
                          primary: false,
                          fontSize: 14,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          onTap: () => _openWeb('Support', kSupportUrl),
                        ),
                      ),
                    ],
                  ),
                  const Spacer(flex: 1),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statsCard(GameStorage storage) {
    return GlassPanel(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _stat('BEST', '${storage.bestScore}', Icons.emoji_events_outlined),
          _divider(),
          _stat('STREAK', '${storage.bestStreak}', Icons.local_fire_department_outlined),
          _divider(),
          _stat('RELICS', '${storage.unlocked.length}/${kObjects.length}',
              Icons.diamond_outlined),
        ],
      ),
    );
  }

  Widget _divider() => Container(
        width: 1,
        height: 38,
        color: HS.ember.withValues(alpha: 0.2),
      );

  Widget _stat(String label, String value, IconData icon) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: HS.ember, size: 22),
        const SizedBox(height: 6),
        Text(value, style: HS.heading(18, color: Colors.white)),
        const SizedBox(height: 2),
        Text(label, style: HS.body(11, color: HS.textDim)),
      ],
    );
  }
}
