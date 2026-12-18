import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:roselah_finds/core/storage/token_storage.dart';
import 'package:roselah_finds/core/theme/app_theme.dart';
import 'package:roselah_finds/models/shopping.dart';
import 'package:roselah_finds/providers/core_providers.dart';
import 'package:roselah_finds/services/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MockAuthService extends Mock implements AuthService {}

const testUser = AppUser(id: 1, name: 'Nakato Sarah', email: 'nakato@example.com', phone: '0772123456');

/// Pumps [screen] at "/" inside the app theme and a router. Any other route renders
/// "route:" plus the location, so tests can check where a tap navigated.
Future<void> pumpScreen(WidgetTester tester, Widget screen, {List<Override> overrides = const [], AppUser? user}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final auth = MockAuthService();
  when(() => auth.restore()).thenAnswer((_) async => user);

  final router = GoRouter(routes: [
    GoRoute(path: '/', builder: (_, _) => screen),
    GoRoute(path: '/:rest(.*)', builder: (_, s) => Scaffold(body: Text('route:${s.uri}'))),
  ]);

  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(ProviderScope(
    retry: (_, _) => null,
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      tokenStorageProvider.overrideWithValue(MemoryTokenStorage(user == null ? null : 'token')),
      authServiceProvider.overrideWithValue(auth),
      ...overrides,
    ],
    child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
  ));
  await tester.pumpAndSettle();
}
