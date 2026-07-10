import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'config.dart';
import 'forge_client.dart';
import 'magma_vault.dart';

// ============================================================
// BeaconHub — Firebase Messaging + local notification display
// ============================================================
// Cold-start taps (app killed) stash the URL so the shell opens it on
// the next boot. Warm taps (background / foreground) deliver the URL
// live via [onLink] without persisting it — push links are one-time.
//
// The Android notification channel id must match the manifest meta-data
// `default_notification_channel_id`. The small icon is a dedicated
// flame drawable, distinct from the launcher icon.
// ============================================================

@pragma('vm:entry-point')
Future<void> _bgIsolate(RemoteMessage message) async {
  // The OS renders background notifications. The tap is processed on
  // resume (warm) or boot (cold) — nothing to do in this isolate.
}

class BeaconHub {
  BeaconHub(this._vault);

  final MagmaVault _vault;
  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  FirebaseMessaging? _messaging;
  String? _token;
  bool _lit = false;

  /// Warm (background / foreground) push URL — routed live into the
  /// WebView. Never persisted.
  void Function(String link)? onLink;

  /// Fires when FCM rotates the token → gate must be re-POSTed so the
  /// backend can push to the new address.
  void Function(String token)? onTokenRotated;

  String? get token => _token;

  Future<void> boot() async {
    if (_lit) return;
    try {
      // main() already initialises the default app; only initialise
      // here if it somehow didn't, to avoid a [core/duplicate-app] throw
      // that would leave messaging uninitialised.
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      _messaging = FirebaseMessaging.instance;
      FirebaseMessaging.onBackgroundMessage(_bgIsolate);

      await _installLocal();

      _token = await _messaging!.getToken();
      _messaging!.onTokenRefresh.listen((String t) {
        _token = t;
        onTokenRotated?.call(t);
      });

      FirebaseMessaging.onMessage.listen(_onForegroundMessage);
      FirebaseMessaging.onMessageOpenedApp.listen(_onWarmTap);

      final RemoteMessage? initial = await _messaging!.getInitialMessage();
      if (initial != null) _onColdTap(initial);

      _lit = true;
    } catch (_) {
      // Firebase not configured yet — push stays dormant, app continues.
    }
  }

  Future<void> _installLocal() async {
    const AndroidInitializationSettings android =
        AndroidInitializationSettings('ic_notify_flame');
    const DarwinInitializationSettings ios = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _local.initialize(
      InitializationSettings(android: android, iOS: ios),
      onDidReceiveNotificationResponse: (NotificationResponse r) {
        final String? payload = r.payload;
        if (payload == null || payload.isEmpty) return;
        try {
          final Map<String, dynamic> data =
              jsonDecode(payload) as Map<String, dynamic>;
          final String? link = data['url'] as String?;
          if (link != null && link.isNotEmpty) onLink?.call(link);
        } catch (_) {}
      },
    );

    if (Platform.isAndroid) {
      final AndroidFlutterLocalNotificationsPlugin? plugin =
          _local.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await plugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          SessionConfig.pushChannelId,
          SessionConfig.pushChannelName,
          description: SessionConfig.pushChannelDesc,
          importance: Importance.high,
        ),
      );
    }
  }

  /// Asks for notification permission (Android 13+ system dialog).
  /// Records an OS-denied flag so the invite screen never loops.
  Future<bool> requestSystemPermission() async {
    if (_messaging == null) return false;
    final NotificationSettings settings = await _messaging!.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    final AuthorizationStatus status = settings.authorizationStatus;
    final bool granted = status == AuthorizationStatus.authorized ||
        status == AuthorizationStatus.provisional;

    await _vault.markPushGranted(granted);
    if (status == AuthorizationStatus.denied) {
      await _vault.markPushBlockedByOs();
    }
    return granted;
  }

  void _onForegroundMessage(RemoteMessage message) async {
    final RemoteNotification? n = message.notification;
    if (n == null || !Platform.isAndroid) return;

    AndroidNotificationDetails? details;
    final String? imageUrl = n.android?.imageUrl;
    if (imageUrl != null && imageUrl.isNotEmpty) {
      final Uint8List? bytes = await _fetchImage(imageUrl);
      if (bytes != null) {
        details = AndroidNotificationDetails(
          SessionConfig.pushChannelId,
          SessionConfig.pushChannelName,
          importance: Importance.high,
          priority: Priority.high,
          icon: 'ic_notify_flame',
          styleInformation: BigPictureStyleInformation(
            ByteArrayAndroidBitmap(bytes),
            largeIcon:
                const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
          ),
        );
      }
    }

    details ??= const AndroidNotificationDetails(
      SessionConfig.pushChannelId,
      SessionConfig.pushChannelName,
      importance: Importance.high,
      priority: Priority.high,
      icon: 'ic_notify_flame',
    );

    await _local.show(
      n.hashCode,
      n.title,
      n.body,
      NotificationDetails(android: details),
      payload: message.data.isNotEmpty ? jsonEncode(message.data) : null,
    );
  }

  void _onColdTap(RemoteMessage message) {
    final String? link = message.data['url'] as String?;
    if (link != null && link.isNotEmpty) {
      _vault.stashPendingLink(link);
    }
  }

  void _onWarmTap(RemoteMessage message) {
    final String? link = message.data['url'] as String?;
    if (link != null && link.isNotEmpty) {
      onLink?.call(link);
    }
  }

  Future<Uint8List?> _fetchImage(String url) async {
    try {
      final response = await forgeClient
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) return response.bodyBytes;
    } catch (_) {}
    return null;
  }
}
