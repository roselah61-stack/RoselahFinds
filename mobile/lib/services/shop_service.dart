import '../core/network/api_client.dart';
import '../models/catalogue.dart';
import '../models/json.dart';
import '../models/shopping.dart';

class CartService {
  CartService(this._api);
  final ApiClient _api;

  Future<Cart> get({int? deliveryZoneId}) async => _cart(await _api.get('/cart', query: {'delivery_zone_id': deliveryZoneId}));

  Future<Cart> add({int? variantId, int? productId, int quantity = 1}) async =>
      _cart(await _api.post('/cart/items', data: {'variant_id': ?variantId, 'product_id': ?productId, 'quantity': quantity}));

  Future<Cart> update(int itemId, int quantity) async => _cart(await _api.patch('/cart/items/$itemId', data: {'quantity': quantity}));

  Future<Cart> remove(int itemId) async => _cart(await _api.delete('/cart/items/$itemId'));

  Cart _cart(dynamic res) => Cart.fromJson((res['data'] as Map).cast());
}

class WishlistService {
  WishlistService(this._api);
  final ApiClient _api;

  Future<List<ProductSummary>> list() async => listOf((await _api.get('/wishlist'))['data'], ProductSummary.fromJson);
  Future<void> add(int productId) => _api.post('/wishlist', data: {'product_id': productId});
  Future<void> remove(int productId) => _api.delete('/wishlist/$productId');
}

class OrderService {
  OrderService(this._api);
  final ApiClient _api;

  Future<Order> checkout({required int addressId, required String paymentMethod, String? contactPhone, String? instructions}) async {
    final res = await _api.post('/checkout', data: {
      'address_id': addressId,
      'payment_method': paymentMethod,
      if (contactPhone != null && contactPhone.isNotEmpty) 'contact_phone': contactPhone,
      if (instructions != null && instructions.trim().isNotEmpty) 'delivery_instructions': instructions.trim(),
    });
    return Order.fromJson((res['data'] as Map).cast());
  }

  Future<Paginated<Order>> list({String filter = 'all', int page = 1}) async =>
      Paginated.fromJson((await _api.get('/orders', query: {'filter': filter, 'page': page}) as Map).cast(), Order.fromJson);

  Future<Order> get(int id) async => Order.fromJson(((await _api.get('/orders/$id'))['data'] as Map).cast());

  Future<Order> cancel(int id) async => Order.fromJson(((await _api.post('/orders/$id/cancel'))['data'] as Map).cast());
}

class PaymentService {
  PaymentService(this._api);
  final ApiClient _api;

  /// [idempotencyKey] must stay the same if the customer taps "Pay" twice for the same attempt.
  Future<Payment> initiate({required int orderId, required String method, String? phone, required String idempotencyKey}) async {
    final res = await _api.post('/payments/initiate', data: {'order_id': orderId, 'method': method, 'phone': ?phone, 'idempotency_key': idempotencyKey});
    return Payment.fromJson((res['data'] as Map).cast());
  }

  /// The server re-checks with the provider on every call.
  Future<Payment> status(int paymentId) async => Payment.fromJson(((await _api.get('/payments/$paymentId'))['data'] as Map).cast());
}

class NotificationService {
  NotificationService(this._api);
  final ApiClient _api;

  Future<(List<AppNotification>, int)> list({int page = 1}) async {
    final res = (await _api.get('/notifications', query: {'page': page}) as Map).cast<String, dynamic>();
    return (listOf(res['data'], AppNotification.fromJson), ((res['meta'] as Map?)?['unread_count'] as num?)?.toInt() ?? 0);
  }

  Future<void> markRead(String id) => _api.patch('/notifications/$id/read');
  Future<void> markAllRead() => _api.post('/notifications/read-all');
  Future<void> registerDevice(String token, String platform) => _api.post('/devices', data: {'token': token, 'platform': platform});
}
