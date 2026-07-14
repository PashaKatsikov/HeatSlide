import 'package:clarity_flutter/clarity_flutter.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'bridge/insight.dart';
import 'gate/forge_gate.dart';
import 'relay/beacon_hub.dart';
import 'relay/forge_client.dart';
import 'relay/magma_vault.dart';
import 'relay/pulse_guard.dart';
import 'relay/relay_gate.dart';
import 'relay/track_herald.dart';
import 'storage.dart';
import 'theme.dart';

// ============================================================
// main — Heat Slide bootstrap
// ============================================================
// Wiring order (do NOT rearrange — order matters):
//   1. WidgetsFlutterBinding      — required before any plugin call.
//   2. GameStorage.init           — preloads the game's SharedPreferences
//                                    so the native menu can query records
//                                    without an await in build.
//   3. Firebase.initializeApp     — wrapped in try/catch; the app must
//                                    still boot when google-services.json
//                                    is not present yet.
//   4. Orientation whitelist      — the loading screen and WebView need
//                                    every orientation. The game locks
//                                    back to portrait inside ForgeGate.
//   5. forgeClient.prime()        — builds the forged device UA BEFORE
//                                    any bridge sends a request.
//   6. MagmaVault.warmUp          — reads persisted route state into
//                                    memory so ForgeGate can decide the
//                                    next screen synchronously.
//   7. Bridges are constructed but not booted here — BeaconHub.boot()
//                                    and TrackHerald.kindle() fire from
//                                    inside ForgeGate once the UI is up.
// ============================================================

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Native game storage (records, best score) — always available even
  // if the gray-flow bridges fail to initialise. This keeps the white
  // (game) path working with zero network.
  await GameStorage.instance.init();

  // Firebase + App Check are optional until credentials are supplied.
  try {
    await Firebase.initializeApp();
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kDebugMode
          ? const AndroidDebugProvider()
          : const AndroidPlayIntegrityProvider(),
    );
  } catch (_) {}

  await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
  ));

  await forgeClient.prime();

  final MagmaVault vault = MagmaVault();
  await vault.warmUp();

  final PulseGuard pulse = PulseGuard();
  final TrackHerald herald = TrackHerald();
  final RelayGate gate = RelayGate(vault);
  final BeaconHub beacon = BeaconHub(vault);

  runApp(ClarityWidget(
    clarityConfig: Insight.config,
    app: HeatSlideApp(
      vault: vault,
      pulse: pulse,
      herald: herald,
      gate: gate,
      beacon: beacon,
    ),
  ));
}

class HeatSlideApp extends StatelessWidget {
  const HeatSlideApp({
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
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Heat Slide',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: HS.obsidian,
        colorScheme: ColorScheme.fromSeed(
          seedColor: HS.lava,
          brightness: Brightness.dark,
        ),
        fontFamily: 'Roboto',
      ),
      home: ForgeGate(
        vault: vault,
        pulse: pulse,
        herald: herald,
        gate: gate,
        beacon: beacon,
      ),
    );
  }
}
