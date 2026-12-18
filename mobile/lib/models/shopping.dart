import 'json.dart';
import 'money.dart';

class AppUser {
  const AppUser({required this.id, required this.name, required this.email, this.phone});
  final int id;
  final String name;
  final String email;
  final String? phone;

  String get firstName => name.trim().split(RegExp(r'\s+')).first;

  factory AppUser.fromJson(Json j) => AppUser(id: j['id'], name: j['name'], email: j['email'], phone: j['phone']);
}

class DeliveryZone {
  const DeliveryZone({required this.id, required this.name, required this.fee, this.description, this.estimatedDelivery});
  final int id;
  final String name;
  final String? description;
  final Money fee;
  final String? estimatedDelivery;

  factory DeliveryZone.fromJson(Json j) => DeliveryZone(
        id: j['id'],
        name: j['name'],
        description: j['description'],
        fee: Money.fromJson((j['fee'] as Map).cast()),
        estimatedDelivery: j['estimated_delivery'],
      );
}

class Address {
  const Address({
    required this.id,
    required this.recipientName,
    required this.phone,
    required this.city,
    required this.summary,
    this.label,
    this.district,
    this.area,
    this.street,
    this.landmark,
    this.isDefault = false,
    this.zone,
  });

  final int id;
  final String? label;
  final String recipientName;
  final String phone;
  final String? district;
  final String city;
  final String? area;
  final String? street;
  final String? landmark;
  final bool isDefault;
  final String summary;
  final DeliveryZone? zone;

  factory Address.fromJson(Json j) => Address(
        id: j['id'],
        label: j['label'],
        recipientName: j['recipient_name'],
        phone: j['phone'],
        district: j['district'],
        city: j['city'],
        area: j['area'],
        street: j['street'],
        landmark: j['landmark'],
        isDefault: j['is_default'] == true,
        summary: j['summary'] ?? '',
        zone: j['delivery_zone'] is Map ? DeliveryZone.fromJson((j['delivery_zone'] as Map).cast()) : null,
      );
}

class CartLine {
  const CartLine({
    required this.id,
    required this.quantity,
    required this.variantId,
    required this.productId,
    required this.productSlug,
    required this.name,
    required this.unitPrice,
    required this.lineTotal,
    required this.availableQuantity,
    this.variant,
    this.imageUrl,
    this.originalPrice,
    this.issue,
  });

  final int id;
  final int quantity;
  final int variantId;
  final int productId;
  final String productSlug;
  final String name;
  final String? variant;
  final String? imageUrl;
  final Money unitPrice;
  final Money? originalPrice;
  final Money lineTotal;
  final int availableQuantity;
  final String? issue;

  factory CartLine.fromJson(Json j) => CartLine(
        id: j['id'],
        quantity: j['quantity'],
        variantId: j['variant_id'],
        productId: j['product_id'],
        productSlug: j['product_slug'],
        name: j['name'],
        variant: j['variant'],
        imageUrl: j['image_url'],
        unitPrice: Money.fromJson((j['unit_price'] as Map).cast()),
        originalPrice: Money.maybe(j['original_price']),
        lineTotal: Money.fromJson((j['line_total'] as Map).cast()),
        availableQuantity: (j['available_quantity'] as num).toInt(),
        issue: j['issue'],
      );
}

class Cart {
  const Cart({required this.items, required this.itemCount, required this.subtotal, required this.discountTotal, required this.deliveryFee, required this.total, required this.canCheckout});

  final List<CartLine> items;
  final int itemCount;
  final Money subtotal;
  final Money discountTotal;
  final Money deliveryFee;
  final Money total;
  final bool canCheckout;

  bool get isEmpty => items.isEmpty;

  static const empty = Cart(items: [], itemCount: 0, subtotal: Money.zero, discountTotal: Money.zero, deliveryFee: Money.zero, total: Money.zero, canCheckout: false);

