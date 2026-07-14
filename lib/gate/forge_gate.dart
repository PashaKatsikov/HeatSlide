import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../assets.dart';
import '../bridge/insight.dart';
import '../relay/beacon_hub.dart';
import '../relay/magma_vault.dart';
import '../relay/pulse_guard.dart';
import '../relay/relay_gate.dart';
import '../relay/relay_reply.dart';
import '../relay/route_mode.dart';
import '../relay/track_herald.dart';
import '../screens/menu_screen.dart';
import '../theme.dart';
import 'offline_stage.dart';
import 'portal_stage.dart';
import 'push_flare.dart';

// ============================================================
// ForgeGate — loading screen + gray/native routing engine
// ============================================================
// The single startup screen. Paints the loading artwork (portrait or
// landscape) with a progress bar and animated "Loading..." caption
// while it resolves attribution and queries the gate, then routes to
// either the WebView (portal / gray) or the volcanic native game.
//
// Implements the state machine documented in
// .cursor/rules/android_gray_guide.md §"Gray Flow State Machine":
//
//   RouteMode.unknown  (first launch)  → _firstIgnition
//   RouteMode.portal   (returning web) → _resumePortal
//   RouteMode.native   (returning game)→ _resumeGame
//
// [FIRST-LAUNCH UX INVARIANT]
// If the device is offline on the very first launch — a paid install
// with wifi/mobile off — _firstIgnition short-circuits to OfflineStage
// BEFORE AppsFlyer is even initialised. The user sees the No-Wi-Fi
// screen instead of an app that hangs on the loading art. Retry
// rebuilds this whole widget so the pipeline starts from scratch.
// ============================================================

class ForgeGate extends StatefulWidget {
  const ForgeGate({
    super.key,
    required this.vault,
    required this.pulse,
    required this.herald,
    required this.gate,
    required this.beacon,
  });

  final MagmaVault vault;
  final PulseGuard pulse;
  final TrackHerald herald;
  final RelayGate gate;
  final BeaconHub beacon;

  @override
  State<ForgeGate> createState() => _ForgeGateState();
}

