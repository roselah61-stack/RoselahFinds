import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'providers/core_providers.dart';
import 'services/firebase_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final prefs = await SharedPreferences.getInstance();
  // Analytics needs both the build flag and the customer's consent (Account > privacy switch).
  await FirebaseBootstrap.init(analyticsAllowed: prefs.getBool('analytics_opt_in') ?? true);

  runApp(ProviderScope(
    // Show errors with a retry button instead of silently retrying in the background.
    retry: (_, _) => null,
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    child: const RoselahFindsApp(),
  ));
}
