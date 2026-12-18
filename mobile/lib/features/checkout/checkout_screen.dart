import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../models/shopping.dart';
import '../../providers/catalogue_providers.dart';
import '../../providers/core_providers.dart';
import '../../providers/shop_providers.dart';
import '../../widgets/app_image.dart';
import '../../widgets/brand_header.dart';
import '../../widgets/buttons.dart';
import '../../widgets/form_helpers.dart';
import '../../widgets/state_views.dart';
import 'address_screens.dart';

/// Cart totals priced by the server for a delivery zone.
final cartQuoteProvider = FutureProvider.autoDispose.family<Cart, int?>((ref, zoneId) {
  ref.watch(cartProvider);
  return ref.watch(cartServiceProvider).get(deliveryZoneId: zoneId);
});

/// How each payment method looks on the checkout cards.
class PaymentMethodStyle {
  const PaymentMethodStyle(this.label, this.subtitle, this.badge, this.background, this.foreground, {this.icon});
  final String label;
  final String subtitle;
  final String badge;
  final IconData? icon;
  final Color background;
  final Color foreground;

  static const all = {
    'mtn_momo': PaymentMethodStyle('MTN Mobile Money', 'Approve on your phone with your PIN', 'M', AppColors.yellow, AppColors.onYellow),
    'airtel_money': PaymentMethodStyle('Airtel Money', 'Approve on your phone with your PIN', 'A', AppColors.errorContainer, AppColors.onErrorContainer),
    'card': PaymentMethodStyle('Visa / Mastercard', 'Pay securely on the card page', '', AppColors.tertiaryContainer, AppColors.onTertiaryContainer, icon: Icons.credit_card_rounded),
    'cash_on_delivery': PaymentMethodStyle('Cash on Delivery', 'Pay when your order arrives', '', AppColors.secondaryContainer, AppColors.onSecondaryContainer, icon: Icons.payments_outlined),
  };
}