  factory Cart.fromJson(Json j) => Cart(
        items: listOf(j['items'], CartLine.fromJson),
        itemCount: (j['item_count'] as num).toInt(),
        subtotal: Money.fromJson((j['subtotal'] as Map).cast()),
        discountTotal: Money.fromJson((j['discount_total'] as Map).cast()),
        deliveryFee: Money.fromJson((j['delivery_fee'] as Map).cast()),
        total: Money.fromJson((j['total'] as Map).cast()),
        canCheckout: j['can_checkout'] == true,
      );
}

class Payment {
  const Payment({required this.id, required this.orderId, required this.reference, required this.method, required this.methodLabel, required this.amount, required this.status, required this.isFinal, this.redirectUrl, this.message});

  final int id;
  final int orderId;
  final String reference;
  final String method;
  final String methodLabel;
  final Money amount;
  final String status; // pending|processing|successful|failed|cancelled|expired
  final bool isFinal;
  final String? redirectUrl;
  final String? message;

  bool get isSuccessful => status == 'successful';

  factory Payment.fromJson(Json j) => Payment(
        id: j['id'],
        orderId: j['order_id'],
        reference: j['reference'],
        method: j['method'],
        methodLabel: j['method_label'],
        amount: Money.fromJson((j['amount'] as Map).cast()),
        status: j['status'],
        isFinal: j['is_final'] == true,
        redirectUrl: j['redirect_url'],
        message: j['message'],
      );
}

class OrderLine {
  const OrderLine({required this.id, required this.name, required this.sku, required this.unitPrice, required this.quantity, required this.lineTotal, this.variant, this.imageUrl, this.productSlug});

  final int id;
  final String name;
  final String? variant;
  final String sku;
  final String? imageUrl;
  final String? productSlug;
  final Money unitPrice;
  final int quantity;
  final Money lineTotal;

  factory OrderLine.fromJson(Json j) => OrderLine(
        id: j['id'],
        name: j['name'],
        variant: j['variant'],
        sku: j['sku'],
        imageUrl: j['image_url'],
        productSlug: j['product_slug'],
        unitPrice: Money.fromJson((j['unit_price'] as Map).cast()),
        quantity: j['quantity'],
        lineTotal: Money.fromJson((j['line_total'] as Map).cast()),
      );
}

class TimelineStep {
  const TimelineStep({required this.status, required this.label, required this.done, this.reachedAt, this.note});
  final String status;
  final String label;
  final bool done;
  final DateTime? reachedAt;
  final String? note;

  factory TimelineStep.fromJson(Json j) => TimelineStep(
        status: j['status'],
        label: j['label'],
        done: j['done'] == true,
        reachedAt: dateOrNull(j['reached_at']),
        note: j['note'],
      );
}

class Order {
  const Order({
    required this.id,
    required this.orderNumber,
    required this.status,
    required this.statusLabel,
    required this.isActive,
    required this.paymentStatus,
    required this.paymentMethod,
    required this.paymentMethodLabel,
    required this.canPay,
    required this.subtotal,
    required this.discountTotal,
    required this.deliveryFee,
    required this.total,
    required this.placedAt,
    this.items = const [],
    this.timeline = const [],
    this.itemCount,
    this.previewImage,
    this.shippingAddress = const {},
    this.deliveryInstructions,
    this.payBefore,
    this.latestPayment,
    this.cancellationReason,
    this.courierName,
    this.courierPhone,
    this.trackingNumber,
    this.contactPhone,
  });

  final int id;
  final String orderNumber;
  final String status;
  final String statusLabel;
  final bool isActive;
  final String paymentStatus;
  final String paymentMethod;
  final String paymentMethodLabel;
  final bool canPay;
  final DateTime? payBefore;
  final Money subtotal;
  final Money discountTotal;
  final Money deliveryFee;
  final Money total;
  final int? itemCount;
  final String? previewImage;
  final List<OrderLine> items;
  final List<TimelineStep> timeline;
  final Map<String, dynamic> shippingAddress;
  final String? deliveryInstructions;
  final Payment? latestPayment;
  final String? cancellationReason;
  final String? courierName;
  final String? courierPhone;
  final String? trackingNumber;
  final String? contactPhone;
  final DateTime placedAt;

