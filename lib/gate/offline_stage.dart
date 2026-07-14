import 'package:flutter/material.dart';

import '../assets.dart';
import '../bridge/insight.dart';
import 'lava_pill.dart';

// ============================================================
// OfflineStage — "No connection" screen
// ============================================================
// Shown when the device has no reachable network. Uses the orientation-
// aware "Nowifi" artwork from Heat_Slide_additional_assets and overlays
// a Retry pill.
//
// [SAFE-AREA POLICY]
// Per the client brief, this screen deliberately does NOT wrap the tree
// in a SafeArea in landscape. The camera cutout is on the SHORT edge in
// landscape on the phones we ship for, and adding a `SafeArea` there
// would offset the horizontal center of the pill and produce a visible
// button drift relative to the background artwork. Portrait still lets
// SafeArea handle the status bar naturally via Column layout.
// ============================================================

class OfflineStage extends StatefulWidget {
  const OfflineStage({super.key, required this.rebuild});

  /// Builds the screen to swap back to when the user taps Retry.
  final WidgetBuilder rebuild;

  @override
  State<OfflineStage> createState() => _OfflineStageState();
}

class _OfflineStageState extends State<OfflineStage> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    Insight.screen('offline');
  }

  Future<void> _retry() async {
    Insight.event('offline_retry');
    if (_busy) return;
    setState(() => _busy = true);
    // Small delay so the spinner state is perceptible; also gives the
    // OS a moment to bring up wifi/mobile if the user just toggled it.
    await Future<void>.delayed(const Duration(milliseconds: 550));
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: widget.rebuild),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Size size = MediaQuery.of(context).size;
    final bool landscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    final String bg = landscape ? A.horizontalNoWifi : A.verticalNoWifi;

    // Button widths tuned so the pill sits well inside the artwork's
    // central card in both orientations. Landscape uses ≈ 36% of width;
    // portrait uses ≈ 60% clamped so it never gets too big on tablets.
    final double portraitWidth = (size.width * 0.60).clamp(220.0, 380.0);
    final double landscapeWidth = (size.width * 0.36).clamp(200.0, 340.0);
    final double buttonWidth = landscape ? landscapeWidth : portraitWidth;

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
          // Soft bottom vignette to keep the button readable regardless
          // of how the artwork ends.
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.center,
                end: Alignment.bottomCenter,
                colors: <Color>[Colors.transparent, Color(0x88000000)],
              ),
            ),
          ),
          // Button — horizontally centered from the raw screen edges
          // (no SafeArea) so the pill sits exactly on the artwork's
          // horizontal midline in both orientations.
          Positioned(
            left: 0,
            right: 0,
            bottom: size.height * (landscape ? 0.08 : 0.09),
            child: Center(
              child: _busy
                  ? const SizedBox(
                      width: 34,
                      height: 34,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        valueColor:
                            AlwaysStoppedAnimation<Color>(Color(0xFFFFB347)),
                      ),
                    )
                  : LavaPillButton(
                      label: 'Retry',
                      width: buttonWidth,
                      compact: landscape,
                      onTap: _retry,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
