import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// Type scale from the Stitch design system: Manrope for headings, Inter for body,
/// Spline Sans Mono for SKUs and order numbers.
class AppText {
  AppText._();

  static const _manrope = 'Manrope';
  static const _inter = 'Inter';
  static const _tabular = [FontFeature.tabularFigures()];

  static const displayMobile = TextStyle(fontFamily: _manrope, fontSize: 30, height: 36 / 30, fontWeight: FontWeight.w700, letterSpacing: -0.3, color: AppColors.onSurface);
  static const headlineLg = TextStyle(fontFamily: _manrope, fontSize: 24, height: 30 / 24, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: AppColors.onSurface);
  static const headlineMd = TextStyle(fontFamily: _manrope, fontSize: 20, height: 26 / 20, fontWeight: FontWeight.w700, letterSpacing: -0.1, color: AppColors.onSurface);
  static const headlineSm = TextStyle(fontFamily: _manrope, fontSize: 18, height: 24 / 18, fontWeight: FontWeight.w700, color: AppColors.onSurface);

  static const titleLg = TextStyle(fontFamily: _inter, fontSize: 18, height: 24 / 18, fontWeight: FontWeight.w600, color: AppColors.onSurface);
  static const titleMd = TextStyle(fontFamily: _inter, fontSize: 16, height: 22 / 16, fontWeight: FontWeight.w600, color: AppColors.onSurface);
  static const titleSm = TextStyle(fontFamily: _inter, fontSize: 14, height: 20 / 14, fontWeight: FontWeight.w600, letterSpacing: 0.1, color: AppColors.onSurface);

  static const bodyLg = TextStyle(fontFamily: _inter, fontSize: 16, height: 24 / 16, fontWeight: FontWeight.w400, color: AppColors.onSurface);
  static const bodyMd = TextStyle(fontFamily: _inter, fontSize: 14, height: 21 / 14, fontWeight: FontWeight.w400, letterSpacing: 0.1, color: AppColors.onSurface);
  static const bodySm = TextStyle(fontFamily: _inter, fontSize: 12, height: 18 / 12, fontWeight: FontWeight.w400, letterSpacing: 0.2, color: AppColors.onSurfaceVariant);

  static const labelLg = TextStyle(fontFamily: _inter, fontSize: 14, height: 20 / 14, fontWeight: FontWeight.w600, letterSpacing: 0.1, color: AppColors.onSurface);
  static const labelMd = TextStyle(fontFamily: _inter, fontSize: 12, height: 16 / 12, fontWeight: FontWeight.w600, letterSpacing: 0.3, color: AppColors.onSurface);
  static const labelSm = TextStyle(fontFamily: _inter, fontSize: 12, height: 14 / 12, fontWeight: FontWeight.w600, letterSpacing: 0.4, color: AppColors.onSurface);

  static const mono = TextStyle(fontFamily: 'SplineSansMono', fontSize: 12, height: 16 / 12, fontWeight: FontWeight.w500, letterSpacing: 0.2, color: AppColors.onSurfaceVariant);

  /// Prices always use tabular figures.
  static TextStyle price(TextStyle base) => base.copyWith(fontFeatures: _tabular);
}
