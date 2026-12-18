import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../providers/catalogue_providers.dart';
import '../../providers/core_providers.dart';
import '../../providers/session_provider.dart';
import '../../widgets/buttons.dart';
import '../onboarding/onboarding_screen.dart';

/// Stitch "Splash Screen". Restores the session and store settings, then moves on:
/// first launch → onboarding, otherwise → home.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    ref.read(storeSettingsProvider.future).ignore();
    await Future.wait([
      ref.read(sessionProvider.future).then((_) {}, onError: (_) {}),
      Future.delayed(const Duration(milliseconds: 900)),
    ]);
    if (!mounted) return;
    final seen = ref.read(sharedPreferencesProvider).getBool(OnboardingScreen.seenKey) ?? false;
    if (seen) {
      context.go('/home');
    } else {
      setState(() => _ready = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.xl, vertical: Gap.section),
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.only(top: Gap.lg),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: Gap.xs),
                decoration: BoxDecoration(color: AppColors.primaryContainer, borderRadius: BorderRadius.circular(Radii.full)),
                child: Text("Kampala's Curated Store", style: AppText.labelSm.copyWith(color: AppColors.onPrimaryContainer)),
              ),
            ),
            const Spacer(),
            Container(
              width: 112,
              height: 112,
              padding: const EdgeInsets.all(Gap.sm),
              decoration: BoxDecoration(
                color: AppColors.surfaceLowest,
                borderRadius: BorderRadius.circular(Radii.xl),
                border: Border.all(color: AppColors.primary, width: 2),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(Radii.lg),
                child: Image.asset('assets/brand/logo.png', fit: BoxFit.cover, semanticLabel: 'Roselah Finds emblem'),
              ),
            ),
            const SizedBox(height: Gap.lg),
            Text('ROSELAH FINDS', style: AppText.displayMobile, textAlign: TextAlign.center),
            const SizedBox(height: Gap.sm),
            Text('Discover Something You Love.', style: AppText.bodyLg.copyWith(color: AppColors.onSurfaceVariant), textAlign: TextAlign.center),
            const SizedBox(height: Gap.lg),
            const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              _Dot(AppColors.primary), _Dot(AppColors.secondary), _Dot(AppColors.yellow), _Dot(AppColors.mint),
            ]),
            const Spacer(),
            AnimatedOpacity(
              opacity: _ready ? 1 : 0,
              duration: Motion.surfaceEnter,
              child: Column(children: [
                PrimaryButton(label: 'Start Exploring', icon: Icons.arrow_forward_rounded, onPressed: _ready ? () => context.go('/onboarding') : null),
                const SizedBox(height: Gap.md),
                Text('Fashion • Accessories • Beauty • Lifestyle', style: AppText.bodySm),
              ]),
            ),
            if (!_ready) const Padding(padding: EdgeInsets.only(bottom: Gap.xl), child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.4))),
          ]),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot(this.color);
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 12,
        height: 12,
        margin: const EdgeInsets.symmetric(horizontal: Gap.xs),
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
}
