import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/validators.dart';
import '../../models/shopping.dart';
import '../../providers/catalogue_providers.dart';
import '../../providers/core_providers.dart';
import '../../providers/shop_providers.dart';
import '../../widgets/brand_header.dart';
import '../../widgets/buttons.dart';
import '../../widgets/chips.dart';
import '../../widgets/form_helpers.dart';
import '../../widgets/state_views.dart';

/// Saved delivery addresses. With [selecting], tapping one returns it to checkout.
class AddressesScreen extends ConsumerWidget {
  const AddressesScreen({super.key, this.selecting = false});
  final bool selecting;

  Future<void> _delete(BuildContext context, WidgetRef ref, Address a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Remove this address?'),
        content: Text(a.summary),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Remove')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(profileServiceProvider).deleteAddress(a.id);
      ref.invalidate(addressesProvider);
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final addresses = ref.watch(addressesProvider);
    return Scaffold(
      appBar: DetailAppBar(title: selecting ? 'Choose address' : 'Delivery addresses'),
      body: addresses.when(
        loading: () => const LoadingView(label: 'Loading addresses'),
        error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(addressesProvider)),
        data: (list) => list.isEmpty
            ? EmptyState(
                icon: Icons.location_on_outlined,
                title: 'No saved addresses',
                message: 'Add where you\'d like your finds delivered.',
                actionLabel: 'Add Address',
                onAction: () => context.push('/addresses/new'),
              )
            : ListView(padding: const EdgeInsets.all(Gap.page), children: [
                for (final a in list) ...[
                  AddressCard(
                    address: a,
                    onTap: selecting ? () => context.pop(a) : () => context.push('/addresses/${a.id}/edit'),
                    trailing: selecting
                        ? const Icon(Icons.chevron_right_rounded)
                        : PopupMenuButton<String>(
                            tooltip: 'Address options',
                            onSelected: (v) => v == 'edit' ? context.push('/addresses/${a.id}/edit') : _delete(context, ref, a),
                            itemBuilder: (_) => const [
                              PopupMenuItem(value: 'edit', child: Text('Edit')),
                              PopupMenuItem(value: 'delete', child: Text('Remove')),
                            ],
                          ),
                  ),
                  const SizedBox(height: Gap.md),
                ],
                const SizedBox(height: Gap.sm),
                SecondaryButton(label: 'Add new address', icon: Icons.add_rounded, onPressed: () => context.push('/addresses/new')),
              ]),
      ),
    );
  }
}

/// Address summary card used on checkout and in the address book.
class AddressCard extends StatelessWidget {
  const AddressCard({super.key, required this.address, this.onTap, this.trailing});
  final Address address;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final a = address;
    return Material(
      color: AppColors.surfaceLowest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.lg), side: const BorderSide(color: AppColors.outlineVariant)),
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.lg),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(Gap.lg),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(color: AppColors.primaryContainer, shape: BoxShape.circle),
              child: const Icon(Icons.location_on_outlined, color: AppColors.primary, size: 20),
            ),
            const SizedBox(width: Gap.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: Gap.sm, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text(a.recipientName, style: AppText.titleSm),
                  if (a.label != null && a.label!.isNotEmpty) Tag.lavender(a.label!),
                  if (a.isDefault) const Tag('Default'),
                ]),
                const SizedBox(height: Gap.xs),
                Text(a.summary, style: AppText.bodyMd.copyWith(color: AppColors.onSurfaceVariant)),
                const SizedBox(height: Gap.xs),
                Text(a.phone, style: AppText.mono),
                if (a.zone != null) ...[
                  const SizedBox(height: Gap.xs),
                  Text('${a.zone!.name} • delivery ${a.zone!.fee.formatted}', style: AppText.bodySm),
                ],
              ]),
            ),
            ?trailing,
          ]),
        ),
      ),
    );
  }
}

class AddressFormScreen extends ConsumerStatefulWidget {
  const AddressFormScreen({super.key, this.addressId});
  final int? addressId;

  @override
  ConsumerState<AddressFormScreen> createState() => _AddressFormScreenState();
}

