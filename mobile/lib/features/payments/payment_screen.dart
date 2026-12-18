import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../config/env.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/validators.dart';
import '../../models/shopping.dart';
import '../../providers/catalogue_providers.dart';
import '../../providers/core_providers.dart';
import '../../providers/shop_providers.dart';
import '../../widgets/brand_header.dart';
import '../../widgets/buttons.dart';
import '../../widgets/form_helpers.dart';
import '../../widgets/state_views.dart';
import '../checkout/checkout_screen.dart';

enum _Stage { choose, waiting, failed }

/// Pays for an order with mobile money or card.
///
/// The app never decides that a payment succeeded: it asks the server, which verifies the
/// transaction with Flutterwave (reference, amount and currency) before marking the order paid.
class PaymentScreen extends ConsumerStatefulWidget {
  const PaymentScreen({super.key, required this.orderId, this.method});
  final int orderId;
  final String? method;

  /// How often and how long to ask the server for the result.
  static Duration pollEvery = const Duration(seconds: 4);
  static Duration pollFor = const Duration(minutes: 3);

  @override
  ConsumerState<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends ConsumerState<PaymentScreen> {
  final _form = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _server = ServerErrors();
  String? _method;
  Payment? _payment;
  _Stage _stage = _Stage.choose;
  String? _message;
  bool _busy = false;
  bool _initialised = false;
  Timer? _poll;
  DateTime? _pollUntil;

  /// One key per attempt, so a double tap or a retried request can't charge twice.
  String _attemptKey = const Uuid().v4();

  @override
  void dispose() {
    _poll?.cancel();
    _phone.dispose();
    super.dispose();
  }

  void _init(Order order) {
    if (_initialised) return;
    _initialised = true;
    _method = widget.method ?? order.paymentMethod;
    _phone.text = order.contactPhone ?? '';
    final p = order.latestPayment;
    // Pick up an attempt that is still running instead of starting a second one.
    if (p != null && !p.isFinal && order.canPay) {
      _payment = p;
      _method = p.method;
      _stage = _Stage.waiting;
      WidgetsBinding.instance.addPostFrameCallback((_) => _startPolling());
    }
  }

  bool get _isMobileMoney => _method == 'mtn_momo' || _method == 'airtel_money';

  Future<void> _pay(Order order) async {
    _server.clear();
    if (_isMobileMoney && !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final payment = await ref.read(paymentServiceProvider).initiate(
            orderId: order.id,
            method: _method!,
            phone: _isMobileMoney ? _phone.text.replaceAll(' ', '') : null,
            idempotencyKey: _attemptKey,
          );
      if (!mounted) return;
      setState(() => _payment = payment);
      if (payment.isFinal) return _applyResult(payment);
      setState(() => _stage = _Stage.waiting);
      if (payment.redirectUrl != null) {
        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PaymentWebView(url: payment.redirectUrl!, returnUrl: Env.paymentReturnUrl)));
        if (!mounted) return;
      }
      _startPolling();
    } catch (e) {
      if (!mounted) return;
      setState(() => _message = _server.absorb(e));
      _form.currentState?.validate();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _startPolling() {
    _poll?.cancel();
    _pollUntil = DateTime.now().add(PaymentScreen.pollFor);
    _checkNow();
    _poll = Timer.periodic(PaymentScreen.pollEvery, (_) => _checkNow());
  }

  Future<void> _checkNow() async {
    final p = _payment;
    if (p == null) return;
    try {
      final latest = await ref.read(paymentServiceProvider).status(p.id);
      if (!mounted) return;
      setState(() => _payment = latest);
      if (latest.isFinal) {
        _applyResult(latest);
      } else if (DateTime.now().isAfter(_pollUntil!)) {
        _poll?.cancel();
        setState(() => _message = 'We haven\'t received confirmation yet. If you approved the payment, tap "Check again" in a moment.');
      }
    } catch (_) {
      // Network blip: keep polling; the server state is the source of truth.
    }
  }

  void _applyResult(Payment p) {
    _poll?.cancel();
    ref.invalidate(orderProvider(widget.orderId));
    ref.invalidate(ordersProvider);
    if (p.isSuccessful) {
      context.pushReplacement('/order-confirmation/${widget.orderId}');
      return;
    }
    setState(() {
      _stage = _Stage.failed;
      _message = p.message ?? 'The payment was not completed.';
      _attemptKey = const Uuid().v4(); // a retry is a new attempt
    });
  }

  @override
  Widget build(BuildContext context) {
    final order = ref.watch(orderProvider(widget.orderId));
    return PopScope(
      canPop: _stage != _Stage.waiting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Waiting for your payment. You can leave and check it later under My Orders.')));
        }
      },
      child: Scaffold(
        appBar: const DetailAppBar(title: 'Payment'),
        body: order.when(
          loading: () => const LoadingView(label: 'Loading order'),
          error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(orderProvider(widget.orderId))),
          data: (o) {
            _init(o);
            if (o.isPaid) {
              return EmptyState(
                icon: Icons.check_circle_outline_rounded,
                title: 'This order is paid',
                message: 'Order ${o.orderNumber} has been paid.',
                actionLabel: 'View order',
                onAction: () => context.pushReplacement('/orders/${o.id}'),
              );
            }
            if (!o.canPay && _stage != _Stage.waiting) {
              return EmptyState(
                icon: Icons.info_outline_rounded,
                title: 'This order can\'t be paid online',
                message: o.isCancelled ? 'Order ${o.orderNumber} was cancelled${o.cancellationReason != null ? ': ${o.cancellationReason}' : '.'}' : 'Order ${o.orderNumber} is ${o.statusLabel.toLowerCase()}.',
                actionLabel: 'View order',
                onAction: () => context.pushReplacement('/orders/${o.id}'),
              );
            }
            return switch (_stage) {
              _Stage.waiting => _Waiting(order: o, method: _method!, payment: _payment, message: _message, onCheck: _startPolling, onRetry: () {
                  _poll?.cancel();
                  setState(() {
                    _stage = _Stage.choose;
                    _message = null;
                    _attemptKey = const Uuid().v4();
                  });
                }),
              _ => _choose(o),
            };
          },
        ),
      ),
    );
  }

  Widget _choose(Order o) {
    final methods = (ref.watch(storeSettingsProvider).value?.paymentMethods ?? const <String>[])
        .where((m) => m != 'cash_on_delivery' && PaymentMethodStyle.all.containsKey(m))
        .toList();
    if (_method != null && !methods.contains(_method) && methods.isNotEmpty) _method = methods.first;

    return Column(children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.all(Gap.page), children: [
          if (_stage == _Stage.failed)
            FormErrorBanner('Payment not completed. ${_message ?? ''} You can try again or use another method.')
          else
            FormErrorBanner(_message),
          SurfaceCard(
            color: AppColors.primaryContainer,
            borderColor: AppColors.primaryContainer,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Order ${o.orderNumber}', style: AppText.mono.copyWith(color: AppColors.onPrimaryContainer)),
              const SizedBox(height: Gap.xs),
              Text(o.total.formatted, style: AppText.price(AppText.headlineLg.copyWith(color: AppColors.onPrimaryContainer))),
              if (o.payBefore != null)
                Text('Your items are held until ${formatDateTime(o.payBefore!)}', style: AppText.bodySm.copyWith(color: AppColors.onPrimaryContainer)),
            ]),
          ),
          const SizedBox(height: Gap.xl),
          Text('Pay with', style: AppText.headlineSm),
          const SizedBox(height: Gap.sm),
          if (methods.isEmpty)
            const FormErrorBanner('Online payment is not available right now. Please contact the store.')
          else
            RadioGroup<String>(
              groupValue: _method,
              onChanged: (v) => setState(() => _method = v),
              child: Column(children: [
                for (final m in methods)
                  Padding(
                    padding: const EdgeInsets.only(bottom: Gap.sm),
                    child: RadioListTile<String>(
                      value: m,
                      controlAffinity: ListTileControlAffinity.trailing,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(Radii.lg),
                        side: BorderSide(color: m == _method ? AppColors.primary : AppColors.outlineVariant, width: m == _method ? 2 : 1),
                      ),
                      tileColor: AppColors.surfaceLowest,
                      title: Text(PaymentMethodStyle.all[m]!.label, style: AppText.titleSm),
                      subtitle: Text(PaymentMethodStyle.all[m]!.subtitle, style: AppText.bodySm),
                    ),
                  ),
              ]),
            ),
          if (_isMobileMoney) ...[
            const SizedBox(height: Gap.md),
            Form(
              key: _form,
              child: LabeledField(
                label: 'Mobile money number',
                child: TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(hintText: '0772 123456', prefixIcon: Icon(Icons.phone_android_rounded, size: 20)),
                  validator: (v) => _server['phone'] ?? Validators.phone(v),
                ),
              ),
            ),
            Text('You\'ll get a prompt on this phone. Enter your PIN to approve ${o.total.formatted}.', style: AppText.bodySm),
          ],
          if (_method == 'card')
            Text('You\'ll enter your card details on Flutterwave\'s secure page. Roselah Finds never sees or stores your card number.', style: AppText.bodySm),
        ]),
      ),
      StickyActionBar(
        child: PrimaryButton(
          label: _stage == _Stage.failed ? 'Try Again' : 'Pay ${o.total.formatted}',
          loading: _busy,
          onPressed: methods.isEmpty || _method == null ? null : () => _pay(o),
        ),
      ),
    ]);
  }
}

