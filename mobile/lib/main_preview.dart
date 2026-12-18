// Web preview entry point. Build with:
//   flutter build web -t lib/main_preview.dart --no-web-resources-cdn
// It runs the real app screens against an in-browser sample backend
// (lib/preview/preview_backend.dart). It is never used by the Android/iOS app.
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/network/api_client.dart';
import 'core/storage/token_storage.dart';
import 'providers/core_providers.dart';
import 'preview/preview_backend.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // In-memory settings and token: nothing is written to the browser.
  // ignore: invalid_use_of_visible_for_testing_member
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final tokens = MemoryTokenStorage();
  final dio = Dio(BaseOptions(baseUrl: 'https://preview.invalid/api/v1', headers: {'Accept': 'application/json'}))
    ..httpClientAdapter = PreviewAdapter();

  runApp(ProviderScope(
    retry: (_, _) => null,
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      tokenStorageProvider.overrideWithValue(tokens),
      apiClientProvider.overrideWithValue(ApiClient(tokens: tokens, dio: dio)),
    ],
    child: const _PhoneFrame(),
  ));
}

/// Shows the app at phone width in the middle of a wide window, with a PREVIEW ribbon.
class _PhoneFrame extends StatelessWidget {
  const _PhoneFrame();

  @override
  Widget build(BuildContext context) {
    final mq = MediaQueryData.fromView(View.of(context));
    final width = math.min(mq.size.width, 430.0);
    return ColoredBox(
      color: const Color(0xFFEDE4DC),
      child: Center(
        child: SizedBox(
          width: width,
          child: MediaQuery(
            data: mq.copyWith(size: Size(width, mq.size.height)),
            child: const ClipRect(
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Banner(
                  message: 'PREVIEW',
                  location: BannerLocation.topEnd,
                  color: Color(0xFF29252B),
                  child: RoselahFindsApp(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
