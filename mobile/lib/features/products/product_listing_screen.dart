import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../models/catalogue.dart';
import '../../widgets/brand_header.dart';
import '../../widgets/search_field.dart';
import 'product_browser.dart';

/// Stitch "Shop Catalogue": search, Filter / Sort, active filter chips and the product grid.
class ProductListingScreen extends StatefulWidget {
  const ProductListingScreen({super.key, required this.title, required this.query});
  final String title;
  final ProductQuery query;

  @override
  State<ProductListingScreen> createState() => _ProductListingScreenState();
}

class _ProductListingScreenState extends State<ProductListingScreen> {
  late ProductQuery _query = widget.query;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: DetailAppBar(title: widget.title),
      body: ProductBrowser(
        query: _query,
        lockCategory: widget.query.category != null,
        onQueryChanged: (q) => setState(() => _query = q),
        header: [
          Semantics(header: true, child: Text(widget.title, style: AppText.headlineLg)),
          const SizedBox(height: Gap.md),
          SearchField(
            hint: 'Search dresses, bags, skincare...',
            initialValue: _query.search,
            onSubmitted: (v) => setState(() => _query = _query.copyWith(search: v.trim())),
          ),
          const SizedBox(height: Gap.md),
        ],
      ),
    );
  }
}
