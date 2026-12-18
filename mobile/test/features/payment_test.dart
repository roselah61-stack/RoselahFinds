import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:roselah_finds/features/payments/payment_screen.dart';
import 'package:roselah_finds/models/shopping.dart';
import 'package:roselah_finds/providers/catalogue_providers.dart';
import 'package:roselah_finds/providers/core_providers.dart';
import 'package:roselah_finds/services/shop_service.dart';

import '../support/fixtures.dart';
import '../support/harness.dart';

class MockOrders extends Mock implements OrderService {}

class MockPayments extends Mock implements PaymentService {}

const settings = StoreSettings(storeName: 'Roselah Finds', slogan: 'x', paymentMethods: ['mtn_momo', 'airtel_money', 'cash_on_delivery']);

void main() {
  late MockOrders orders;
  late MockPayments payments;

  setUp(() {
    orders = MockOrders();
    payments = MockPayments();
    PaymentScreen.pollEvery = const Duration(seconds: 1);
    PaymentScreen.pollFor = const Duration(seconds: 5);
  });

  Future<void> pump(WidgetTester tester) => pumpScreen(tester, const PaymentScreen(orderId: 3, method: 'mtn_momo'), user: testUser, overrides: [
        orderServiceProvider.overrideWithValue(orders),
        paymentServiceProvider.overrideWithValue(payments),
        storeSettingsProvider.overrideWith((_) async => settings),
      ]);

  void stubInitiate(Map<String, dynamic> json) => when(() => payments.initiate(
        orderId: any(named: 'orderId'),
        method: any(named: 'method'),
        phone: any(named: 'phone'),
        idempotencyKey: any(named: 'idempotencyKey'),
      )).thenAnswer((_) async => Payment.fromJson(json));

  testWidgets('waits for the server to verify before showing success', (tester) async {
    when(() => orders.get(3)).thenAnswer((_) async => order());
    stubInitiate(paymentJson(status: 'processing'));
    var checks = 0;
    when(() => payments.status(7)).thenAnswer((_) async => Payment.fromJson(paymentJson(status: ++checks < 3 ? 'processing' : 'successful')));

    await pump(tester);
    expect(find.text('UGX 90,000'), findsWidgets);
    await tester.tap(find.text('Pay UGX 90,000'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Check your phone'), findsOneWidget, reason: 'the app does not assume success');
    verify(() => payments.initiate(orderId: 3, method: 'mtn_momo', phone: '0772123456', idempotencyKey: any(named: 'idempotencyKey'))).called(1);

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Check your phone'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('route:/order-confirmation/3'), findsOneWidget);
  });

  testWidgets('a failed payment can be retried with a new idempotency key', (tester) async {
    when(() => orders.get(3)).thenAnswer((_) async => order());
    stubInitiate(paymentJson(status: 'failed', message: 'Insufficient balance'));

    await pump(tester);
    await tester.tap(find.text('Pay UGX 90,000'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Insufficient balance'), findsOneWidget);
    expect(find.text('Try Again'), findsOneWidget);
    await tester.tap(find.text('Try Again'));
    await tester.pumpAndSettle();

    final keys = verify(() => payments.initiate(orderId: 3, method: 'mtn_momo', phone: any(named: 'phone'), idempotencyKey: captureAny(named: 'idempotencyKey'))).captured;
    expect(keys, hasLength(2));
    expect(keys[0], isNot(keys[1]));
  });

  testWidgets('a mobile money number is required', (tester) async {
    when(() => orders.get(3)).thenAnswer((_) async => order());
    await pump(tester);
    await tester.enterText(find.byType(TextFormField).first, '123');
    await tester.tap(find.text('Pay UGX 90,000'));
    await tester.pump();
    expect(find.textContaining('valid phone number'), findsOneWidget);
    verifyNever(() => payments.initiate(orderId: any(named: 'orderId'), method: any(named: 'method'), phone: any(named: 'phone'), idempotencyKey: any(named: 'idempotencyKey')));
  });

  testWidgets('resumes an attempt that is still running instead of charging again', (tester) async {
    when(() => orders.get(3)).thenAnswer((_) async => order(latestPayment: paymentJson(status: 'processing')));
    when(() => payments.status(7)).thenAnswer((_) async => Payment.fromJson(paymentJson(status: 'processing')));

    await pump(tester);
    expect(find.text('Check your phone'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    expect(find.text('Check again'), findsOneWidget, reason: 'stops polling after the time limit and lets the customer re-check');
    verifyNever(() => payments.initiate(orderId: any(named: 'orderId'), method: any(named: 'method'), phone: any(named: 'phone'), idempotencyKey: any(named: 'idempotencyKey')));
  });

  testWidgets('a paid order is not offered for payment again', (tester) async {
    when(() => orders.get(3)).thenAnswer((_) async => order(status: 'confirmed', paymentStatus: 'paid', canPay: false));
    await pump(tester);
    expect(find.text('This order is paid'), findsOneWidget);
    expect(find.text('Pay UGX 90,000'), findsNothing);
  });
}
