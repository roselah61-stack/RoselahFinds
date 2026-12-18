import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:roselah_finds/core/network/api_exception.dart';
import 'package:roselah_finds/features/cart/cart_screen.dart';
import 'package:roselah_finds/features/checkout/checkout_screen.dart';
import 'package:roselah_finds/features/products/product_listing_screen.dart';
import 'package:roselah_finds/models/catalogue.dart';
import 'package:roselah_finds/models/json.dart';
import 'package:roselah_finds/models/shopping.dart';
import 'package:roselah_finds/providers/catalogue_providers.dart';
import 'package:roselah_finds/providers/core_providers.dart';
import 'package:roselah_finds/services/auth_service.dart';
import 'package:roselah_finds/services/catalogue_service.dart';
import 'package:roselah_finds/services/shop_service.dart';

import '../support/fixtures.dart';
import '../support/harness.dart';

class MockCatalogue extends Mock implements CatalogueService {}

class MockCart extends Mock implements CartService {}

class MockProfile extends Mock implements ProfileService {}

class MockOrders extends Mock implements OrderService {}

const settings = StoreSettings(storeName: 'Roselah Finds', slogan: 'x', paymentMethods: ['mtn_momo', 'cash_on_delivery']);

void main() {
  setUpAll(() => registerFallbackValue(const ProductQuery()));

  group('product listing', () {
    testWidgets('shows products from the API with the total', (tester) async {
      final catalogue = MockCatalogue();
      when(() => catalogue.categories()).thenAnswer((_) async => []);
      when(() => catalogue.products(any(), page: any(named: 'page'))).thenAnswer((_) async => Paginated(items: [product(1, name: 'Woven Tote Bag'), product(2, name: 'Silk Scarf', price: 45000, original: 60000)], page: 1, lastPage: 1, total: 2));

      await pumpScreen(tester, const ProductListingScreen(title: 'Shop Catalogue', query: ProductQuery()), overrides: [catalogueServiceProvider.overrideWithValue(catalogue)]);

      expect(find.text('2 finds'), findsOneWidget);
      expect(find.text('Woven Tote Bag'), findsOneWidget);
      expect(find.text('Silk Scarf'), findsOneWidget);
      expect(find.text('-25%'), findsOneWidget);
    });

    testWidgets('empty results offer to clear filters', (tester) async {
      final catalogue = MockCatalogue();
      when(() => catalogue.categories()).thenAnswer((_) async => []);
      when(() => catalogue.products(any(), page: any(named: 'page'))).thenAnswer((_) async => const Paginated<ProductSummary>(items: [], page: 1, lastPage: 1, total: 0));

      await pumpScreen(tester, const ProductListingScreen(title: 'Sale', query: ProductQuery(onSale: true)), overrides: [catalogueServiceProvider.overrideWithValue(catalogue)]);

      expect(find.text('No finds match'), findsOneWidget);
      expect(find.text('Filter (1)'), findsOneWidget);
      await tester.tap(find.text('Clear filters'));
      await tester.pumpAndSettle();
      expect(find.text('Filter'), findsOneWidget);
      verify(() => catalogue.products(const ProductQuery(), page: 1)).called(1);
    });

    testWidgets('shows a retry when the API is unreachable', (tester) async {
      final catalogue = MockCatalogue();
      when(() => catalogue.categories()).thenAnswer((_) async => []);
      when(() => catalogue.products(any(), page: any(named: 'page'))).thenThrow(ApiException('You appear to be offline.'));

      await pumpScreen(tester, const ProductListingScreen(title: 'Shop', query: ProductQuery()), overrides: [catalogueServiceProvider.overrideWithValue(catalogue)]);
      expect(find.text('You\'re offline'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });
  });

  group('cart', () {
    testWidgets('lists lines and server totals', (tester) async {
      final cartService = MockCart();
      when(() => cartService.get(deliveryZoneId: any(named: 'deliveryZoneId'))).thenAnswer((_) async => cart([cartLineJson(1, qty: 2)]));

      await pumpScreen(tester, const CartScreen(), user: testUser, overrides: [
        cartServiceProvider.overrideWithValue(cartService),
        storeSettingsProvider.overrideWith((_) async => settings),
      ]);

      expect(find.text('Woven Tote Bag'), findsOneWidget);
      expect(find.text('2 items'), findsOneWidget);
      expect(find.text('UGX 170,000'), findsNWidgets(3)); // line, subtotal, total
      await tester.tap(find.text('Proceed to Checkout'));
      await tester.pumpAndSettle();
      expect(find.text('route:/checkout'), findsOneWidget);
    });

    testWidgets('blocks checkout when a line has a stock problem', (tester) async {
      final cartService = MockCart();
      when(() => cartService.get(deliveryZoneId: any(named: 'deliveryZoneId'))).thenAnswer((_) async => cart([cartLineJson(1, issue: 'Only 1 left')]));

      await pumpScreen(tester, const CartScreen(), user: testUser, overrides: [
        cartServiceProvider.overrideWithValue(cartService),
        storeSettingsProvider.overrideWith((_) async => settings),
      ]);

      expect(find.text('Only 1 left'), findsOneWidget);
      final button = tester.widget<FilledButton>(find.ancestor(of: find.text('Proceed to Checkout'), matching: find.byType(FilledButton)));
      expect(button.onPressed, isNull);
    });

    testWidgets('empty cart invites the customer to shop', (tester) async {
      final cartService = MockCart();
      when(() => cartService.get(deliveryZoneId: any(named: 'deliveryZoneId'))).thenAnswer((_) async => cart([]));
      await pumpScreen(tester, const CartScreen(), user: testUser, overrides: [cartServiceProvider.overrideWithValue(cartService)]);
      expect(find.text('Your cart is empty'), findsOneWidget);
    });
  });

  group('checkout', () {
    late MockCart cartService;
    late MockProfile profile;
    late MockOrders orders;

    setUp(() {
      cartService = MockCart();
      profile = MockProfile();
      orders = MockOrders();
      when(() => cartService.get(deliveryZoneId: any(named: 'deliveryZoneId'))).thenAnswer((i) async => cart([cartLineJson(1)], delivery: i.namedArguments[#deliveryZoneId] == null ? 0 : 5000));
    });

    List overrides() => [
          cartServiceProvider.overrideWithValue(cartService),
          profileServiceProvider.overrideWithValue(profile),
          orderServiceProvider.overrideWithValue(orders),
          storeSettingsProvider.overrideWith((_) async => settings),
        ];

    testWidgets('without an address the order cannot be placed', (tester) async {
      when(() => profile.addresses()).thenAnswer((_) async => []);
      await pumpScreen(tester, const CheckoutScreen(), user: testUser, overrides: [...overrides()]);

      expect(find.text('Add a delivery address'), findsOneWidget);
      final pay = tester.widget<FilledButton>(find.ancestor(of: find.textContaining('Confirm & Pay'), matching: find.byType(FilledButton)));
      expect(pay.onPressed, isNull);
    });

    testWidgets('shows only enabled methods and prices delivery for the address zone', (tester) async {
      when(() => profile.addresses()).thenAnswer((_) async => [address()]);
      await pumpScreen(tester, const CheckoutScreen(), user: testUser, overrides: [...overrides()]);

      expect(find.text('MTN Mobile Money'), findsOneWidget);
      expect(find.text('Cash on Delivery'), findsOneWidget);
      expect(find.text('Airtel Money'), findsNothing);
      expect(find.text('Visa / Mastercard'), findsNothing);
      await tester.dragUntilVisible(find.text('UGX 5,000'), find.byType(ListView).first, const Offset(0, -200));
      expect(find.text('UGX 90,000'), findsWidgets);
      verify(() => cartService.get(deliveryZoneId: 1)).called(greaterThan(0));
    });

    testWidgets('online payment goes to the payment screen, never straight to success', (tester) async {
      when(() => profile.addresses()).thenAnswer((_) async => [address()]);
      when(() => orders.checkout(addressId: any(named: 'addressId'), paymentMethod: any(named: 'paymentMethod'), contactPhone: any(named: 'contactPhone'), instructions: any(named: 'instructions')))
          .thenAnswer((_) async => order());
      await pumpScreen(tester, const CheckoutScreen(), user: testUser, overrides: [...overrides()]);

      await tester.tap(find.textContaining('Confirm & Pay'));
      await tester.pumpAndSettle();
      expect(find.text('route:/payment/3?method=mtn_momo'), findsOneWidget);
    });

    testWidgets('cash on delivery goes to the confirmation', (tester) async {
      when(() => profile.addresses()).thenAnswer((_) async => [address()]);
      when(() => orders.checkout(addressId: any(named: 'addressId'), paymentMethod: any(named: 'paymentMethod'), contactPhone: any(named: 'contactPhone'), instructions: any(named: 'instructions')))
          .thenAnswer((_) async => order(method: 'cash_on_delivery', canPay: false));
      await pumpScreen(tester, const CheckoutScreen(), user: testUser, overrides: [...overrides()]);

      await tester.tap(find.text('Cash on Delivery'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Place Order'));
      await tester.pumpAndSettle();
      expect(find.text('route:/order-confirmation/3'), findsOneWidget);
      verify(() => orders.checkout(addressId: 1, paymentMethod: 'cash_on_delivery', contactPhone: null, instructions: '')).called(1);
    });

    testWidgets('a stock conflict is shown and the order is not placed', (tester) async {
      when(() => profile.addresses()).thenAnswer((_) async => [address()]);
      when(() => orders.checkout(addressId: any(named: 'addressId'), paymentMethod: any(named: 'paymentMethod'), contactPhone: any(named: 'contactPhone'), instructions: any(named: 'instructions')))
          .thenThrow(ApiException('Woven Tote Bag only has 0 left.', statusCode: 409));
      await pumpScreen(tester, const CheckoutScreen(), user: testUser, overrides: [...overrides()]);

      await tester.tap(find.textContaining('Confirm & Pay'));
      await tester.pumpAndSettle();
      expect(find.text('Woven Tote Bag only has 0 left.'), findsOneWidget);
      expect(find.textContaining('route:'), findsNothing);
    });
  });

  test('fixtures parse like the API', () {
    final o = order();
    expect(o.canPay, isTrue);
    expect(o.contactPhone, '0772123456');
    expect(Payment.fromJson(paymentJson(status: 'successful')).isFinal, isTrue);
    expect(<Json>[].isEmpty, isTrue);
  });
}