class _Waiting extends StatelessWidget {
  const _Waiting({required this.order, required this.method, required this.payment, required this.message, required this.onCheck, required this.onRetry});
  final Order order;
  final String method;
  final Payment? payment;
  final String? message;
  final VoidCallback onCheck;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final momo = method != 'card';
    return ListView(padding: const EdgeInsets.all(Gap.xl), children: [
      const SizedBox(height: Gap.xl),
      Center(
        child: Container(
          width: 96,
          height: 96,
          decoration: const BoxDecoration(color: AppColors.primaryContainer, shape: BoxShape.circle),
          child: Icon(momo ? Icons.phone_android_rounded : Icons.credit_card_rounded, size: 44, color: AppColors.primary),
        ),
      ),
      const SizedBox(height: Gap.xl),
      Semantics(
        liveRegion: true,
        child: Text(momo ? 'Check your phone' : 'Confirming your payment', style: AppText.headlineLg, textAlign: TextAlign.center),
      ),
      const SizedBox(height: Gap.sm),
      Text(
        momo
            ? 'Approve ${order.total.formatted} with your mobile money PIN. We\'ll confirm as soon as the network tells us.'
            : 'We\'re confirming your card payment with the bank. This usually takes a few seconds.',
        style: AppText.bodyMd.copyWith(color: AppColors.onSurfaceVariant),
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: Gap.xl),
      if (message == null) const Center(child: CircularProgressIndicator()) else FormErrorBanner(message),
      const SizedBox(height: Gap.xl),
      if (payment != null) Text('Reference ${payment!.reference}', style: AppText.mono, textAlign: TextAlign.center),
      const SizedBox(height: Gap.xl),
      if (message != null) ...[PrimaryButton(label: 'Check again', onPressed: onCheck), const SizedBox(height: Gap.md)],
      SecondaryButton(label: 'Use a different method', onPressed: onRetry),
      const SizedBox(height: Gap.md),
      TextButton(onPressed: () => context.go('/orders/${order.id}'), child: const Text('Check later in My Orders')),
    ]);
  }
}

