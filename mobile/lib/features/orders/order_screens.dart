import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../models/shopping.dart';
import '../../providers/core_providers.dart';
import '../../providers/shop_providers.dart';
import '../../widgets/app_image.dart';
import '../../widgets/brand_header.dart';
import '../../widgets/buttons.dart';
import '../../widgets/chips.dart';
import '../../widgets/form_helpers.dart';
import '../../widgets/state_views.dart';

/// Colour of an order status tag.
Tag statusTag(Order o) => switch (o.status) {
      'delivered' => Tag(o.statusLabel, background: AppColors.tertiaryContainer, foreground: AppColors.onTertiaryContainer),
      'cancelled' => Tag(o.statusLabel, background: AppColors.errorContainer, foreground: AppColors.onErrorContainer),
      'pending' => Tag(o.statusLabel),
      _ => Tag.lavender(o.statusLabel),
    };

String paymentLine(Order o) => switch (o.paymentStatus) {
      'paid' => 'Paid • ${o.paymentMethodLabel}',
      'refunded' => 'Refunded • ${o.paymentMethodLabel}',
      'failed' => 'Payment failed • ${o.paymentMethodLabel}',
      _ => o.paymentMethod == 'cash_on_delivery' ? 'Pay on delivery' : 'Awaiting payment • ${o.paymentMethodLabel}',
    };

/// Shown after checkout (cash on delivery) or after a verified online payment.
class OrderConfirmationScreen extends ConsumerWidget {
  const OrderConfirmationScreen({super.key, required this.orderId});
  final int orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = ref.watch(orderProvider(orderId));
    return Scaffold(
      body: SafeArea(
        child: order.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(orderProvider(orderId))),
          data: (o) => ListView(padding: const EdgeInsets.all(Gap.xl), children: [
            const SizedBox(height: Gap.xl),
            Center(
              child: Container(
                width: 96,
                height: 96,
                decoration: const BoxDecoration(color: AppColors.tertiaryContainer, shape: BoxShape.circle),
                child: const Icon(Icons.check_rounded, size: 52, color: AppColors.onTertiaryContainer),
              ),
            ),
            const SizedBox(height: Gap.xl),
            Semantics(header: true, child: Text(o.isPaid ? 'Payment received!' : 'Order placed!', style: AppText.displayMobile, textAlign: TextAlign.center)),
            const SizedBox(height: Gap.sm),
            Text(
              o.isPaid
                  ? 'Thank you! We\'ve confirmed your payment and are getting your finds ready.'
                  : 'Thank you! We\'ll call you to confirm delivery. Please have ${o.total.formatted} ready when your order arrives.',
              style: AppText.bodyMd.copyWith(color: AppColors.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: Gap.xl),
            SurfaceCard(
              child: Column(children: [
                SummaryRow('Order number', o.orderNumber),
                SummaryRow('Items', '${o.itemCount ?? o.items.fold<int>(0, (a, l) => a + l.quantity)}'),
                SummaryRow('Payment', paymentLine(o)),
                if (o.addressLine.isNotEmpty) SummaryRow('Deliver to', o.addressLine),
                const Divider(height: Gap.xl),
                SummaryRow('Total', o.total.formatted, emphasis: true),
              ]),
            ),
            const SizedBox(height: Gap.xl),
            PrimaryButton(label: 'Track Order', onPressed: () => context.go('/orders/${o.id}')),
            const SizedBox(height: Gap.md),
            SecondaryButton(label: 'Continue Shopping', onPressed: () => context.go('/home')),
          ]),
        ),
      ),
    );
  }
}

class OrdersScreen extends ConsumerWidget {
  const OrdersScreen({super.key});

  static const _filters = [('all', 'All'), ('active', 'Active'), ('completed', 'Completed'), ('cancelled', 'Cancelled')];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: _filters.length,
      child: Scaffold(
        appBar: const DetailAppBar(title: 'My Orders'),
        body: Column(children: [
          Material(
            color: AppColors.surfaceLowest,
            child: TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              labelStyle: AppText.labelLg,
              indicatorColor: AppColors.primary,
              labelColor: AppColors.onSurface,
              unselectedLabelColor: AppColors.onSurfaceVariant,
              tabs: [for (final f in _filters) Tab(text: f.$2)],
            ),
          ),
          Expanded(child: TabBarView(children: [for (final f in _filters) _OrderList(filter: f.$1)])),
        ]),
      ),
    );
  }
}

