import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_spacing.dart';
import '../core/theme/app_typography.dart';

/// Pill search bar from the designs. Either a real input, or a tappable placeholder ([onTap]).
class SearchField extends StatefulWidget {
  const SearchField({super.key, this.hint = 'What are you looking for?', this.onSubmitted, this.onChanged, this.onTap, this.initialValue, this.autofocus = false});

  final String hint;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onTap;
  final String? initialValue;
  final bool autofocus;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  late final _controller = TextEditingController(text: widget.initialValue);
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final readOnly = widget.onTap != null;
    return AnimatedContainer(
      duration: Motion.stateChange,
      height: 48,
      padding: const EdgeInsets.only(left: Gap.lg, right: Gap.xs),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: BorderRadius.circular(Radii.full),
        border: Border.all(color: _focus.hasFocus ? AppColors.primary : AppColors.outlineVariant),
      ),
      child: Row(children: [
        Expanded(
          child: TextField(
            controller: _controller,
            focusNode: _focus,
            readOnly: readOnly,
            onTap: widget.onTap,
            autofocus: widget.autofocus,
            textInputAction: TextInputAction.search,
            onSubmitted: widget.onSubmitted,
            onChanged: (v) {
              setState(() {});
              widget.onChanged?.call(v);
            },
            style: AppText.bodyMd,
            decoration: InputDecoration(
              hintText: widget.hint,
              isCollapsed: true,
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
            ),
          ),
        ),
        if (!readOnly && _controller.text.isNotEmpty)
          IconButton(
            tooltip: 'Clear search',
            icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.onSurfaceVariant),
            onPressed: () {
              _controller.clear();
              setState(() {});
              widget.onChanged?.call('');
              widget.onSubmitted?.call('');
            },
          ),
        IconButton(
          tooltip: 'Search',
          icon: const Icon(Icons.search_rounded, size: 20, color: AppColors.onSurfaceVariant),
          onPressed: readOnly ? widget.onTap : () => widget.onSubmitted?.call(_controller.text),
        ),
      ]),
    );
  }
}
