import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'route_mode.dart';

// ============================================================
// MagmaVault — persistent state for the gray shell
// ============================================================
// Plain flags live in SharedPreferences; URLs live in secure
// storage. Prefs keys are intentionally neutral so a
// `getSharedPreferences()` dump doesn't reveal intent.
// ============================================================

class MagmaVault {
  MagmaVault({FlutterSecureStorage? secure})
      : _secure = secure ?? const FlutterSecureStorage();

  // Neutral key names — no "webview", "gate", "gray" in plaintext.
  static const String _kRoute = 'hs_route_v1';
  static const String _kPortalLink = 'hs_pl_v1';
  static const String _kPortalStale = 'hs_pt_v1';
  static const String _kInviteCooldown = 'hs_inv_until';
  static const String _kPushGranted = 'hs_push_ok';
  static const String _kPushLockedOs = 'hs_push_lock';
  static const String _kPendingLink = 'hs_pending_v1';

  late final SharedPreferences _prefs;
  final FlutterSecureStorage _secure;

  Future<void> warmUp() async {
    _prefs = await SharedPreferences.getInstance();
  }

  // ── Route decision ──
  RouteMode readRoute() => RouteMode.decode(_prefs.getString(_kRoute));

  Future<void> writeRoute(RouteMode mode) =>
      _prefs.setString(_kRoute, mode.encode());

  // ── Cached portal URL (encrypted) ──
  Future<String?> readPortalLink() => _secure.read(key: _kPortalLink);

  Future<void> writePortalLink(String link) =>
      _secure.write(key: _kPortalLink, value: link);

  // ── Portal URL expiry ──
  int? readPortalStaleAt() => _prefs.getInt(_kPortalStale);

  Future<void> writePortalStaleAt(int unixSeconds) =>
      _prefs.setInt(_kPortalStale, unixSeconds);

  bool isPortalStale() {
    final int? staleAt = readPortalStaleAt();
    if (staleAt == null) return true;
    return _nowSeconds() >= staleAt;
  }

  // ── Push permission state ──
  bool isPushGranted() => _prefs.getBool(_kPushGranted) ?? false;

  Future<void> markPushGranted(bool value) =>
      _prefs.setBool(_kPushGranted, value);

  /// True once the OS-level dialog has been denied. On modern Android the
  /// dialog will not appear again, so the invite screen must stop showing.
  bool isPushBlockedByOs() => _prefs.getBool(_kPushLockedOs) ?? false;

  Future<void> markPushBlockedByOs() =>
      _prefs.setBool(_kPushLockedOs, true);

  int? readInviteCooldown() => _prefs.getInt(_kInviteCooldown);

  Future<void> writeInviteCooldown(int unixSeconds) =>
      _prefs.setInt(_kInviteCooldown, unixSeconds);

  /// Should we show the push-invite promo before the WebView?
  bool shouldOfferPushInvite() {
    if (isPushGranted()) return false;
    if (isPushBlockedByOs()) return false;
    final int? until = readInviteCooldown();
    if (until == null) return true;
    return _nowSeconds() >= until;
  }

  // ── One-time push link (arrives via cold-tap; consumed on next boot) ──
  Future<void> stashPendingLink(String? link) async {
    if (link == null) {
      await _secure.delete(key: _kPendingLink);
    } else {
      await _secure.write(key: _kPendingLink, value: link);
    }
  }

  Future<String?> takePendingLink() async {
    final String? link = await _secure.read(key: _kPendingLink);
    if (link != null) await _secure.delete(key: _kPendingLink);
    return link;
  }

  static int _nowSeconds() =>
      DateTime.now().millisecondsSinceEpoch ~/ 1000;
}