class _OrderList extends ConsumerWidget {
  const _OrderList({required this.filter});
  final String filter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(ordersProvider(filter));
    return orders.when(
      loading: () => const LoadingView(label: 'Loading orders'),
      error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(ordersProvider(filter))),
      data: (list) => RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => ref.refresh(ordersProvider(filter).future).catchError((_) => <Order>[]),
        child: list.isEmpty
            ? ListView(children: [
                EmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: filter == 'all' ? 'No orders yet' : 'Nothing here',
                  message: filter == 'all' ? 'When you place an order it will show up here.' : 'You have no ${filter == 'active' ? 'active' : filter} orders.',
                  actionLabel: filter == 'all' ? 'Start Shopping' : null,
                  onAction: () => context.go('/home'),
                ),
              ])
            : ListView.separated(
                padding: const EdgeInsets.all(Gap.page),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: Gap.md),
                itemBuilder: (_, i) => _OrderCard(order: list[i]),
              ),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    final o = order;
    return Material(
      color: AppColors.surfaceLowest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.lg), side: const BorderSide(color: AppColors.outlineVariant)),
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.lg),
        onTap: () => context.push('/orders/${o.id}'),
        child: Padding(
          padding: const EdgeInsets.all(Gap.md),
          child: Row(children: [
            ExcludeSemantics(child: AppImage(o.previewImage, width: 64, height: 64, radius: Radii.md)),
            const SizedBox(width: Gap.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(o.orderNumber, style: AppText.mono.copyWith(color: AppColors.onSurface))),
                  statusTag(o),
                ]),
                const SizedBox(height: Gap.xs),
                Text('${formatDate(o.placedAt)} • ${o.itemCount ?? 0} ${o.itemCount == 1 ? 'item' : 'items'}', style: AppText.bodySm),
                const SizedBox(height: Gap.xs),
                Row(children: [
                  Expanded(child: Text(paymentLine(o), style: AppText.bodySm, maxLines: 1, overflow: TextOverflow.ellipsis)),
                  Text(o.total.formatted, style: AppText.price(AppText.titleSm)),
                ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class OrderDetailScreen extends ConsumerStatefulWidget {
  const OrderDetailScreen({super.key, required this.orderId});
  final int orderId;

  @override
  ConsumerState<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends ConsumerState<OrderDetailScreen> {
  bool _cancelling = false;

  Future<void> _cancel(Order o) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Cancel this order?'),
        content: Text('Order ${o.orderNumber} will be cancelled and the items released.${o.isPaid ? ' We\'ll contact you about your refund.' : ''}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep order')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Cancel order')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _cancelling = true);
    try {
      await ref.read(orderServiceProvider).cancel(o.id);
      ref.invalidate(orderProvider(o.id));
      ref.invalidate(ordersProvider);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = ref.watch(orderProvider(widget.orderId));
    return Scaffold(
      appBar: DetailAppBar(title: order.value?.orderNumber ?? 'Order'),
      body: order.when(
        loading: () => const LoadingView(label: 'Loading order'),
        error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(orderProvider(widget.orderId))),
        data: (o) => Column(children: [
          Expanded(
            child: RefreshIndicator(
              color: AppColors.primary,
              onRefresh: () => ref.refresh(orderProvider(o.id).future),
              child: ListView(padding: const EdgeInsets.all(Gap.page), children: [
                Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(o.orderNumber, style: AppText.mono.copyWith(color: AppColors.onSurface, fontSize: 14)),
                      Text('Placed ${formatDateTime(o.placedAt)}', style: AppText.bodySm),
                    ]),
                  ),
                  statusTag(o),
                ]),
                if (o.canPay) ...[
                  const SizedBox(height: Gap.lg),
                  SurfaceCard(
                    color: AppColors.primaryContainer,
                    borderColor: AppColors.primaryContainer,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Payment needed', style: AppText.titleMd.copyWith(color: AppColors.onPrimaryContainer)),
                      Text(
                        o.payBefore != null ? 'Pay by ${formatDateTime(o.payBefore!)} or the order will be cancelled and the items released.' : 'Complete payment to confirm this order.',
                        style: AppText.bodySm.copyWith(color: AppColors.onPrimaryContainer),
                      ),
                      const SizedBox(height: Gap.md),
                      PrimaryButton(label: 'Pay ${o.total.formatted}', onPressed: () => context.push('/payment/${o.id}?method=${o.paymentMethod}')),
                    ]),
                  ),
                ],
                const SizedBox(height: Gap.xl),
                Text('Order tracking', style: AppText.headlineSm),
                const SizedBox(height: Gap.md),
                OrderTimeline(steps: o.timeline),
                if (o.courierName != null || o.trackingNumber != null) ...[
                  const SizedBox(height: Gap.lg),
                  SurfaceCard(
                    child: Row(children: [
                      const Icon(Icons.local_shipping_outlined, color: AppColors.primary),
                      const SizedBox(width: Gap.md),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          if (o.courierName != null) Text('Courier: ${o.courierName}', style: AppText.titleSm),
                          if (o.trackingNumber != null) Text('Tracking ${o.trackingNumber}', style: AppText.mono),
                        ]),
                      ),
                      if (o.courierPhone != null)
                        IconButton(
                          tooltip: 'Call courier',
                          icon: const Icon(Icons.call_outlined, color: AppColors.primary),
                          onPressed: () => launchUrl(Uri(scheme: 'tel', path: o.courierPhone)),
                        ),
                    ]),
                  ),
                ],
                const SizedBox(height: Gap.xl),
                Text('Items', style: AppText.headlineSm),
                const SizedBox(height: Gap.md),
                for (final l in o.items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: Gap.md),
                    child: InkWell(
                      onTap: l.productSlug == null ? null : () => context.push('/product/${l.productSlug}'),
                      child: Row(children: [
                        ExcludeSemantics(child: AppImage(l.imageUrl, width: 56, height: 56, radius: Radii.md)),
                        const SizedBox(width: Gap.md),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(l.name, style: AppText.titleSm),
                            Text([l.variant, '${l.quantity} × ${l.unitPrice.formatted}'].whereType<String>().join(' • '), style: AppText.bodySm),
                          ]),
                        ),
                        Text(l.lineTotal.formatted, style: AppText.price(AppText.titleSm)),
                      ]),
                    ),
                  ),
                SurfaceCard(
                  child: Column(children: [
                    SummaryRow('Subtotal', o.subtotal.formatted),
                    if (o.discountTotal.amount > 0) SummaryRow('Savings', '- ${o.discountTotal.formatted}', valueColor: AppColors.success),
                    SummaryRow('Delivery', o.deliveryFee.formatted),
                    const Divider(height: Gap.xl),
                    SummaryRow('Total', o.total.formatted, emphasis: true),
                    const SizedBox(height: Gap.sm),
                    SummaryRow('Payment', paymentLine(o)),
                  ]),
                ),
                const SizedBox(height: Gap.xl),
                Text('Delivery address', style: AppText.headlineSm),
                const SizedBox(height: Gap.sm),
                Text([o.shippingAddress['recipient_name'], o.addressLine, o.shippingAddress['landmark']].where((e) => e != null && '$e'.isNotEmpty).join('\n'), style: AppText.bodyMd),
                if (o.shippingAddress['phone'] != null) Text('${o.shippingAddress['phone']}', style: AppText.mono),
                if (o.deliveryInstructions != null) ...[
                  const SizedBox(height: Gap.sm),
                  Text('Note: ${o.deliveryInstructions}', style: AppText.bodySm),
                ],
                const SizedBox(height: Gap.xl),
              ]),
            ),
          ),
          if (o.status == 'pending')
            StickyActionBar(
              child: SecondaryButton(label: _cancelling ? 'Cancelling…' : 'Cancel Order', icon: Icons.close_rounded, onPressed: _cancelling ? null : () => _cancel(o)),
            ),
        ]),
      ),
    );
  }
}

