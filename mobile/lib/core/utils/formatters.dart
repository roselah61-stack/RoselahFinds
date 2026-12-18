import 'package:intl/intl.dart';

final _ugx = NumberFormat.decimalPattern('en_US');

/// "UGX 85,000". The API already sends formatted strings; this is for values computed in the UI.
String formatUgx(int amount) => 'UGX ${_ugx.format(amount)}';

/// "105k" style used for struck-through original prices on cards.
String compactUgx(int amount) {
  if (amount >= 1000000) return '${(amount / 1000000).toStringAsFixed(amount % 1000000 == 0 ? 0 : 1)}M';
  if (amount >= 1000) return '${(amount / 1000).round()}k';
  return '$amount';
}

String formatDate(DateTime d) => DateFormat('d MMM yyyy').format(d.toLocal());
String formatDateTime(DateTime d) => DateFormat('d MMM yyyy, HH:mm').format(d.toLocal());

String greeting([DateTime? now]) {
  final h = (now ?? DateTime.now()).hour;
  if (h < 12) return 'Good morning';
  if (h < 17) return 'Good afternoon';
  return 'Good evening';
}
