import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../relay/beacon_hub.dart';
import '../relay/config.dart';
import '../relay/forge_client.dart';
import '../relay/magma_vault.dart';
import '../relay/pulse_guard.dart';
import 'offline_stage.dart';

// ============================================================
// PortalStage — full-screen WebView (gray content)
// ============================================================
// Hosts the destination URL with the forged device UA, both
// orientations, immersive system UI, external-scheme hand-off,
// redirect-loop recovery, live connectivity monitoring, warm push
// URL loading, file uploads, third-party cookies, media autoplay
// and the safe-area / keyboard JS shims.
//
// [SAFE-AREA POLICY]
// This is the ONE screen that MUST honour SafeArea in landscape —
// the WebView must not extend under the camera cutout. We use
// `SafeArea(bottom: false, ...)` around the WebViewWidget so:
//   • top (portrait) or side (landscape) gutter for the cutout
//   • bottom stays flush (the keyboard is handled by JS scroll,
//     not by a Scaffold inset).
// ============================================================

class PortalStage extends StatefulWidget {
  const PortalStage({
    super.key,
    required this.destination,
    required this.vault,
    required this.beacon,
    required this.pulse,
  });

  final String destination;
  final MagmaVault vault;
  final BeaconHub beacon;
  final PulseGuard pulse;

  @override
  State<PortalStage> createState() => _PortalStageState();
}

