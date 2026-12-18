import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_spacing.dart';
import '../core/theme/app_typography.dart';
import '../providers/shop_providers.dart';
import 'buttons.dart';

/// The sticky top bar on every main tab: logo, name and slogan, cart and account buttons.
class BrandHeader extends ConsumerWidget implements PreferredSizeWidget {
  const BrandHeader({super.key, this.slogan = 'Discover something you love.'});

  final String slogan;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(cartCountProvider);
    return Material(
      color: AppColors.surfaceLowest,
      child: SafeArea(
        bottom: false,
        child: Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: Gap.page),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.outlineVariant))),
          child: Row(children: [
            const BrandLogo(size: 36),
            const SizedBox(width: Gap.sm),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Roselah Finds', style: AppText.headlineSm.copyWith(height: 1.1)),
                  Text(slogan, style: AppText.bodySm, maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            CircleIconButton(icon: Icons.shopping_bag_outlined, tooltip: 'Cart', badge: count, onPressed: () => context.push('/cart')),
            const SizedBox(width: Gap.sm),
            CircleIconButton(icon: Icons.person_outline_rounded, tooltip: 'Account', onPressed: () => context.go('/account')),
          ]),
        ),
      ),
    );
  }
}

class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.size = 36, this.radius = Radii.md});
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset('assets/brand/logo.png', fit: BoxFit.cover, semanticLabel: 'Roselah Finds logo'),
    );
  }
}

/// Top bar for inner screens: round back button, centred title, optional action.
class DetailAppBar extends StatelessWidget implements PreferredSizeWidget {
  const DetailAppBar({super.key, required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceLowest,
      child: SafeArea(
        bottom: false,
        child: Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: Gap.page),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.outlineVariant))),
          child: Row(children: [
            CircleIconButton(
              icon: Icons.arrow_back_rounded,
              tooltip: 'Back',
              onPressed: () => context.canPop() ? context.pop() : context.go('/home'),
            ),
            Expanded(child: Text(title, textAlign: TextAlign.center, style: AppText.titleMd, maxLines: 1, overflow: TextOverflow.ellipsis)),
            SizedBox(width: 40, child: trailing),
          ]),
        ),
      ),
    );
  }
}
