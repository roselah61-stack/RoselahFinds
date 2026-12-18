import 'package:material_ui/material_ui.dart';

import '../core/network/api_exception.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_spacing.dart';
import '../core/theme/app_typography.dart';

/// Holds field errors returned by the API (422) so form validators can show them under the right field.
class ServerErrors {
  Map<String, String> _errors = {};

  String? operator [](String field) => _errors[field];

  /// Returns a general message when the error isn't tied to a field.
  String? absorb(Object e) {
    if (e is ApiException && e.fieldErrors.isNotEmpty) {
      _errors = e.fieldErrors.map((k, v) => MapEntry(k, v.first));
      return null;
    }
    _errors = {};
    return e is ApiException ? e.message : 'Something went wrong. Please try again.';
  }

  void clear([String? field]) => field == null ? _errors = {} : _errors.remove(field);
}

/// Label above a field, as in the Stitch forms.
class LabeledField extends StatelessWidget {
  const LabeledField({super.key, required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: Gap.lg),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: AppText.labelMd),
          const SizedBox(height: Gap.xs + 2),
          child,
        ]),
      );
}

/// Password input with a show/hide toggle.
class PasswordField extends StatefulWidget {
  const PasswordField({super.key, required this.controller, this.validator, this.hint = 'Your password', this.onChanged, this.textInputAction = TextInputAction.done, this.onSubmitted, this.autofillHints = const [AutofillHints.password]});

  final TextEditingController controller;
  final FormFieldValidator<String>? validator;
  final String hint;
  final ValueChanged<String>? onChanged;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;
  final Iterable<String> autofillHints;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: widget.controller,
        obscureText: _hidden,
        validator: widget.validator,
        onChanged: widget.onChanged,
        textInputAction: widget.textInputAction,
        onFieldSubmitted: widget.onSubmitted,
        autofillHints: widget.autofillHints,
        decoration: InputDecoration(
          hintText: widget.hint,
          prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
          suffixIcon: IconButton(
            tooltip: _hidden ? 'Show password' : 'Hide password',
            icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 20),
            onPressed: () => setState(() => _hidden = !_hidden),
          ),
        ),
      );
}

/// Red banner for errors that aren't tied to one field.
class FormErrorBanner extends StatelessWidget {
  const FormErrorBanner(this.message, {super.key});
  final String? message;

  @override
  Widget build(BuildContext context) {
    if (message == null) return const SizedBox.shrink();
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: Gap.lg),
        padding: const EdgeInsets.all(Gap.md),
        decoration: BoxDecoration(color: AppColors.errorContainer, borderRadius: BorderRadius.circular(Radii.md)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.error_outline_rounded, size: 20, color: AppColors.onErrorContainer),
          const SizedBox(width: Gap.sm),
          Expanded(child: Text(message!, style: AppText.bodyMd.copyWith(color: AppColors.onErrorContainer))),
        ]),
      ),
    );
  }
}

/// White rounded card with the hairline border used for grouped content.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({super.key, required this.child, this.padding = const EdgeInsets.all(Gap.lg), this.color = AppColors.surfaceLowest, this.borderColor = AppColors.outlineVariant, this.borderWidth = 1});
  final Widget child;
  final EdgeInsets padding;
  final Color color;
  final Color borderColor;
  final double borderWidth;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(Radii.lg), border: Border.all(color: borderColor, width: borderWidth)),
        child: child,
      );
}

/// "Subtotal ........ UGX 85,000"
class SummaryRow extends StatelessWidget {
  const SummaryRow(this.label, this.value, {super.key, this.emphasis = false, this.valueColor});
  final String label;
  final String value;
  final bool emphasis;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: Gap.xs),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(child: Text(label, style: emphasis ? AppText.titleMd : AppText.bodyMd.copyWith(color: AppColors.onSurfaceVariant))),
          Text(value, style: AppText.price((emphasis ? AppText.headlineMd : AppText.titleSm).copyWith(color: valueColor))),
        ]),
      );
}