  bool get isPaid => paymentStatus == 'paid';
  bool get isCancelled => status == 'cancelled';

  String get addressLine => [shippingAddress['street'], shippingAddress['area'], shippingAddress['city']]
      .where((e) => e != null && '$e'.isNotEmpty)
      .join(', ');

  factory Order.fromJson(Json j) {
    final delivery = (j['delivery'] as Map?)?.cast<String, dynamic>();
    return Order(
      id: j['id'],
      orderNumber: j['order_number'],
      status: j['status'],
      statusLabel: j['status_label'],
      isActive: j['is_active'] == true,
      paymentStatus: j['payment_status'],
      paymentMethod: j['payment_method'],
      paymentMethodLabel: j['payment_method_label'],
      canPay: j['can_pay'] == true,
      payBefore: dateOrNull(j['pay_before']),
      subtotal: Money.fromJson((j['subtotal'] as Map).cast()),
      discountTotal: Money.fromJson((j['discount_total'] as Map).cast()),
      deliveryFee: Money.fromJson((j['delivery_fee'] as Map).cast()),
      total: Money.fromJson((j['total'] as Map).cast()),
      itemCount: (j['item_count'] as num?)?.toInt(),
      previewImage: j['preview_image'],
      items: listOf(j['items'], OrderLine.fromJson),
      timeline: listOf(j['timeline'], TimelineStep.fromJson),
      shippingAddress: (j['shipping_address'] as Map?)?.cast<String, dynamic>() ?? const {},
      deliveryInstructions: j['delivery_instructions'],
      latestPayment: j['latest_payment'] is Map ? Payment.fromJson((j['latest_payment'] as Map).cast()) : null,
      cancellationReason: j['cancellation_reason'],
      courierName: delivery?['courier_name'],
      courierPhone: delivery?['courier_phone'],
      trackingNumber: delivery?['tracking_number'],
      contactPhone: (j['contact'] as Map?)?['phone'] ?? (j['shipping_address'] as Map?)?['phone'],
      placedAt: DateTime.parse(j['placed_at']),
    );
  }
}

class AppNotification {
  const AppNotification({required this.id, required this.type, required this.title, required this.body, required this.createdAt, this.readAt, this.data = const {}});
  final String id;
  final String type;
  final String title;
  final String body;
  final Map<String, dynamic> data;
  final DateTime? readAt;
  final DateTime createdAt;

  bool get isRead => readAt != null;
  int? get orderId => (data['order_id'] as num?)?.toInt();

  factory AppNotification.fromJson(Json j) => AppNotification(
        id: j['id'],
        type: j['type'] ?? 'announcement',
        title: j['title'] ?? '',
        body: j['body'] ?? '',
        data: (j['data'] is Map) ? (j['data'] as Map).cast<String, dynamic>() : const {},
        readAt: dateOrNull(j['read_at']),
        createdAt: DateTime.parse(j['created_at']),
      );
}

class StoreSettings {
  const StoreSettings({required this.storeName, required this.slogan, required this.paymentMethods, this.email, this.phone, this.whatsapp, this.address, this.about, this.logoUrl, this.minimumOrder = 0});

  final String storeName;
  final String slogan;
  final String? email;
  final String? phone;
  final String? whatsapp;
  final String? address;
  final String? about;
  final String? logoUrl;
  final int minimumOrder;
  final List<String> paymentMethods;

  static const fallback = StoreSettings(storeName: 'Roselah Finds', slogan: 'Discover Something You Love.', paymentMethods: ['cash_on_delivery']);

  factory StoreSettings.fromJson(Json j) => StoreSettings(
        storeName: j['store_name'] ?? 'Roselah Finds',
        slogan: j['slogan'] ?? 'Discover Something You Love.',
        email: j['email'],
        phone: j['phone'],
        whatsapp: j['whatsapp'],
        address: j['address'],
        about: j['about'],
        logoUrl: j['logo_url'],
        minimumOrder: (j['minimum_order'] as num?)?.toInt() ?? 0,
        paymentMethods: (j['payment_methods'] as List? ?? const []).map((e) => '$e').toList(),
      );
}
