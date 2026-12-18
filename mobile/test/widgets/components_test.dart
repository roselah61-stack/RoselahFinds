import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roselah_finds/core/network/api_exception.dart';
import 'package:roselah_finds/core/theme/app_theme.dart';
import 'package:roselah_finds/core/utils/formatters.dart';
import 'package:roselah_finds/core/utils/validators.dart';
import 'package:roselah_finds/widgets/buttons.dart';
import 'package:roselah_finds/widgets/chips.dart';
import 'package:roselah_finds/widgets/product_card.dart';
import 'package:roselah_finds/widgets/quantity_stepper.dart';
import 'package:roselah_finds/widgets/state_views.dart';

Widget wrap(Widget child) => MaterialApp(theme: AppTheme.light(), home: Scaffold(body: Center(child: child)));

void main() {
  group('formatters', () {
    test('UGX amounts', () {
      expect(formatUgx(85000), 'UGX 85,000');
      expect(formatUgx(1250000), 'UGX 1,250,000');
      expect(compactUgx(105000), '105k');
      expect(compactUgx(1500000), '1.5M');
      expect(compactUgx(2000000), '2M');
      expect(compactUgx(900), '900');
    });

    test('greeting by time of day', () {
      expect(greeting(DateTime(2026, 1, 1, 9)), 'Good morning');
      expect(greeting(DateTime(2026, 1, 1, 14)), 'Good afternoon');
      expect(greeting(DateTime(2026, 1, 1, 20)), 'Good evening');
    });
  });

  group('validators', () {
    test('Ugandan phone numbers', () {
      expect(Validators.phone('0772 123456'), isNull);
      expect(Validators.phone('+256772123456'), isNull);
      expect(Validators.phone('256701234567'), isNull);
      expect(Validators.phone('12345'), isNotNull);
      expect(Validators.phone('', required: false), isNull);
      expect(Validators.phone(''), isNotNull);
    });

    test('email and password', () {
      expect(Validators.email('a@b.co'), isNull);
      expect(Validators.email('not-an-email'), isNotNull);
      expect(Validators.password('short1'), isNotNull);
      expect(Validators.password('longenough'), isNotNull, reason: 'needs a number');
      expect(Validators.password('longenough1'), isNull);
    });
  });

  testWidgets('PriceRow shows the price and struck original', (tester) async {
    await tester.pumpWidget(wrap(const PriceRow(price: 'UGX 85,000', original: 105000)));
    expect(find.text('UGX 85,000'), findsOneWidget);
    final struck = tester.widget<Text>(find.text('105k'));
    expect(struck.style!.decoration, TextDecoration.lineThrough);
  });

  testWidgets('QuantityStepper respects min and max', (tester) async {
    var value = 1;
    await tester.pumpWidget(wrap(StatefulBuilder(
      builder: (context, setState) => QuantityStepper(value: value, max: 2, onChanged: (v) => setState(() => value = v)),
    )));
    await tester.tap(find.bySemanticsLabel('Decrease quantity'));
    expect(value, 1, reason: 'cannot go below 1');
    await tester.tap(find.bySemanticsLabel('Increase quantity'));
    await tester.pump();
    expect(value, 2);
    await tester.tap(find.bySemanticsLabel('Increase quantity'));
    await tester.pump();
    expect(value, 2, reason: 'cannot exceed available stock');
  });

  testWidgets('PrimaryButton shows a spinner and ignores taps while loading', (tester) async {
    var taps = 0;
    await tester.pumpWidget(wrap(PrimaryButton(label: 'Pay', loading: true, onPressed: () => taps++)));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Pay'), findsNothing);
    await tester.tap(find.byType(FilledButton));
    expect(taps, 0);
  });

  testWidgets('PillChip reports selection to accessibility', (tester) async {
    await tester.pumpWidget(wrap(const PillChip(label: 'Sand', selected: true)));
    expect(tester.getSemantics(find.text('Sand')), matchesSemantics(label: 'Sand', isSelected: true, hasSelectedState: true, isButton: true, hasEnabledState: true, isEnabled: true));
  });

  testWidgets('ErrorView explains offline errors and retries', (tester) async {
    var retried = false;
    await tester.pumpWidget(wrap(ErrorView(error: ApiException('You appear to be offline.'), onRetry: () => retried = true)));
    expect(find.text('You\'re offline'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(retried, isTrue);
  });

  testWidgets('EmptyState shows its action', (tester) async {
    var tapped = false;
    await tester.pumpWidget(wrap(EmptyState(icon: Icons.shopping_bag_outlined, title: 'Your cart is empty', message: 'x', actionLabel: 'Start Shopping', onAction: () => tapped = true)));
    await tester.tap(find.text('Start Shopping'));
    expect(tapped, isTrue);
  });
}