/// Vertical status timeline: Order placed → Confirmed → ... → Delivered.
class OrderTimeline extends StatelessWidget {
  const OrderTimeline({super.key, required this.steps});
  final List<TimelineStep> steps;

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      for (var i = 0; i < steps.length; i++)
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              width: 28,
              child: Column(children: [
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: steps[i].status == 'cancelled' ? AppColors.error : (steps[i].done ? AppColors.primary : AppColors.surfaceLowest),
                    border: Border.all(color: steps[i].done ? Colors.transparent : AppColors.outlineVariant, width: 2),
                  ),
                  child: steps[i].done ? Icon(steps[i].status == 'cancelled' ? Icons.close_rounded : Icons.check_rounded, size: 14, color: Colors.white) : null,
                ),
                if (i < steps.length - 1)
                  Expanded(child: Container(width: 2, color: steps[i + 1].done ? AppColors.primary : AppColors.outlineVariant)),
              ]),
            ),
            const SizedBox(width: Gap.md),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: Gap.lg),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(steps[i].label, style: AppText.titleSm.copyWith(color: steps[i].done ? AppColors.onSurface : AppColors.onSurfaceVariant)),
                  if (steps[i].reachedAt != null) Text(formatDateTime(steps[i].reachedAt!), style: AppText.bodySm),
                  if (steps[i].note != null && steps[i].note!.isNotEmpty) Text(steps[i].note!, style: AppText.bodySm),
                ]),
              ),
            ),
          ]),
        ),
    ]);
  }
}