class _AddressFormScreenState extends ConsumerState<AddressFormScreen> {
  final _form = GlobalKey<FormState>();
  final _server = ServerErrors();
  final _c = {for (final k in ['label', 'recipient_name', 'phone', 'district', 'city', 'area', 'street', 'landmark']) k: TextEditingController()};
  int? _zoneId;
  bool _isDefault = false;
  bool _busy = false;
  bool _loaded = false;
  String? _error;

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _fill(List<Address> list) {
    if (_loaded) return;
    _loaded = true;
    final a = list.where((a) => a.id == widget.addressId).firstOrNull;
    if (a == null) {
      _isDefault = list.isEmpty; // the first address becomes the default
      return;
    }
    _c['label']!.text = a.label ?? '';
    _c['recipient_name']!.text = a.recipientName;
    _c['phone']!.text = a.phone;
    _c['district']!.text = a.district ?? '';
    _c['city']!.text = a.city;
    _c['area']!.text = a.area ?? '';
    _c['street']!.text = a.street ?? '';
    _c['landmark']!.text = a.landmark ?? '';
    _zoneId = a.zone?.id;
    _isDefault = a.isDefault;
  }

  Future<void> _save() async {
    _server.clear();
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final data = {
        for (final e in _c.entries) e.key: e.value.text.trim().isEmpty ? null : e.value.text.trim(),
        'delivery_zone_id': _zoneId,
        'is_default': _isDefault,
      };
      final saved = await ref.read(profileServiceProvider).saveAddress(data, id: widget.addressId);
      ref.invalidate(addressesProvider);
      if (mounted) context.pop(saved);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _server.absorb(e));
      _form.currentState!.validate();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(String key, String label, {String? hint, FormFieldValidator<String>? validator, TextInputType? keyboard}) => LabeledField(
        label: label,
        child: TextFormField(
          controller: _c[key],
          keyboardType: keyboard,
          textCapitalization: keyboard == null ? TextCapitalization.words : TextCapitalization.none,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(hintText: hint),
          validator: (v) => _server[key] ?? validator?.call(v),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final addresses = ref.watch(addressesProvider);
    final zones = ref.watch(deliveryZonesProvider);
    if (widget.addressId != null && addresses.isLoading) {
      return const Scaffold(appBar: DetailAppBar(title: 'Edit address'), body: LoadingView());
    }
    if (addresses.hasValue) _fill(addresses.value!);

    return Scaffold(
      appBar: DetailAppBar(title: widget.addressId == null ? 'New address' : 'Edit address'),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(Gap.page), children: [
          FormErrorBanner(_error),
          _field('recipient_name', 'Recipient name', hint: 'Who will receive the order', validator: (v) => Validators.required(v, 'Recipient name')),
          _field('phone', 'Phone number', hint: '0772 123456', keyboard: TextInputType.phone, validator: Validators.phone),
          LabeledField(
            label: 'Delivery area',
            child: zones.when(
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => TextButton(onPressed: () => ref.invalidate(deliveryZonesProvider), child: const Text('Couldn\'t load delivery areas. Retry')),
              data: (list) => DropdownButtonFormField<int>(
                initialValue: list.any((z) => z.id == _zoneId) ? _zoneId : null,
                isExpanded: true,
                hint: const Text('Choose your area'),
                items: [
                  for (final z in list)
                    DropdownMenuItem(value: z.id, child: Text('${z.name} — ${z.fee.formatted}', overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => setState(() => _zoneId = v),
                validator: (v) => _server['delivery_zone_id'] ?? (v == null ? 'Choose a delivery area' : null),
              ),
            ),
          ),
          _field('city', 'Town / city', hint: 'e.g. Kampala', validator: (v) => Validators.required(v, 'Town')),
          _field('district', 'District (optional)', hint: 'e.g. Wakiso'),
          _field('area', 'Area / neighbourhood (optional)', hint: 'e.g. Ntinda'),
          _field('street', 'Street and house (optional)', hint: 'e.g. Plot 12, Kiwatule Road'),
          _field('landmark', 'Landmark (optional)', hint: 'e.g. Opposite Shell petrol station'),
          _field('label', 'Label (optional)', hint: 'Home, Work...'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Use as my default address'),
            value: _isDefault,
            onChanged: (v) => setState(() => _isDefault = v),
          ),
          const SizedBox(height: Gap.lg),
          PrimaryButton(label: 'Save Address', onPressed: _save, loading: _busy),
        ]),
      ),
    );
  }
}
