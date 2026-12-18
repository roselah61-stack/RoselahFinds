import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../providers/core_providers.dart';
import '../../widgets/brand_header.dart';
import '../../widgets/buttons.dart';
import '../../widgets/chips.dart';

/// Stitch "Onboarding": three swipeable slides, Skip, "Browse Store" and "Get Started".
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  static const seenKey = 'onboarding_seen';

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pages = PageController();
  int _index = 0;

  static const _slides = [
    ('assets/images/onboarding_1.jpg', '01 • Curated Store', 'Discover amazing finds', 'Explore handpicked fashion, beauty, accessories, and lifestyle pieces priced in UGX with fast Kampala delivery.'),
    ('assets/images/onboarding_2.jpg', '02 • Collections', 'Shop curated collections', 'New arrivals, trending finds and budget edits, refreshed by our team every week.'),
    ('assets/images/onboarding_3.jpg', '03 • Easy checkout', 'Pay your way', 'MTN Mobile Money, Airtel Money, card or cash on delivery. Track every order to your door.'),
  ];

  Future<void> _finish(String to) async {
    await ref.read(sharedPreferencesProvider).setBool(OnboardingScreen.seenKey, true);
    if (mounted) context.go(to);
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final last = _index == _slides.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.page, vertical: Gap.xl),
          child: Column(children: [
            Row(children: [
              const BrandLogo(size: 32),
              const SizedBox(width: Gap.xs),
              Text('Roselah Finds', style: AppText.headlineSm),
              const Spacer(),
              TextButton(onPressed: () => _finish('/home'), child: Text('Skip', style: AppText.labelLg.copyWith(color: AppColors.onSurfaceVariant))),
            ]),
            Expanded(
              child: PageView.builder(
                controller: _pages,
                itemCount: _slides.length,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (_, i) {
                  final (img, tag, title, body) = _slides[i];
                  return LayoutBuilder(builder: (context, c) {
                    return SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(vertical: Gap.lg),
                      child: Column(children: [
                        Container(
                          height: (c.maxHeight * 0.55).clamp(200, 320),
                          decoration: BoxDecoration(
                            color: AppColors.secondaryContainer,
                            borderRadius: BorderRadius.circular(Radii.xl),
                            border: Border.all(color: AppColors.outlineVariant),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Stack(fit: StackFit.expand, children: [
                            Image.asset(img, fit: BoxFit.cover, semanticLabel: title),
                            Positioned(top: 12, left: 12, child: Tag(tag)),
                          ]),
                        ),
                        const SizedBox(height: Gap.xl),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: Gap.sm),
                          child: Column(children: [
                            Text(title, style: AppText.headlineLg, textAlign: TextAlign.center),
                            const SizedBox(height: Gap.sm),
                            Text(body, style: AppText.bodyMd.copyWith(color: AppColors.onSurfaceVariant), textAlign: TextAlign.center),
                          ]),
                        ),
                      ]),
                    );
                  });
                },
              ),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < _slides.length; i++)
                Semantics(
                  button: true,
                  label: 'Slide ${i + 1}',
                  child: GestureDetector(
                    onTap: () => _pages.animateToPage(i, duration: Motion.surfaceEnter, curve: Motion.enterCurve),
                    child: AnimatedContainer(
                      duration: Motion.surfaceEnter,
                      margin: const EdgeInsets.symmetric(horizontal: Gap.xs),
                      width: i == _index ? 32 : 8,
                      height: 8,
                      decoration: BoxDecoration(color: i == _index ? AppColors.primary : AppColors.outlineVariant, borderRadius: BorderRadius.circular(Radii.full)),
                    ),
                  ),
                ),
            ]),
            const SizedBox(height: Gap.xl),
            Row(children: [
              Expanded(child: SecondaryButton(label: 'Browse Store', onPressed: () => _finish('/home'))),
              const SizedBox(width: Gap.md),
              Expanded(
                child: PrimaryButton(
                  label: last ? 'Get Started' : 'Next',
                  icon: Icons.arrow_forward_rounded,
                  onPressed: () => last ? _finish('/register?from=%2Fhome') : _pages.nextPage(duration: Motion.surfaceEnter, curve: Motion.enterCurve),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}
