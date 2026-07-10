import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';

// ============================================================
// PulseGuard — connectivity probe
// ============================================================
// The plugin's adapter list alone is not enough: captive portals
// and VPN handshakes report "connected" while the device has no
// real internet. A DNS lookup with a generous 7-second timeout
// separates "wire is up" from "packets actually flow".
//
// Whitelist covers every result that is real internet, including
// vpn / bluetooth-tether / "other" — see gray_part_pitfalls.md §3.
// ============================================================

class PulseGuard {
  PulseGuard({Connectivity? connectivity})
      : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  static const Set<ConnectivityResult> _liveAdapters = <ConnectivityResult>{
    ConnectivityResult.wifi,
    ConnectivityResult.mobile,
    ConnectivityResult.ethernet,
    ConnectivityResult.vpn,
    ConnectivityResult.bluetooth,
    ConnectivityResult.other,
  };

  /// True when at least one live adapter is up AND a DNS probe succeeds.
  Future<bool> hasSignal() async {
    final List<ConnectivityResult> states =
        await _connectivity.checkConnectivity();
    final bool anyLive = states.any(_liveAdapters.contains);
    if (!anyLive) return false;

    try {
      // 7-second timeout: real "no route" cases throw SocketException
      // immediately, so the longer timeout only helps slow-DNS scenarios
      // like a fresh VPN tunnel.
      final List<InternetAddress> probe = await InternetAddress.lookup(
        'cloudflare.com',
      ).timeout(const Duration(seconds: 7));
      return probe.isNotEmpty && probe.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Stream<List<ConnectivityResult>> get changes =>
      _connectivity.onConnectivityChanged;
}
