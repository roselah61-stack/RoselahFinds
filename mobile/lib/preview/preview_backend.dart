import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'preview_data.dart';

/// An in-browser stand-in for the Laravel API, used ONLY by the web preview
/// (`lib/main_preview.dart`). It serves the recorded sample catalogue and keeps the
/// preview visitor's account, cart, wishlist, addresses and orders in memory, so
/// everything resets when the page reloads. Online payment is not simulated.
class PreviewAdapter implements HttpClientAdapter {
  PreviewAdapter() : _data = jsonDecode(previewDataJson) as Map<String, dynamic>;

  final Map<String, dynamic> _data;

  Map<String, dynamic>? _user;
  final Map<int, int> _cart = {}; // variant id -> quantity
  final List<int> _wishlist = [];
  final List<Map<String, dynamic>> _addresses = [];
  final List<Map<String, dynamic>> _orders = [];
  final List<Map<String, dynamic>> _notifications = [];
  int _nextId = 1;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    await Future<void>.delayed(const Duration(milliseconds: 150)); // feel like a network
    final path = o.uri.path.replaceFirst(RegExp(r'^.*/api/v1'), '');
    final body = (o.data is Map) ? (o.data as Map).cast<String, dynamic>() : <String, dynamic>{};
    final q = o.queryParameters;
    try {
      final (status, json) = _route(o.method, path, q, body);
      return ResponseBody.fromString(jsonEncode(json), status, headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      });
    } on _Http catch (e) {
      return ResponseBody.fromString(jsonEncode({'message': e.message, 'errors': e.errors}), e.status, headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      });
    }
  }

  // ---------------------------------------------------------------- routing

  (int, Object) _route(String m, String p, Map<String, dynamic> q, Map<String, dynamic> b) {
    final seg = p.split('/').where((s) => s.isNotEmpty).toList();
    String at(int i) => i < seg.length ? seg[i] : '';

    // Public catalogue
    if (m == 'GET') {
      switch (at(0)) {
        case 'settings':
          return (200, {'data': _data['settings']});
        case 'home':
          return (200, {'data': _home()});
        case 'categories':
          return (200, {'data': _data['categories']});
        case 'collections':
          if (seg.length == 2) {
            final c = (_data['collectionDetail'] as Map)[at(1)];
            if (c == null) throw _Http(404, 'Not found.');
            return (200, {'data': c});
          }
          return (200, _page(_data['collections'] as List, 1, 50));
        case 'delivery-zones':
          return (200, {'data': _data['zones']});
        case 'products':
          if (seg.length == 2) {
            final d = (_data['details'] as Map)[at(1)];
            if (d == null) throw _Http(404, 'This find is no longer available.');
            return (200, {
              'data': {...(d['data'] as Map).cast<String, dynamic>(), 'in_wishlist': _wishlist.contains(d['data']['id'])},
              'related': d['related'],
            });
          }
          return (200, _products(q));
      }
    }

    // Authentication
    if (m == 'POST' && at(0) == 'register') return (201, _signIn(b, register: true));
    if (m == 'POST' && at(0) == 'login') return (200, _signIn(b));
    if (m == 'POST' && at(0) == 'forgot-password') return (200, {'message': 'Preview only: no email is sent. Enter any 6 digits on the next screen.'});
    if (m == 'POST' && at(0) == 'reset-password') return (200, {'message': 'Preview only: password updated. Sign in with any password.'});

    // Everything below needs a signed-in visitor.
    final user = _user;
    if (user == null) throw _Http(401, 'Please sign in.');

    switch ((m, at(0))) {
      case ('POST', 'logout'):
        _user = null;
        return (200, {'message': 'Logged out.'});
      case ('GET', 'me'):
        return (200, {'data': user});
      case ('GET', 'profile'):
        return (200, {
          'data': {
            ...user,
            'stats': {'orders': _orders.length, 'wishlist': _wishlist.length, 'unread_notifications': _notifications.where((n) => n['read_at'] == null).length},
          }
        });
      case ('PATCH', 'profile'):
        user.addAll({for (final k in ['name', 'email', 'phone']) if (b.containsKey(k)) k: b[k]});
        return (200, {'data': user});
      case ('POST', 'profile'):
        return (200, {'message': 'Password changed.'});
      case ('DELETE', 'profile'):
        _user = null;
        return (200, {'message': 'Account deleted.'});
      case ('GET', 'addresses'):
        return (200, {'data': _addresses});
      case ('POST', 'addresses'):
        return (201, {'data': _saveAddress(b)});
      case ('PATCH', 'addresses'):
        return (200, {'data': _saveAddress(b, id: int.parse(at(1)))});
      case ('DELETE', 'addresses'):
        _addresses.removeWhere((a) => a['id'] == int.parse(at(1)));
        return (200, {'message': 'Address removed.'});
      case ('GET', 'wishlist'):
        return (200, {'data': [for (final id in _wishlist) _summaryById(id)]});
      case ('POST', 'wishlist'):
        final id = (b['product_id'] as num).toInt();
        if (!_wishlist.contains(id)) _wishlist.insert(0, id);
        return (201, {'message': 'Saved to your wishlist.'});
      case ('DELETE', 'wishlist'):
        _wishlist.remove(int.parse(at(1)));
        return (200, {'message': 'Removed.'});
      case ('GET', 'cart'):
        return (200, {'data': _cartJson(zoneId: int.tryParse('${q['delivery_zone_id'] ?? ''}'))});
      case ('POST', 'cart'):
        _addToCart(b);
        return (200, {'data': _cartJson()});
      case ('PATCH', 'cart'):
        final variant = _lineVariant(int.parse(at(2)));
        final qty = (b['quantity'] as num).toInt();
        _checkStock(variant, qty);
        _cart[variant] = qty;
        return (200, {'data': _cartJson()});
      case ('DELETE', 'cart'):
        _cart.remove(_lineVariant(int.parse(at(2))));
        return (200, {'data': _cartJson()});
      case ('POST', 'checkout'):
        return (201, {'data': _checkout(b), 'message': 'Order placed.'});
      case ('GET', 'orders'):
        if (seg.length == 2) return (200, {'data': _order(int.parse(at(1)))});
        final f = q['filter'] ?? 'all';
        final list = _orders.where((o) => switch (f) {
              'active' => !['delivered', 'cancelled'].contains(o['status']),
              'completed' => o['status'] == 'delivered',
              'cancelled' => o['status'] == 'cancelled',
              _ => true,
            });
        return (200, _page(list.toList(), 1, 50));
      case ('POST', 'orders'):
        final o = _order(int.parse(at(1)));
        if (o['status'] != 'pending') throw _Http(422, 'This order can no longer be cancelled.');
        o.addAll({'status': 'cancelled', 'status_label': 'Cancelled', 'is_active': false, 'cancellation_reason': 'Cancelled by customer', 'can_pay': false});
        o['timeline'] = [
          (o['timeline'] as List).first,
          {'status': 'cancelled', 'label': 'Cancelled', 'done': true, 'reached_at': _now(), 'note': 'Cancelled by customer'},
        ];
        return (200, {'data': o});
      case ('POST', 'payments'):
        throw _Http(422, 'Online payment is not part of this preview. In the real app it opens once the store\'s Flutterwave account is connected.');
      case ('GET', 'notifications'):
        return (200, {'data': _notifications, 'meta': {'unread_count': _notifications.where((n) => n['read_at'] == null).length}});
      case ('PATCH', 'notifications'):
        for (final n in _notifications) {
          if (n['id'] == at(1)) n['read_at'] = _now();
        }
        return (200, {'message': 'ok'});
      case ('POST', 'notifications'):
        for (final n in _notifications) {
          n['read_at'] ??= _now();
        }
        return (200, {'message': 'ok'});
      case ('POST', 'devices'):
        return (200, {'message': 'ok'});
    }
    throw _Http(404, 'Not available in the preview.');
  }

  // ---------------------------------------------------------------- catalogue

  List<Map<String, dynamic>> get _all => (_data['products'] as List).cast<Map<String, dynamic>>();

  Map<String, dynamic> _withFlag(Map<String, dynamic> p) => {...p, 'in_wishlist': _wishlist.contains(p['id'])};

  Map<String, dynamic> _summaryById(int id) => _withFlag(_all.firstWhere((p) => p['id'] == id));

  Map<String, dynamic> _home() {
    final h = (_data['home'] as Map).cast<String, dynamic>();
    List flag(Object? list) => [for (final p in (list as List? ?? const [])) _withFlag((p as Map).cast())];
    return {
      ...h,
      for (final k in ['new_arrivals', 'best_sellers', 'special_offers', 'recommended']) k: flag(h[k]),
      'trending': {...(h['trending'] as Map).cast<String, dynamic>(), 'products': flag(h['trending']?['products'])},
    };
  }

  Map<String, dynamic> _detail(String slug) => ((_data['details'] as Map)[slug]['data'] as Map).cast<String, dynamic>();

  Map<String, dynamic> _products(Map<String, dynamic> q) {
    final search = '${q['search'] ?? ''}'.toLowerCase().trim();
    var list = _all.where((p) {
      final d = _detail(p['slug']);
      if (search.isNotEmpty && !'${p['name']} ${d['description'] ?? ''} ${p['category']?['name'] ?? ''}'.toLowerCase().contains(search)) return false;
      if (q['category'] != null && p['category']?['slug'] != q['category']) return false;
      if (q['collection'] != null && !(d['collections'] as List).any((c) => c['slug'] == q['collection'])) return false;
      if ('${q['in_stock']}' == '1' && p['in_stock'] != true) return false;
      if ('${q['on_sale']}' == '1' && p['original_price'] == null) return false;
      final price = p['price']['amount'] as int;
      if (q['max_price'] != null && price > int.parse('${q['max_price']}')) return false;
      if (q['min_price'] != null && price < int.parse('${q['min_price']}')) return false;
      return true;
    }).toList();
    int price(Map p) => p['price']['amount'] as int;
    switch (q['sort']) {
      case 'price_asc':
        list.sort((a, b) => price(a).compareTo(price(b)));
      case 'price_desc':
        list.sort((a, b) => price(b).compareTo(price(a)));
      case 'name':
        list.sort((a, b) => '${a['name']}'.compareTo('${b['name']}'));
      case 'popular':
        list.sort((a, b) => (b['is_featured'] == true ? 1 : 0).compareTo(a['is_featured'] == true ? 1 : 0));
    }
    final page = int.tryParse('${q['page'] ?? 1}') ?? 1;
    return _page(list.map(_withFlag).toList(), page, int.tryParse('${q['per_page'] ?? 20}') ?? 20);
  }

  Map<String, dynamic> _page(List items, int page, int per) {
    final last = items.isEmpty ? 1 : (items.length / per).ceil();
    return {
      'data': items.skip((page - 1) * per).take(per).toList(),
      'meta': {'current_page': page, 'last_page': last, 'total': items.length},
    };
  }

  // ---------------------------------------------------------------- account

  Map<String, dynamic> _signIn(Map<String, dynamic> b, {bool register = false}) {
    final email = '${b['email'] ?? ''}'.trim();
    if (!email.contains('@')) throw _Http(422, 'Enter a valid email.', {'email': ['Enter a valid email address.']});
    final name = register ? '${b['name']}'.trim() : (_user?['name'] ?? _nameFrom(email));
    _user = {'id': 1, 'name': name, 'email': email, 'phone': b['phone']};
    return {'data': {'token': 'preview-token', 'user': _user}};
  }

  String _nameFrom(String email) {
    final n = email.split('@').first.replaceAll(RegExp(r'[._-]+'), ' ').trim();
    return n.isEmpty ? 'Guest' : n[0].toUpperCase() + n.substring(1);
  }

  Map<String, dynamic> _saveAddress(Map<String, dynamic> b, {int? id}) {
    final zone = (_data['zones'] as List).firstWhere((z) => z['id'] == b['delivery_zone_id'], orElse: () => null);
    if (zone == null) throw _Http(422, 'Choose a delivery area.', {'delivery_zone_id': ['Choose a delivery area.']});
    final existing = id == null ? null : _addresses.firstWhere((a) => a['id'] == id);
    final a = existing ?? {'id': _nextId++};
    a.addAll({for (final k in ['label', 'recipient_name', 'phone', 'district', 'city', 'area', 'street', 'landmark']) k: b[k]});
    a['delivery_zone'] = zone;
    a['summary'] = [b['street'], b['area'], b['city']].where((e) => e != null && '$e'.isNotEmpty).join(', ');
    final makeDefault = b['is_default'] == true || _addresses.isEmpty;
    if (makeDefault) {
      for (final x in _addresses) {
        x['is_default'] = false;
      }
    }
    a['is_default'] = makeDefault || (a['is_default'] ?? false);
    if (existing == null) _addresses.add(a);
    return a;
  }

  // ---------------------------------------------------------------- cart & orders

  (Map<String, dynamic>, Map<String, dynamic>) _variant(int variantId) {
    for (final d in (_data['details'] as Map).values) {
      for (final v in d['data']['variants'] as List) {
        if (v['id'] == variantId) return ((d['data'] as Map).cast(), (v as Map).cast());
      }
    }
    throw _Http(404, 'This option is no longer available.');
  }

  void _addToCart(Map<String, dynamic> b) {
    var variantId = (b['variant_id'] as num?)?.toInt();
    if (variantId == null) {
      final pid = (b['product_id'] as num).toInt();
      final d = _detail(_all.firstWhere((p) => p['id'] == pid)['slug']);
      if (d['has_variants'] == true) throw _Http(422, 'Choose an option first.');
      variantId = d['variants'][0]['id'] as int;
    }
    final qty = (_cart[variantId] ?? 0) + ((b['quantity'] as num?)?.toInt() ?? 1);
    _checkStock(variantId, qty);
    _cart[variantId] = qty;
  }

  void _checkStock(int variantId, int qty) {
    final (p, v) = _variant(variantId);
    final available = v['available_quantity'] as int;
    if (qty > available) throw _Http(409, 'Only $available of ${p['name']} left.');
    if (qty > 20) throw _Http(422, 'You can buy up to 20 of each item.');
  }

  int _lineVariant(int lineId) => lineId; // line id == variant id in the preview

  Map<String, dynamic> _cartJson({int? zoneId}) {
    var subtotal = 0, original = 0, count = 0;
    final items = <Map<String, dynamic>>[];
    _cart.forEach((variantId, qty) {
      final (p, v) = _variant(variantId);
      final unit = v['price']['amount'] as int;
      final was = (v['original_price']?['amount'] as int?) ?? unit;
      subtotal += unit * qty;
      original += was * qty;
      count += qty;
      items.add({
        'id': variantId,
        'quantity': qty,
        'variant_id': variantId,
        'product_id': p['id'],
        'product_slug': p['slug'],
        'name': p['name'],
        'variant': p['has_variants'] == true ? v['name'] : null,
        'image_url': (p['images'] as List).isEmpty ? null : p['images'][0]['url'],
        'unit_price': _money(unit),
        'original_price': v['original_price'],
        'line_total': _money(unit * qty),
        'available_quantity': v['available_quantity'],
        'issue': null,
      });
    });
    final zone = zoneId == null ? null : (_data['zones'] as List).firstWhere((z) => z['id'] == zoneId, orElse: () => null);
    final fee = zone == null ? 0 : zone['fee']['amount'] as int;
    return {
      'items': items,
      'item_count': count,
      'subtotal': _money(subtotal),
      'discount_total': _money(0),
      'savings': _money(original - subtotal),
      'delivery_fee': _money(fee),
      'total': _money(subtotal + fee),
      'can_checkout': items.isNotEmpty,
    };
  }

  Map<String, dynamic> _checkout(Map<String, dynamic> b) {
    if (_cart.isEmpty) throw _Http(422, 'Your cart is empty.');
    if (b['payment_method'] != 'cash_on_delivery') throw _Http(422, 'Only cash on delivery is available in the preview.');
    final address = _addresses.firstWhere((a) => a['id'] == b['address_id'], orElse: () => throw _Http(422, 'Choose a delivery address.'));
    final zone = address['delivery_zone'] as Map;
    final cart = _cartJson(zoneId: zone['id'] as int);
    final id = _orders.length + 1;
    final number = 'RF-PREVIEW-${id.toString().padLeft(4, '0')}';
    final now = _now();
    const steps = [('pending', 'Order placed'), ('confirmed', 'Confirmed'), ('processing', 'Processing'), ('ready_for_delivery', 'Ready for delivery'), ('shipped', 'Shipped'), ('delivered', 'Delivered')];
    final order = <String, dynamic>{
      'id': id,
      'order_number': number,
      'status': 'pending',
      'status_label': 'Pending',
      'is_active': true,
      'payment_status': 'unpaid',
      'payment_method': 'cash_on_delivery',
      'payment_method_label': 'Cash on delivery',
      'can_pay': false,
      'subtotal': cart['subtotal'],
      'discount_total': cart['discount_total'],
      'delivery_fee': cart['delivery_fee'],
      'total': cart['total'],
      'item_count': cart['item_count'],
      'preview_image': (cart['items'] as List).first['image_url'],
      'contact': {'name': _user!['name'], 'phone': address['phone'], 'email': _user!['email']},
      'shipping_address': {...address, 'zone': zone['name']},
      'delivery_instructions': b['delivery_instructions'],
      'items': [
        for (final l in cart['items'] as List)
          {
            'id': l['id'],
            'product_slug': l['product_slug'],
            'name': l['name'],
            'variant': l['variant'],
            'sku': _variant(l['variant_id'] as int).$2['sku'],
            'image_url': l['image_url'],
            'unit_price': l['unit_price'],
            'quantity': l['quantity'],
            'line_total': l['line_total'],
          }
      ],
      'timeline': [
        for (final (i, s) in steps.indexed) {'status': s.$1, 'label': s.$2, 'done': i == 0, 'reached_at': i == 0 ? now : null},
      ],
      'latest_payment': null,
      'placed_at': now,
    };
    _orders.insert(0, order);
    _cart.clear();
    _notifications.insert(0, {
      'id': 'n$id',
      'type': 'order',
      'title': 'Order received',
      'body': 'Thanks! We received order $number and will call you to confirm delivery.',
      'data': {'order_id': id},
      'read_at': null,
      'created_at': now,
    });
    return order;
  }

  Map<String, dynamic> _order(int id) => _orders.firstWhere((o) => o['id'] == id, orElse: () => throw _Http(404, 'Order not found.'));

  static String _now() => DateTime.now().toUtc().toIso8601String();

  static Map<String, dynamic> _money(int amount) {
    final s = amount.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
    return {'amount': amount, 'currency': 'UGX', 'formatted': 'UGX $s'};
  }
}

class _Http implements Exception {
  _Http(this.status, this.message, [this.errors = const {}]);
  final int status;
  final String message;
  final Map<String, List<String>> errors;
}
