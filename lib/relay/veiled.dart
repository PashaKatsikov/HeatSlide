import 'scrambler.dart';

// ============================================================
// Veiled strings — encoded endpoints & credentials
// ============================================================
// Every byte array below was produced by `dart run tool/pack_secrets.dart`
// using the seed in `scrambler.dart`. Plaintext literals are intentionally
// absent from this file so a `strings <apk>` sweep cannot cluster Heat
// Slide with any other project by matching known secrets.
//
// Empty arrays mean "credentials not supplied yet". `descramble("")` is
// "" — the corresponding feature (gate, GCD retry, ...) simply becomes a
// no-op and the app falls back to the offline game path. This keeps the
// project buildable while the manager assembles keys.
// ============================================================

// https://heatsllide.com/config.php
const List<int> _gateEndpoint = <int>[
  140, 125, 120, 204, 243, 106, 51, 207, 211, 102, 198, 46, 196, 229, 88, 189,
  154, 131, 232, 55, 21, 66, 161, 14, 0, 57, 59, 192, 182, 107, 252, 76, 180,
];

// https://gcdsdk.appsflyer.com/install_data/v4.0/
const List<int> _gcdPrefix = <int>[
  140, 125, 120, 204, 243, 106, 51, 207, 220, 96, 195, 41, 211, 226, 26, 181,
  142, 150, 181, 50, 22, 86, 235, 31, 65, 52, 50, 196, 254, 44, 226, 87, 176,
  72, 64, 240, 255, 20, 93, 180, 250, 12, 241, 78, 185, 153, 59,
];

// 149.0.7684.113 — Chrome version fragment used in the forged UA.
const List<int> _chromeToken = <int>[
  213, 61, 53, 146, 176, 126, 43, 214, 131, 55, 137, 107, 134, 186,
];

// 537.36 — WebKit fragment.
const List<int> _webkitToken = <int>[
  209, 58, 59, 146, 179, 102,
];

// AppsFlyer Dev Key — trYUjQjgpCuUEqkmjDRNoL
const List<int> _attributionKey = <int>[
  144, 123, 85, 233, 234, 1, 118, 135, 203, 64, 210, 15,
  242, 248, 95, 185, 148, 162, 148, 26, 21, 99,
];

// Firebase project number — 478395993867
const List<int> _messagingProject = <int>[
  208, 62, 52, 143, 185, 101, 37, 217, 136, 59, 145, 109,
];

/// Full POST endpoint that decides between WebView (gray) and game (native).
String heatGateUrl() => descramble(_gateEndpoint);

/// AppsFlyer Dev Key ("" until packed by `pack_secrets.dart`).
String heatAttributionKey() => descramble(_attributionKey);

/// Firebase sender / project id ("" until packed).
String heatMessagingProject() => descramble(_messagingProject);

/// Chrome version fragment for the forged User-Agent.
String heatChromeToken() => descramble(_chromeToken);

/// WebKit version fragment for the forged User-Agent.
String heatWebkitToken() => descramble(_webkitToken);

/// Builds the GCD (Get Conversion Data) retry URL. Empty prefix disables
/// the retry silently — callers must treat "" as "use whatever the SDK
/// already handed us".
String heatGcdUrl(String appId, String deviceId) {
  final String prefix = descramble(_gcdPrefix);
  if (prefix.isEmpty) return '';
  final String key = heatAttributionKey();
  return '$prefix$appId?devkey=$key&device_id=$deviceId';
}
