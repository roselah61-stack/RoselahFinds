import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'providers/push_provider.dart';

class RoselahFindsApp extends ConsumerWidget {
  const RoselahFindsApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    ref.watch(pushProvider); // starts push when a customer is signed in
    return MaterialApp.router(
      title: 'Roselah Finds',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      routerConfig: router,
      builder: (context, child) => MediaQuery(
        // Respect the user's text size but keep layouts intact at extreme settings.
        data: MediaQuery.of(context).copyWith(textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4)),
        child: child!,
      ),
    );
  }
}
