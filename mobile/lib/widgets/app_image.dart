import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';

/// Product photography on the warm cream backdrop used throughout the designs.
class AppImage extends StatelessWidget {
  const AppImage(this.url, {super.key, this.fit = BoxFit.cover, this.radius = 0, this.width, this.height, this.semanticLabel});

  final String? url;
  final BoxFit fit;
  final double radius;
  final double? width;
  final double? height;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: width,
      height: height,
      color: AppColors.cream,
      alignment: Alignment.center,
      child: const Icon(Icons.image_outlined, color: AppColors.outlineVariant, size: 32),
    );
    final child = (url == null || url!.isEmpty)
        ? placeholder
        : CachedNetworkImage(
            imageUrl: url!,
            width: width,
            height: height,
            fit: fit,
            fadeInDuration: const Duration(milliseconds: 160),
            placeholder: (_, _) => Container(width: width, height: height, color: AppColors.cream),
            errorWidget: (_, _, _) => placeholder,
          );
    return Semantics(
      image: true,
      label: semanticLabel,
      child: radius > 0 ? ClipRRect(borderRadius: BorderRadius.circular(radius), child: child) : child,
    );
  }
}