/// Stitch "Checkout": delivery address, payment method, order summary, "Confirm & Pay".
class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  Address? _address;
  String? _method;
  final _instructions = TextEditingController();
  bool _placing = false;
  String? _error;

  @override
  void dispose() {
    _instructions.dispose();
    super.dispose();
  }

  Future<void> _chooseAddress() async {
    final picked = await context.push<Address>('/addresses?select=1');
    if (picked != null) setState(() => _address = picked);
  }

  Future<void> _addAddress() async {
    final created = await context.push<Address>('/addresses/new');
    if (created != null) setState(() => _address = created);
  }

  Future<void> _place(Address address, String method) async {
    setState(() {
      _placing = true;
      _error = null;
    });
    try {
      final order = await ref.read(orderServiceProvider).checkout(
            addressId: address.id,
            paymentMethod: method,
            instructions: _instructions.text,
          );
      ref.invalidate(cartProvider);
      ref.invalidate(ordersProvider);
      if (!mounted) return;
      if (order.canPay) {
        context.pushReplacement('/payment/${order.id}?method=$method');
      } else {
        context.pushReplacement('/order-confirmation/${order.id}');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
      ref.invalidate(cartProvider); // prices or stock may have changed
    } finally {
      if (mounted) setState(() => _placing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final addresses = ref.watch(addressesProvider);
    final settings = ref.watch(storeSettingsProvider);
    final address = _address ?? addresses.value?.where((a) => a.isDefault).firstOrNull ?? addresses.value?.firstOrNull;
    final methods = (settings.value ?? StoreSettings.fallback).paymentMethods.where(PaymentMethodStyle.all.containsKey).toList();
    final method = (_method != null && methods.contains(_method)) ? _method : (methods.isEmpty ? null : methods.first);
    final quote = ref.watch(cartQuoteProvider(address?.zone?.id));

    return Scaffold(
      appBar: const DetailAppBar(
        title: 'Checkout',
        trailing: Tooltip(message: 'Secure checkout', child: Icon(Icons.lock_outline_rounded, size: 20, color: AppColors.success)),
      ),
      body: addresses.isLoading || settings.isLoading
          ? const LoadingView()
          : addresses.hasError
              ? ErrorView(error: addresses.error!, onRetry: () => ref.invalidate(addressesProvider))
              : Column(children: [
                  Expanded(
                    child: ListView(padding: const EdgeInsets.all(Gap.page), children: [
                      FormErrorBanner(_error),
                      _SectionTitle(icon: Icons.location_on_outlined, title: 'Delivery address', action: address == null ? null : 'Change', onAction: _chooseAddress),
                      const SizedBox(height: Gap.sm),
                      if (address == null)
                        SecondaryButton(label: 'Add a delivery address', icon: Icons.add_location_alt_outlined, onPressed: _addAddress)
                      else
                        AddressCard(address: address, onTap: _chooseAddress),
                      const SizedBox(height: Gap.xl),
                      const _SectionTitle(icon: Icons.account_balance_wallet_outlined, title: 'Payment method'),
                      const SizedBox(height: Gap.sm),
                      if (methods.isEmpty)
                        const FormErrorBanner('No payment methods are available right now. Please contact the store.')
                      else
                        RadioGroup<String>(
                          groupValue: method,
                          onChanged: (v) => setState(() => _method = v),
                          child: Column(children: [
                            for (final m in methods) ...[_PaymentOption(method: m, selected: m == method), const SizedBox(height: Gap.sm)],
                          ]),
                        ),
                      const SizedBox(height: Gap.lg),
                      LabeledField(
                        label: 'Delivery instructions (optional)',
                        child: TextField(
                          controller: _instructions,
                          maxLines: 2,
                          maxLength: 500,
                          decoration: const InputDecoration(hintText: 'e.g. Call when you reach the gate', counterText: ''),
                        ),
                      ),
                      _SummaryCard(quote: quote, hasZone: address?.zone != null),
                    ]),
                  ),
                  StickyActionBar(
                    child: PrimaryButton(
                      label: method == 'cash_on_delivery'
                          ? 'Place Order ${quote.value != null ? '• ${quote.value!.total.formatted}' : ''}'
                          : 'Confirm & Pay ${quote.value?.total.formatted ?? ''}',
                      loading: _placing,
                      onPressed: address == null || method == null || quote.value == null || !(quote.value!.canCheckout) ? null : () => _place(address, method),
                    ),
                  ),
                ]),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.icon, required this.title, this.action, this.onAction});
  final IconData icon;
  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Row(children: [
        Icon(icon, size: 20, color: AppColors.primary),
        const SizedBox(width: Gap.sm),
        Expanded(child: Semantics(header: true, child: Text(title, style: AppText.headlineSm))),
        if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
      ]);
}

class _PaymentOption extends StatelessWidget {
  const _PaymentOption({required this.method, required this.selected});
  final String method;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final s = PaymentMethodStyle.all[method]!;
    return Material(
      color: AppColors.surfaceLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.lg),
        side: BorderSide(color: selected ? AppColors.primary : AppColors.outlineVariant, width: selected ? 2 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: RadioListTile<String>(
        value: method,
        controlAffinity: ListTileControlAffinity.trailing,
        secondary: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: s.background, borderRadius: BorderRadius.circular(Radii.md)),
          alignment: Alignment.center,
          child: s.icon != null ? Icon(s.icon, color: s.foreground, size: 20) : Text(s.badge, style: AppText.headlineSm.copyWith(color: s.foreground)),
        ),
        title: Text(s.label, style: AppText.titleSm),
        subtitle: Text(s.subtitle, style: AppText.bodySm),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.quote, required this.hasZone});
  final AsyncValue<Cart> quote;
  final bool hasZone;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      child: quote.when(
        loading: () => const LoadingView(label: 'Updating totals'),
        error: (e, _) => Text(e.toString(), style: AppText.bodyMd.copyWith(color: AppColors.error)),
        data: (c) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Order summary', style: AppText.headlineSm),
          const SizedBox(height: Gap.md),
          for (final l in c.items)
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.sm),
              child: Row(children: [
                ExcludeSemantics(child: AppImage(l.imageUrl, width: 44, height: 44, radius: Radii.sm)),
                const SizedBox(width: Gap.md),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(l.name, style: AppText.titleSm, maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text([l.variant, 'Qty ${l.quantity}'].whereType<String>().join(' • '), style: AppText.bodySm),
                    if (l.issue != null) Text(l.issue!, style: AppText.bodySm.copyWith(color: AppColors.error)),
                  ]),
                ),
                Text(l.lineTotal.formatted, style: AppText.price(AppText.titleSm)),
              ]),
            ),
          const Divider(height: Gap.xl),
          SummaryRow('Subtotal', c.subtotal.formatted),
          if (c.discountTotal.amount > 0) SummaryRow('Savings', '- ${c.discountTotal.formatted}', valueColor: AppColors.success),
          SummaryRow('Delivery', hasZone ? c.deliveryFee.formatted : 'Choose an address'),
          const Divider(height: Gap.xl),
          SummaryRow('Total', c.total.formatted, emphasis: true),
        ]),
      ),
    );
  }
}