class _PortalStageState extends State<PortalStage>
    with WidgetsBindingObserver {
  late final WebViewController _web;
  bool _spinner = true;
  bool _offlineShown = false;
  String? _lastMainFrame;
  int _redirectRetries = 0;
  Timer? _offlineDebounce;
  StreamSubscription<List<ConnectivityResult>>? _connSub;

  static final MethodChannel _pickerChannel =
      MethodChannel(SessionConfig.mediaPickChannel);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    _goImmersive();
    _wireWebView();

    // Live push URL delivery (warm taps only) — reloads the WebView.
    widget.beacon.onLink = (String link) {
      if (mounted) _web.loadRequest(Uri.parse(link));
    };

    // Connectivity drop → offline screen, with a 700 ms debounce to
    // absorb VPN reconnect flicker (see gray_part_pitfalls.md §3).
    _connSub = widget.pulse.changes.listen((List<ConnectivityResult> r) {
      final bool allNone = r.isNotEmpty &&
          r.every((ConnectivityResult e) => e == ConnectivityResult.none);
      if (!allNone) {
        _offlineDebounce?.cancel();
        return;
      }
      _offlineDebounce?.cancel();
      _offlineDebounce = Timer(const Duration(milliseconds: 700), () {
        _openOffline();
      });
    });
  }

  void _goImmersive() {
    // Hide system bars entirely — the keyboard is handled by JS scroll,
    // so we don't need the window to physically resize.
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _goImmersive();
  }

  void _wireWebView() {
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(forgeClient.userAgent)
      ..setBackgroundColor(Colors.black)
      ..enableZoom(false)
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted: (_) {
          if (mounted) setState(() => _spinner = true);
        },
        onPageFinished: (_) {
          if (mounted) setState(() => _spinner = false);
          _redirectRetries = 0;
          _injectSafeAreaKill();
          _injectKeyboardScroll();
        },
        onWebResourceError: (WebResourceError err) {
          if (err.isForMainFrame != true) return;

          // Cover the WebView with our spinner immediately so the native
          // "err_name_not_resolved" page is never visible even briefly.
          if (mounted) setState(() => _spinner = true);

          final String desc = err.description.toLowerCase();
          final bool loop = desc.contains('too_many_redirects') ||
              desc.contains('too many redirects') ||
              err.errorCode == -1007 ||
              err.errorCode == -9;
          if (loop && _lastMainFrame != null && _redirectRetries < 3) {
            _redirectRetries++;
            _web.loadRequest(Uri.parse(_lastMainFrame!));
            return;
          }

          final bool dnsOrDisconnect =
              desc.contains('name_not_resolved') ||
                  desc.contains('err_name_not_resolved') ||
                  desc.contains('internet_disconnected') ||
                  desc.contains('network_changed') ||
                  err.errorCode == -105 || // ERR_NAME_NOT_RESOLVED
                  err.errorCode == -106 || // ERR_INTERNET_DISCONNECTED
                  err.errorCode == -21;    // ERR_NETWORK_CHANGED

          if (dnsOrDisconnect) {
            _openOffline();
          } else {
            _guardOffline();
          }
        },
        onNavigationRequest: (NavigationRequest req) {
          final Uri? uri = Uri.tryParse(req.url);
          if (uri == null) return NavigationDecision.prevent;
          const Set<String> inApp = <String>{
            'http',
            'https',
            'about',
            'data',
            'blob',
          };
          if (inApp.contains(uri.scheme)) {
            if (req.isMainFrame) _lastMainFrame = req.url;
            return NavigationDecision.navigate;
          }
          _openExternally(uri);
          return NavigationDecision.prevent;
        },
      ));

    _tuneAndroid();
    _web.loadRequest(Uri.parse(widget.destination));
  }

  void _tuneAndroid() {
    if (!Platform.isAndroid) return;
    if (_web.platform is! AndroidWebViewController) return;
    final AndroidWebViewController a =
        _web.platform as AndroidWebViewController;

    // Inline autoplay (no tap-to-start on the site's <video> tags).
    a.setMediaPlaybackRequiresUserGesture(false);

    // Auto-grant DRM / MIDI-sysex / camera / microphone requests so
    // partner video streams and form fields work without a modal.
    a.setOnPlatformPermissionRequest(
      (PlatformWebViewPermissionRequest req) => req.grant(),
    );

    // <input type="file"> → native chooser via MethodChannel.
    a.setOnShowFileSelector(_chooseFiles);

    // Third-party cookies for OAuth / payment providers.
    final AndroidWebViewCookieManager cookies = AndroidWebViewCookieManager(
      AndroidWebViewCookieManagerCreationParams
          .fromPlatformWebViewCookieManagerCreationParams(
        const PlatformWebViewCookieManagerCreationParams(),
      ),
    );
    cookies.setAcceptThirdPartyCookies(a, true);
  }

  Future<List<String>> _chooseFiles(FileSelectorParams params) async {
    try {
      final List<Object?>? picked =
          await _pickerChannel.invokeMethod<List<Object?>>('pick', <String, Object>{
        'multiple': params.mode == FileSelectorMode.openMultiple,
        'mimeTypes': params.acceptTypes
            .where((String t) => t.trim().isNotEmpty)
            .toList(),
      });
      if (picked == null) return const <String>[];
      return picked.whereType<String>().toList();
    } catch (_) {
      return const <String>[];
    }
  }

  Future<void> _openExternally(Uri uri) async {
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  // Probe-then-show: used only for transient WebView errors.
  Future<void> _guardOffline() async {
    if (_offlineShown) return;
    final bool online = await widget.pulse.hasSignal();
    if (online) return;
    _openOffline();
  }

  // Immediately swap to the offline screen. Retry rebuilds the WebView
  // at the last known main-frame URL so a session isn't lost.
  void _openOffline() {
    if (_offlineShown || !mounted) return;
    _offlineShown = true;
    final String current = _lastMainFrame ?? widget.destination;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => OfflineStage(
          rebuild: (_) => PortalStage(
            destination: current,
            vault: widget.vault,
            beacon: widget.beacon,
            pulse: widget.pulse,
          ),
        ),
      ),
    );
  }

  // Scrolls focused inputs above the keyboard. `behavior: 'auto'` (not
  // 'smooth') to avoid fighting the keyboard animation — see
  // gray_part_pitfalls.md §3 keyboard-jitter fix.
  void _injectKeyboardScroll() {
    _web.runJavaScript(r'''
(function(){
  if (window.__hsKbFix) return; window.__hsKbFix = true;
  function isField(el){return el&&(el.tagName==='INPUT'||el.tagName==='TEXTAREA'||el.isContentEditable);}
  function bring(){
    var el=document.activeElement; if(!isField(el))return;
    var vp=window.visualViewport;
    if(vp){
      var r=el.getBoundingClientRect(); var bottom=vp.offsetTop+vp.height;
      if(r.bottom>bottom-20||r.top<vp.offsetTop){el.scrollIntoView({behavior:'auto',block:'nearest'});}
    } else { el.scrollIntoView({behavior:'auto',block:'nearest'}); }
  }
  document.addEventListener('focusin',function(e){ if(isField(e.target)) setTimeout(bring,350); });
  if(window.visualViewport){
    var prev=window.visualViewport.height;
    window.visualViewport.addEventListener('resize',function(){
      var h=window.visualViewport.height; if(h<prev) setTimeout(bring,120); prev=h;
    });
  }
})();
''');
  }

  // Zeros the site's --safe-area-inset-* variables so notched Android
  // devices don't get white bars. Only touches padding-top of KNOWN
  // decorative header classes — never html/body/#app/#root (that would
  // squash the partner site's own gutters — see
  // .cursor/rules/webview_safe_area_injection.mdc).
  void _injectSafeAreaKill() {
    _web.runJavaScript(r'''
(function(){
  if(window.__hsSa) return; window.__hsSa=true;
  var ID='__hs_sa';
  var CSS=':root{'
    +'--safe-area-inset-top:0px!important;--safe-area-inset-right:0px!important;'
    +'--safe-area-inset-bottom:0px!important;--safe-area-inset-left:0px!important;'
    +'--sat:0px!important;--sar:0px!important;--sab:0px!important;--sal:0px!important;'
    +'--safe-top:0px!important;--safe-bottom:0px!important;'
    +'--safe-left:0px!important;--safe-right:0px!important;}'
    +'.gameview-mobile-header,.app-header,.js-safe-top{padding-top:0!important;margin-top:0!important;}';
  function kbOpen(){ if(!window.visualViewport)return false; return window.visualViewport.height<window.innerHeight*0.75; }
  function apply(){
    if(kbOpen())return;
    var head=document.head||document.documentElement; if(!head)return;
    var m=document.querySelector('meta[name="viewport"]');
    if(m && !/viewport-fit\s*=\s*contain/i.test(m.getAttribute('content')||'')){
      var c=(m.getAttribute('content')||'').replace(/,?\s*viewport-fit\s*=\s*\w+/ig,'').trim();
      m.setAttribute('content', c+(c?', ':'')+'viewport-fit=contain');
    }
    var s=document.getElementById(ID);
    if(!s){ s=document.createElement('style'); s.id=ID; head.appendChild(s); }
    if(s.textContent!==CSS) s.textContent=CSS;
  }
  apply();
  ['pushState','replaceState'].forEach(function(fn){
    var o=history[fn]; history[fn]=function(){var r=o.apply(this,arguments); setTimeout(apply,80); setTimeout(apply,400); return r;};
  });
  window.addEventListener('popstate',function(){setTimeout(apply,80);});
  setInterval(apply,2500);
})();
''');
  }

  Future<void> _navigateBack() async {
    if (await _web.canGoBack()) {
      await _web.goBack();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _offlineDebounce?.cancel();
    _connSub?.cancel();
    widget.beacon.onLink = null;
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: SystemUiOverlay.values,
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool landscape =
        MediaQuery.of(context).orientation == Orientation.landscape;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, _) async {
        if (!didPop) await _navigateBack();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        // adjustResize in AndroidManifest already handles the keyboard,
        // Flutter must NOT double-resize (see pitfalls §"keyboard").
        resizeToAvoidBottomInset: false,
        body: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            SafeArea(
              // Bottom stays flush; the keyboard is handled by JS scroll.
              bottom: false,
              child: WebViewWidget(controller: _web),
            ),
            if (_spinner && !landscape)
              const ColoredBox(
                color: Color(0x99000000),
                child: Center(
                  child: CircularProgressIndicator(
                    valueColor:
                        AlwaysStoppedAnimation<Color>(Color(0xFFFFB347)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
