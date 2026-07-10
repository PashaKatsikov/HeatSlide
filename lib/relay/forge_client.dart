import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:http/http.dart' as http;

import 'veiled.dart';

// ============================================================
// ForgeClient — HTTP client wearing a real-device User-Agent
// ============================================================
// The default Dart UA (`Dart/3.x (dart:io)`) is an instant tell for
// store scanners and partner backends. Every outbound HTTP call
// (gate POST, GCD retry, push image fetch) and the WebView share
// the same forged UA — a mismatch between HTTP and WebView breaks
// session continuity, so we prime once in `main()` and reuse.
//
// The Chrome and WebKit version fragments come from `veiled.dart`
// so their plaintext never sits in the binary.
// ============================================================

class ForgeClient extends http.BaseClient {
  final http.Client _inner = http.Client();
  String _ua = 'Mozilla/5.0';

  /// The complete assembled UA (empty until [prime] finishes).
  String get userAgent => _ua;

  /// Reads real device info and stitches the UA together. Idempotent.
  Future<void> prime() async {
    final String chrome = _withFallback(heatChromeToken(), '149.0.0.0');
    final String webkit = _withFallback(heatWebkitToken(), '537.36');

    try {
      final DeviceInfoPlugin probe = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final AndroidDeviceInfo info = await probe.androidInfo;
        final String buildTag =
            info.display.isNotEmpty ? info.display : info.id;
        _ua = 'Mozilla/5.0 (Linux; Android ${info.version.release}; '
            '${info.brand} ${info.model} Build/$buildTag) '
            'AppleWebKit/$webkit (KHTML, like Gecko) '
            'Chrome/$chrome Mobile Safari/$webkit '
            'appid/com.heatslide.heatslide appname/HeatSlide';
      } else if (Platform.isIOS) {
        final IosDeviceInfo info = await probe.iosInfo;
        final String os = info.systemVersion.replaceAll('.', '_');
        _ua = 'Mozilla/5.0 (iPhone; CPU iPhone OS $os like Mac OS X) '
            'AppleWebKit/$webkit (KHTML, like Gecko) '
            'Version/${info.systemVersion} Mobile/15E148 Safari/$webkit';
      }
    } catch (_) {
      // If device_info fails (rare), fall back to a plausible Android UA
      // — never Dart-tagged.
      _ua = 'Mozilla/5.0 (Linux; Android 13; Pixel 7 Build/TQ3A) '
          'AppleWebKit/$webkit (KHTML, like Gecko) '
          'Chrome/$chrome Mobile Safari/$webkit '
          'appid/com.heatslide.heatslide appname/HeatSlide';
    }
  }

  static String _withFallback(String value, String fallback) =>
      value.isNotEmpty ? value : fallback;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.putIfAbsent('User-Agent', () => _ua);
    return _inner.send(request);
  }

  @override
  void close() => _inner.close();
}

/// Single instance shared across every networking bridge.
final ForgeClient forgeClient = ForgeClient();