class _ForgeGateState extends State<ForgeGate>
    with SingleTickerProviderStateMixin {
  late final AnimationController _dotsCtrl;
  double _progress = 0.05;
  bool _routed = false;

  @override
  void initState() {
    super.initState();
    _dotsCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
    widget.beacon.onTokenRotated = _repostGate;
    Insight.screen('loading');
    _run();
  }

  @override
  void dispose() {
    widget.beacon.onTokenRotated = null;
    _dotsCtrl.dispose();
    super.dispose();
  }

  void _lift(double value) {
    if (mounted) setState(() => _progress = value);
  }

  Future<void> _run() async {
    await widget.beacon.boot();
    _lift(0.20);

    switch (widget.vault.readRoute()) {
      case RouteMode.native:
        await _resumeGame(initial: 0.4);
        break;
      case RouteMode.portal:
        await _resumePortal();
        break;
      case RouteMode.unknown:
        await _firstIgnition();
        break;
    }
  }

  Future<void> _firstIgnition() async {
    if (!await widget.pulse.hasSignal()) {
      _toOffline();
      return;
    }
    _lift(0.40);

    await widget.herald.kindle();
    await Future.wait<void>(<Future<void>>[
      widget.herald.awaitInstall(),
      widget.herald.awaitDeepLink(),
    ]);
    _lift(0.70);

    final RelayReply reply = await _askGate();
    if (reply.allowed && reply.hasDestination) {
      await widget.vault.writeRoute(RouteMode.portal);
      _lift(1.0);
      await _settle();
      _toPortal(reply.destination!);
    } else {
      await widget.vault.writeRoute(RouteMode.native);
      await _resumeGame(initial: 0.85);
    }
  }

  Future<void> _resumePortal() async {
    if (!await widget.pulse.hasSignal()) {
      _lift(1.0);
      _toOffline();
      return;
    }
    _lift(0.40);

    // A pending push URL (cold-tap) wins over everything.
    final String? pending = await widget.vault.takePendingLink();
    if (pending != null) {
      Insight.event('route_push_link');
      _lift(1.0);
      await _settle();
      _toPortal(pending);
      return;
    }

    final String? cached = await widget.vault.readPortalLink();

    await widget.herald.kindle();
    await Future.wait<void>(<Future<void>>[
      widget.herald.awaitInstall(seconds: 10),
      widget.herald.awaitDeepLink(),
    ]);
    _lift(0.70);

    final RelayReply reply = await _askGate();
    _lift(1.0);
    await _settle();

    if (reply.allowed && reply.hasDestination) {
      _toPortal(reply.destination!);
    } else if (cached != null && cached.isNotEmpty) {
      Insight.event('route_cached_link');
      _toPortal(cached);
    } else {
      _toOffline();
    }
  }

  Future<RelayReply> _askGate() async {
    final String locale = Platform.localeName.replaceAll('-', '_');
    final Map<String, dynamic> body = await widget.herald.composeGateBody(
      locale: locale,
      pushToken: widget.beacon.token,
    );
    Insight.identify(
      body['af_id']?.toString(),
      tags: {
        'af_status': body['af_status']?.toString() ?? '',
        'media_source': body['media_source']?.toString() ?? '',
        'campaign': body['campaign']?.toString() ?? '',
        'os': body['os']?.toString() ?? '',
        'locale': body['locale']?.toString() ?? '',
      },
    );
    return widget.gate.query(body);
  }

  void _repostGate(String token) async {
    final String locale = Platform.localeName.replaceAll('-', '_');
    final Map<String, dynamic> body = await widget.herald.composeGateBody(
      locale: locale,
      pushToken: token,
    );
    widget.gate.query(body);
  }

  Future<void> _settle() =>
      Future<void>.delayed(const Duration(milliseconds: 320));

  // ── Route helpers ──

  Future<void> _resumeGame({required double initial}) async {
    Insight.tag('run_mode', 'native');
    Insight.event('route_native');
    _lift(initial);
    await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    await _warmGameArt();
    _lift(1.0);
    await _settle();
    if (_routed || !mounted) return;
    _routed = true;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 520),
        pageBuilder: (_, _, _) => const MenuScreen(),
        transitionsBuilder: (_, anim, _, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  Future<void> _warmGameArt() async {
    for (final String path in <String>[
      ...A.backgrounds,
      ...kObjects.map((GameObject o) => o.asset),
    ]) {
      if (!mounted) return;
      try {
        await precacheImage(AssetImage(path), context);
      } catch (_) {}
    }
  }

  void _toPortal(String destination) {
    if (_routed || !mounted) return;
    _routed = true;
    Insight.tag('run_mode', 'web');
    Insight.event('route_web');
    if (widget.vault.shouldOfferPushInvite()) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => PushFlare(
            vault: widget.vault,
            beacon: widget.beacon,
            pulse: widget.pulse,
            destination: destination,
          ),
        ),
      );
    } else {
      // Classify returning users so notif_permission is never blank.
      Insight.tag(
        'notif_permission',
        widget.vault.isPushGranted()
            ? 'granted'
            : widget.vault.isPushBlockedByOs()
                ? 'os_denied'
                : 'snoozed',
      );
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => PortalStage(
            destination: destination,
            vault: widget.vault,
            beacon: widget.beacon,
            pulse: widget.pulse,
          ),
        ),
      );
    }
  }

  void _toOffline() {
    if (_routed || !mounted) return;
    _routed = true;
    Insight.event('route_offline');
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => OfflineStage(
          rebuild: (_) => ForgeGate(
            vault: widget.vault,
            pulse: widget.pulse,
            herald: widget.herald,
            gate: widget.gate,
            beacon: widget.beacon,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool landscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    final String bg = landscape ? A.horizontalLoading : A.verticalLoading;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFF0B0A0E),
        body: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Image.asset(bg, fit: BoxFit.cover),
            // Bottom vignette so the caption/bar stay legible.
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.center,
                  end: Alignment.bottomCenter,
                  colors: <Color>[Colors.transparent, Color(0xCC000000)],
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: EdgeInsets.only(
                  left: 30,
                  right: 30,
                  bottom: landscape ? 34 : 56,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    AnimatedBuilder(
                      animation: _dotsCtrl,
                      builder: (BuildContext context, _) {
                        final int n = (_dotsCtrl.value * 4).floor() % 4;
                        return Text(
                          'Loading${'.' * n}',
                          style: HS.heading(
                            landscape ? 20 : 22,
                            color: HS.ember,
                          ).copyWith(letterSpacing: 2.0),
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: landscape ? 460 : 340,
                      ),
                      child: _MoltenBar(value: _progress),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${(_progress * 100).round()}%',
                      style: HS.body(
                        13,
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MoltenBar extends StatelessWidget {
  const _MoltenBar({required this.value});

  final double value;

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
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints c) {
            return Align(
              alignment: Alignment.centerLeft,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOut,
                width: c.maxWidth * value.clamp(0.0, 1.0),
                decoration: BoxDecoration(
                  gradient: HS.lavaGradient,
                  borderRadius: BorderRadius.circular(9),
                  boxShadow: HS.glow(HS.lava, blur: 14, spread: 1),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
