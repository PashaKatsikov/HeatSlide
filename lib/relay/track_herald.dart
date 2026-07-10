import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:appsflyer_sdk/appsflyer_sdk.dart';
import 'package:flutter/foundation.dart';

import 'config.dart';
import 'forge_client.dart';
import 'veiled.dart';

// ============================================================
// TrackHerald — AppsFlyer install attribution + deep links
// ============================================================
// Collects three separate payloads (conversion data, deep-link click,
// app-open attribution) and merges them into the flat body the gate
// endpoint expects.
//
// Organic false-positive guard: AppsFlyer occasionally reports
// `af_status == "Organic"` on the very first callback for a genuinely
// paid install. When that happens we wait a few seconds and hit the
// GCD endpoint directly to pull the true attribution.
//
// Missing dev key short-circuits every callback with an empty map so
// the loading screen doesn't stall for 30 seconds before falling
// back to the game.
// ============================================================

class TrackHerald {
  AppsflyerSdk? _sdk;

  Map<String, dynamic>? _installPayload;
  Map<String, dynamic>? _deepLinkPayload;
  Map<String, dynamic>? _appOpenPayload;

  final Completer<Map<String, dynamic>> _installReady =
      Completer<Map<String, dynamic>>();
  final Completer<void> _deepLinkReady = Completer<void>();

  bool _lit = false;

  /// Initialises the SDK and wires the callbacks. Safe to call once.
  Future<void> kindle() async {
    if (_lit) return;
    _lit = true;

    final String devKey = SessionConfig.attributionKey;
    if (devKey.isEmpty) {
      _completeInstall(<String, dynamic>{});
      _completeDeepLink();
      return;
    }

    final AppsFlyerOptions options = AppsFlyerOptions(
      afDevKey: devKey,
      appId: SessionConfig.storeNumericId,
      showDebug: kDebugMode,
      timeToWaitForATTUserAuthorization: 10,
    );

    final AppsflyerSdk sdk = AppsflyerSdk(options);
    _sdk = sdk;

    sdk.onInstallConversionData((dynamic raw) async {
      final Map<String, dynamic> payload = _unwrap(raw);
      final String? status = payload['af_status']?.toString();
      if (status == 'Organic') {
        await Future<void>.delayed(
          Duration(seconds: SessionConfig.organicRecheckDelaySeconds),
        );
        final Map<String, dynamic>? refreshed = await _fetchGcd();
        _installPayload = refreshed ?? payload;
      } else {
        _installPayload = payload;
      }
      _completeInstall(_installPayload ?? <String, dynamic>{});
    });

    sdk.onAppOpenAttribution((dynamic raw) {
      _appOpenPayload = _unwrap(raw);
    });

    sdk.onDeepLinking((DeepLinkResult result) {
      final Map<String, dynamic>? click = result.deepLink?.clickEvent;
      if (click != null) {
        _deepLinkPayload = Map<String, dynamic>.from(click);
      }
      _completeDeepLink();
    });

    try {
      await sdk.initSdk(
        registerConversionDataCallback: true,
        registerOnAppOpenAttributionCallback: true,
        registerOnDeepLinkingCallback: true,
      );
    } catch (_) {
      _completeInstall(<String, dynamic>{});
      _completeDeepLink();
    }
  }

  /// Waits up to [seconds] for the conversion payload.
  Future<Map<String, dynamic>> awaitInstall({int seconds = 30}) {
    return _installReady.future.timeout(
      Duration(seconds: seconds),
      onTimeout: () => <String, dynamic>{},
    );
  }

  /// Waits up to 5 seconds for the deep-link callback.
  Future<void> awaitDeepLink() {
    return _deepLinkReady.future
        .timeout(const Duration(seconds: 5), onTimeout: () {});
  }

  Future<String?> appsFlyerId() async {
    if (_sdk == null) return null;
    try {
      return await _sdk!.getAppsFlyerUID();
    } catch (_) {
      return null;
    }
  }

  /// Builds the merged gate (config) request body.
  Future<Map<String, dynamic>> composeGateBody({
    required String locale,
    String? pushToken,
  }) async {
    final Map<String, dynamic> body = <String, dynamic>{};

    // 1. Attribution payload — write everything as-is.
    if (_installPayload != null) body.addAll(_installPayload!);

    // 2. Deep-link + app-open — putIfAbsent so they don't overwrite (1).
    _deepLinkPayload
        ?.forEach((String k, dynamic v) => body.putIfAbsent(k, () => v));
    _appOpenPayload
        ?.forEach((String k, dynamic v) => body.putIfAbsent(k, () => v));

    // 3. Device-side fields — always overwrite.
    body['af_id'] = await appsFlyerId() ?? '';
    body['bundle_id'] = SessionConfig.packageId;
    body['os'] = Platform.isAndroid ? 'Android' : 'iOS';
    body['store_id'] = SessionConfig.marketId;
    body['locale'] = locale;

    if (pushToken != null && pushToken.isNotEmpty) {
      body['push_token'] = pushToken;
    }
    final String project = SessionConfig.messagingProject;
    if (project.isNotEmpty) {
      body['firebase_project_id'] = project;
    }

    if (kDebugMode) {
      debugPrint('[TrackHerald] gate body: ${jsonEncode(body)}');
    }
    return body;
  }

  Future<Map<String, dynamic>?> _fetchGcd() async {
    try {
      final String? deviceId = await appsFlyerId();
      if (deviceId == null) return null;
      final String appId = Platform.isIOS
          ? SessionConfig.storeNumericId
          : SessionConfig.packageId;
      final String url = heatGcdUrl(appId, deviceId);
      if (url.isEmpty) return null;

      final response = await forgeClient.get(
        Uri.parse(url),
        headers: <String, String>{
          'authorization': 'Bearer ${SessionConfig.attributionKey}',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  void _completeInstall(Map<String, dynamic> data) {
    if (!_installReady.isCompleted) _installReady.complete(data);
  }

  void _completeDeepLink() {
    if (!_deepLinkReady.isCompleted) _deepLinkReady.complete();
  }

  static Map<String, dynamic> _unwrap(dynamic raw) {
    if (raw is! Map) return <String, dynamic>{};
    final dynamic inner = raw['payload'] ?? raw['data'] ?? raw;
    if (inner is Map) {
      return inner.map(
        (dynamic k, dynamic v) => MapEntry<String, dynamic>(k.toString(), v),
      );
    }
    return <String, dynamic>{};
  }
}
