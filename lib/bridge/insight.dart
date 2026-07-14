import 'package:clarity_flutter/clarity_flutter.dart';

import '../env/insight_env.dart';

// ============================================================
// Insight — crash-safe facade over Microsoft Clarity
// ============================================================
// Session replay captures the native Flutter surface (loading screen,
// push-invite, game, and the WebView container). Custom events answer
// "where did the user drop off?" for every paid install.
//
// ALL calls are guarded: a Clarity failure must never crash the gray
// flow. Never call the Clarity SDK directly — always go through here.
// ============================================================

class Insight {
  const Insight._();

  static ClarityConfig get config => ClarityConfig(
        projectId: kClarityProjectId,
        logLevel: LogLevel.None,
      );

  /// Group the session by AppsFlyer id + attach attribution tags.
  /// No-op on empty id so a missing af_id never wipes a good user id.
  static void identify(String? aid, {Map<String, String> tags = const {}}) {
    if (aid != null && aid.isNotEmpty) {
      _guard(() => Clarity.setCustomUserId(_clip(aid, 255)));
      tag('aid', aid);
    }
    tags.forEach(tag);
  }

  /// Records a native screen: sets the label AND emits a stable
  /// per-screen event so the funnel knows which screen was entered.
  static void screen(String name) {
    screenName(name);
    event('screen_$name');
  }

  /// Sets the current screen label + mirrors it into the persistent
  /// `last_screen` tag (Clarity keeps the LAST value, so filtering by
  /// last_screen shows the exact drop-off screen).
  static void screenName(String name) => _guard(() {
        Clarity.setCurrentScreenName(_clip(name, 255));
        Clarity.setCustomTag('last_screen', _clip(name, 255));
      });

  /// Fires a custom event (high-cardinality values go into tags).
  static void event(String name) =>
      _guard(() => Clarity.sendCustomEvent(_clip(name, 254)));

  /// Attaches a key/value tag to the current session. Empty values are
  /// silently dropped to avoid polluting the dashboard.
  static void tag(String key, String value) {
    if (value.isEmpty) return;
    _guard(() => Clarity.setCustomTag(key, _clip(value, 255)));
  }

  // ── internals ──

  static String _clip(String v, int max) =>
      v.length <= max ? v : v.substring(0, max);

  static void _guard(void Function() body) {
    try {
      body();
    } catch (_) {}
  }
}