/// Flutterwave's hosted page (card, or mobile money authorisation). Closes when it reaches [returnUrl].
class PaymentWebView extends StatefulWidget {
  const PaymentWebView({super.key, required this.url, required this.returnUrl});
  final String url;
  final String returnUrl;

  @override
  State<PaymentWebView> createState() => _PaymentWebViewState();
}

class _PaymentWebViewState extends State<PaymentWebView> {
  late final WebViewController _controller;
  int _progress = 0;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onProgress: (p) => setState(() => _progress = p),
        onNavigationRequest: (r) {
          if (r.url.startsWith(widget.returnUrl)) {
            _close();
            return NavigationDecision.prevent;
          }
          return NavigationDecision.navigate;
        },
        onPageStarted: (url) {
          if (url.startsWith(widget.returnUrl)) _close();
        },
      ))
      ..loadRequest(Uri.parse(widget.url));
  }

  void _close() {
    if (_closed || !mounted) return;
    _closed = true;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Secure payment'),
        leading: IconButton(tooltip: 'Close', icon: const Icon(Icons.close_rounded), onPressed: _close),
        bottom: _progress < 100 ? PreferredSize(preferredSize: const Size.fromHeight(2), child: LinearProgressIndicator(value: _progress / 100)) : null,
      ),
      body: WebViewWidget(controller: _controller),
    );
  }
}
