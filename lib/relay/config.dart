import 'legal.dart';
import 'veiled.dart';

// ============================================================
// SessionConfig — the app's single source of truth for
// identity, resolved credentials, and timing knobs.
// ============================================================
// Identity values live here as plaintext (they appear in the
// AndroidManifest and Play Console listing anyway). Everything
// sensitive resolves lazily through `veiled.dart` so plaintext
// never lands in the binary.
// ============================================================

class SessionConfig {
  SessionConfig._();

  // ─────────────────────────────────────────────────────────
  // Identity
  // ─────────────────────────────────────────────────────────
  // packageId must be identical to:
  //   • android/app/build.gradle.kts → applicationId + namespace
  //   • android/app/src/main/kotlin/**/HeatSlideActivity.kt package
  //   • android/app/google-services.json → package_name  (once added)
  //
  // marketId is the value sent to the gate as `store_id`. Android:
  // identical to packageId. iOS builds would prefix the numeric App
  // Store id with "id" — Heat Slide is Android-only, so we leave the
  // numeric id blank.
  static const String packageId = 'com.heatslide.heatslide';
  static const String marketId = 'com.heatslide.heatslide';
  static const String displayName = 'Heat Slide';
  static const String storeNumericId = ''; // Android-only project.

  // ─────────────────────────────────────────────────────────
  // Resolved endpoints & credentials — via veiled.dart.
  // ─────────────────────────────────────────────────────────
  static String get gateUrl => heatGateUrl();
  static String get attributionKey => heatAttributionKey();
  static String get messagingProject => heatMessagingProject();

  // ─────────────────────────────────────────────────────────
  // Public URLs — non-sensitive; used by the game menu.
  // ─────────────────────────────────────────────────────────
  static const String privacyUrl = heatPrivacyUrl;
  static const String supportUrl = heatSupportUrl;
  static const String siteUrl = heatSiteUrl;

  // ─────────────────────────────────────────────────────────
  // Timing knobs
  // ─────────────────────────────────────────────────────────
  // Push invite re-prompt cooldown after "Skip" (3 days per TZ).
  static const int pushInviteCooldownSeconds = 3 * 24 * 60 * 60;

  // Delay before retrying attribution via GCD when the first
  // conversion callback reports a (possibly false) Organic status.
  static const int organicRecheckDelaySeconds = 5;

  // Push channel id — MUST match the meta-data value declared in
  // AndroidManifest.xml → default_notification_channel_id.
  static const String pushChannelId = 'hs_lava_alerts';
  static const String pushChannelName = 'Heat Slide alerts';
  static const String pushChannelDesc = 'Latest volcanic promos & updates';
  static const String pushIconRes = '@drawable/ic_notify_flame';

  // Bridge name used by the WebView file chooser (matches the
  // Kotlin side in HeatSlideActivity.kt).
  static const String mediaPickChannel = 'heatslide/media_pick';
}
