import 'package:flutter/material.dart';

import '../assets.dart';
import '../bridge/insight.dart';
import '../relay/config.dart';
import '../relay/magma_vault.dart';
import '../relay/beacon_hub.dart';
import '../relay/pulse_guard.dart';
import 'lava_pill.dart';
import 'portal_stage.dart';

// ============================================================
// PushFlare — notification opt-in promo (Accept / Skip)
// ============================================================
// Shown once before the WebView (gray mode) when notification permission
// has not been granted and the OS hasn't hard-blocked it. Accept fires
// the system permission dialog; Skip arms a 3-day cooldown per TZ.
// Either action forwards into the WebView.
//
// [SAFE-AREA POLICY]
// This screen intentionally does NOT wrap in a SafeArea. Landscape
// cutouts on Android sit on the SHORT edge, so a SafeArea would offset
// the horizontal center of the pill relative to the background artwork,
// making Accept/Skip look shifted off-axis. The buttons stack in the
// bottom center of the raw screen, matching the artwork's central card.
// ============================================================

class PushFlare extends StatefulWidget {
  const PushFlare({
    super.key,
    required this.vault,
    required this.beacon,
    required this.pulse,
    required this.destination,
  });

  final MagmaVault vault;
  final BeaconHub beacon;
  final PulseGuard pulse;
  final String destination;

  @override
  State<PushFlare> createState() => _PushFlareState();
}

class _PushFlareState extends State<PushFlare> {
  @override
  void initState() {
    super.initState();
    Insight.screen('push_invite');
  }

  Future<void> _accept(BuildContext context) async {
    Insight.event('push_invite_accept');
    final bool granted = await widget.beacon.requestSystemPermission();
    Insight.tag('notif_permission', granted ? 'granted' : 'denied');
    Insight.event(granted ? 'push_granted' : 'push_denied');
    if (!granted) {
      await widget.vault.writeInviteCooldown(_cooldownTarget());
    }
    if (context.mounted) _forward(context);
  }

  Future<void> _skip(BuildContext context) async {
    Insight.event('push_invite_skip');
    Insight.tag('notif_permission', 'skipped');
    await widget.vault.writeInviteCooldown(_cooldownTarget());
    if (context.mounted) _forward(context);
  }

  int _cooldownTarget() =>
      DateTime.now().millisecondsSinceEpoch ~/ 1000 +
      SessionConfig.pushInviteCooldownSeconds;

  void _forward(BuildContext context) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => PortalStage(
          destination: widget.destination,
          vault: widget.vault,
          beacon: widget.beacon,
          pulse: widget.pulse,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Size size = MediaQuery.of(context).size;
    final bool landscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    final String bg =
        landscape ? A.horizontalNotifications : A.verticalNotifications;

    final double acceptWidth = landscape
        ? (size.width * 0.36).clamp(220.0, 360.0)
        : (size.width * 0.68).clamp(240.0, 420.0);
    final double skipWidth = landscape
        ? (size.width * 0.28).clamp(180.0, 300.0)
        : (size.width * 0.55).clamp(200.0, 360.0);

    return Scaffold(
      backgroundColor: const Color(0xFF0B0A0E),
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Image.asset(
            bg,
            fit: BoxFit.cover,
            width: size.width,
            height: size.height,
          ),
          // Soft bottom vignette to guarantee button contrast regardless
          // of the background's lower half.
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.center,
                end: Alignment.bottomCenter,
                colors: <Color>[Colors.transparent, Color(0x99000000)],
              ),
            ),
          ),
          // Actions — centered from the raw edges of the screen. No
          // SafeArea in either orientation so the horizontal midline
          // stays aligned with the artwork.
          Positioned(
            left: 0,
            right: 0,
            bottom: size.height * (landscape ? 0.06 : 0.08),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  LavaPillButton(
                    label: 'Accept',
                    width: acceptWidth,
                    compact: landscape,
                    onTap: () => _accept(context),
                  ),
                  SizedBox(height: landscape ? 10 : 14),
                  EmberSkipButton(
                    label: 'Skip',
                    width: skipWidth,
                    compact: landscape,
                    onTap: () => _skip(context),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
