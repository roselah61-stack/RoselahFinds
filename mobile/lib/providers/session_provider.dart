import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/network/api_exception.dart';
import '../models/shopping.dart';
import 'core_providers.dart';

/// The signed-in customer, or null when browsing as a guest.
class SessionController extends AsyncNotifier<AppUser?> {
  @override
  Future<AppUser?> build() async {
    // Any 401 from the API ends the session.
    ref.read(apiClientProvider).onUnauthorized = _expire;
    try {
      return await ref.read(authServiceProvider).restore();
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        await ref.read(tokenStorageProvider).clear();
        return null;
      }
      rethrow; // offline: keep the token, show the error with a retry
    }
  }

  Future<void> login(String email, String password) async {
    final user = await ref.read(authServiceProvider).login(email, password);
    state = AsyncData(user);
  }

  Future<void> register({required String name, required String email, String? phone, required String password}) async {
    final user = await ref.read(authServiceProvider).register(name: name, email: email, phone: phone, password: password);
    state = AsyncData(user);
  }

  Future<void> logout({String? fcmToken}) async {
    try {
      await ref.read(authServiceProvider).logout(fcmToken: fcmToken);
    } catch (_) {
      // Signing out locally must always work, even offline.
    }
    state = const AsyncData(null);
  }

  void updateUser(AppUser user) => state = AsyncData(user);

  void _expire() {
    if (state.value != null) {
      ref.read(tokenStorageProvider).clear();
      state = const AsyncData(null);
    }
  }
}

final sessionProvider = AsyncNotifierProvider<SessionController, AppUser?>(SessionController.new);

final isSignedInProvider = Provider<bool>((ref) => ref.watch(sessionProvider).value != null);
