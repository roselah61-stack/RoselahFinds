import 'dart:async';
import 'dart:io';

// The registration-token API is used on purpose: the newer FID registration is opt-in per
// platform and the backend sends to FCM registration tokens (HTTP v1 `message.token`).
// ignore_for_file: deprecated_member_use

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../config/env.dart';

/// Firebase is optional at build time: until google-services.json / GoogleService-Info.plist
/// are added, the app runs without push, crash reporting or analytics.
class FirebaseBootstrap {
  FirebaseBootstrap._();

  static bool available = false;

  static Future<void> init({bool analyticsAllowed = true}) async {
    try {
      await Firebase.initializeApp();
      available = true;
    } catch (e) {
      debugPrint('Firebase not configured, continuing without it: $e');
      return;
    }

    final crashlytics = FirebaseCrashlytics.instance;
    await crashlytics.setCrashlyticsCollectionEnabled(!kDebugMode);
    FlutterError.onError = crashlytics.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      crashlytics.recordError(error, stack, fatal: true);
      return true;
    };

    // Analytics stays off unless the build opts in (privacy by default).
    await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(Env.enableAnalytics && analyticsAllowed);
    FirebaseMessaging.onBackgroundMessage(_onBackgroundMessage);
  }
}

@pragma('vm:entry-point')
Future<void> _onBackgroundMessage(RemoteMessage message) async {
  // Background notifications are shown by the OS; nothing to do here.
}

/// Push notifications: permission, device token registration and taps.
class PushService {
  PushService({required this.registerToken, required this.onOpen, required this.onForegroundMessage});

  final Future<void> Function(String token, String platform) registerToken;
  final void Function(Map<String, dynamic> data) onOpen;
  final void Function(RemoteMessage message) onForegroundMessage;

  final _local = FlutterLocalNotificationsPlugin();
  StreamSubscription<String>? _tokenSub;
  String? token;

  static const _channel = AndroidNotificationChannel('orders', 'Orders and offers', description: 'Order updates, payments and promotions', importance: Importance.high);

  Future<void> start() async {
    if (!FirebaseBootstrap.available) return;
    final messaging = FirebaseMessaging.instance;
    final settings = await messaging.requestPermission();
    if (settings.authorizationStatus == AuthorizationStatus.denied) return;

    await _local.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher'), iOS: DarwinInitializationSettings()),
      onDidReceiveNotificationResponse: (r) => onOpen(_decode(r.payload)),
    );
    await _local.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.createNotificationChannel(_channel);

    token = await messaging.getToken();
    if (token != null) await registerToken(token!, Platform.isIOS ? 'ios' : 'android');
    _tokenSub = messaging.onTokenRefresh.listen((t) {
      token = t;
      registerToken(t, Platform.isIOS ? 'ios' : 'android');
    });

    FirebaseMessaging.onMessage.listen((m) {
      onForegroundMessage(m);
      final n = m.notification;
      if (n != null) {
        _local.show(
          id: m.hashCode,
          title: n.title,
          body: n.body,
          notificationDetails: NotificationDetails(android: AndroidNotificationDetails(_channel.id, _channel.name, importance: Importance.high, priority: Priority.high), iOS: const DarwinNotificationDetails()),
          payload: Uri(queryParameters: m.data.map((k, v) => MapEntry(k, '$v'))).query,
        );
      }
    });
    FirebaseMessaging.onMessageOpenedApp.listen((m) => onOpen(m.data));
    final initial = await messaging.getInitialMessage();
    if (initial != null) onOpen(initial.data);
  }

  Future<void> stop() async {
    await _tokenSub?.cancel();
    if (FirebaseBootstrap.available) await FirebaseMessaging.instance.deleteToken();
    token = null;
  }

  Map<String, dynamic> _decode(String? payload) => payload == null ? {} : Uri.splitQueryString(payload);
}
