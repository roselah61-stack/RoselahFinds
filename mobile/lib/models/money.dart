/// Integer UGX from the API, with the server's display string.
class Money {
  const Money(this.amount, this.formatted);

  final int amount;
  final String formatted;

  static Money? maybe(dynamic json) => json is Map ? Money.fromJson(json.cast<String, dynamic>()) : null;

  factory Money.fromJson(Map<String, dynamic> j) => Money((j['amount'] as num).toInt(), j['formatted'] as String);

  static const zero = Money(0, 'UGX 0');
}
