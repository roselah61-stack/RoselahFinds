import 'package:roselah_finds/models/catalogue.dart';
import 'package:roselah_finds/models/shopping.dart';

Map<String, dynamic> money(int amount) => {'amount': amount, 'formatted': 'UGX ${amount.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',')}'};

ProductSummary product(int id, {String? name, int price = 85000, int? original, bool inStock = true, bool hasVariants = false}) => ProductSummary.fromJson({
      'id': id,
      'name': name ?? 'Product $id',
      'slug': 'product-$id',
      'image_url': null,
      'price': money(price),
      'original_price': original == null ? null : money(original),
      'discount_percent': original == null ? null : ((original - price) * 100 ~/ original),
      'category': {'id': 1, 'name': 'Accessories', 'slug': 'accessories'},
      'in_stock': inStock,
      'has_variants': hasVariants,
    });

Map<String, dynamic> cartLineJson(int id, {int qty = 1, int price = 85000, String name = 'Woven Tote Bag', String? issue}) => {
      'id': id,
      'quantity': qty,
      'variant_id': id * 10,
      'product_id': id,
      'product_slug': 'product-$id',
      'name': name,
      'variant': 'Colour: Sand',
      'image_url': null,
      'unit_price': money(price),
      'line_total': money(price * qty),
      'available_quantity': 5,
      'issue': issue,
    };

Cart cart(List<Map<String, dynamic>> lines, {int delivery = 0}) {
  final subtotal = lines.fold<int>(0, (a, l) => a + (l['line_total']['amount'] as int));
  return Cart.fromJson({
    'items': lines,
    'item_count': lines.fold<int>(0, (a, l) => a + (l['quantity'] as int)),
    'subtotal': money(subtotal),
    'discount_total': money(0),
    'delivery_fee': money(delivery),
    'total': money(subtotal + delivery),
    'can_checkout': lines.isNotEmpty && lines.every((l) => l['issue'] == null),
  });
}

Address address({int id = 1, bool withZone = true}) => Address.fromJson({
      'id': id,
      'label': 'Home',
      'recipient_name': 'Nakato Sarah',
      'phone': '0772123456',
      'city': 'Kampala',
      'area': 'Ntinda',
      'is_default': true,
      'summary': 'Ntinda, Kampala',
      'delivery_zone': withZone ? {'id': 1, 'name': 'Kampala Central', 'fee': money(5000)} : null,
    });

Map<String, dynamic> paymentJson({int id = 7, String status = 'processing', String? message, String? redirect}) => {
      'id': id,
      'order_id': 3,
      'reference': 'RF-20261218-0003-ABC123',
      'method': 'mtn_momo',
      'method_label': 'MTN Mobile Money',
      'amount': money(90000),
      'status': status,
      'is_final': ['successful', 'failed', 'cancelled', 'expired'].contains(status),
      'redirect_url': redirect,
      'message': message,
    };

Order order({int id = 3, String status = 'pending', String paymentStatus = 'pending', String method = 'mtn_momo', bool canPay = true, Map<String, dynamic>? latestPayment}) => Order.fromJson({
      'id': id,
      'order_number': 'RF-20261218-0003',
      'status': status,
      'status_label': status[0].toUpperCase() + status.substring(1),
      'is_active': true,
      'payment_status': paymentStatus,
      'payment_method': method,
      'payment_method_label': method == 'mtn_momo' ? 'MTN Mobile Money' : 'Cash on delivery',
      'can_pay': canPay,
      'subtotal': money(85000),
      'discount_total': money(0),
      'delivery_fee': money(5000),
      'total': money(90000),
      'item_count': 1,
      'contact': {'phone': '0772123456'},
      'shipping_address': {'recipient_name': 'Nakato Sarah', 'city': 'Kampala', 'area': 'Ntinda', 'phone': '0772123456'},
      'items': [],
      'timeline': [
        {'status': 'pending', 'label': 'Order placed', 'done': true, 'reached_at': '2026-12-18T10:00:00Z'},
        {'status': 'confirmed', 'label': 'Confirmed', 'done': false},
      ],
      'latest_payment': latestPayment,
      'placed_at': '2026-12-18T10:00:00Z',
    });
