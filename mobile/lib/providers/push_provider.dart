import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/router/app_router.dart';
import '../services/firebase_service.dart';
import 'core_providers.dart';
import 'session_provider.dart';
import 'shop_providers.dart';

/// Registers this device for push while a customer is signed in.
final pushProvider = Provider<PushService?>((ref) {
  final signedIn = ref.watch(isSignedInProvider);
  if (!signedIn || !FirebaseBootstrap.available) return null;

  final push = PushService(
    registerToken: (token, platform) => ref.read(notificationServiceProvider).registerDevice(token, platform),
    onForegroundMessage: (_) {
      ref.invalidate(notificationsProvider);
      ref.invalidate(ordersProvider);
    },
    onOpen: (data) {
      final orderId = int.tryParse('${data['order_id'] ?? ''}');
      ref.read(routerProvider).push(orderId != null ? '/orders/$orderId' : '/notifications');
    },
  );
  push.start();
  ref.onDispose(push.stop);
  return push;
});
