/// Client-side checks for quick feedback. The server validates everything again.
class Validators {
  Validators._();

  static String? required(String? v, [String field = 'This field']) =>
      (v == null || v.trim().isEmpty) ? '$field is required' : null;

  static String? email(String? v) {
    if (v == null || v.trim().isEmpty) return 'Email is required';
    final ok = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim());
    return ok ? null : 'Enter a valid email address';
  }

  static String? password(String? v) {
    if (v == null || v.isEmpty) return 'Password is required';
    if (v.length < 8) return 'Use at least 8 characters';
    if (!RegExp(r'[A-Za-z]').hasMatch(v) || !RegExp(r'\d').hasMatch(v)) return 'Use letters and numbers';
    return null;
  }

  /// Ugandan numbers: 07XXXXXXXX or +2567XXXXXXXX.
  static String? phone(String? v, {bool required = true}) {
    if (v == null || v.trim().isEmpty) return required ? 'Phone number is required' : null;
    final digits = v.replaceAll(RegExp(r'[\s-]'), '');
    final ok = RegExp(r'^(\+?256|0)7\d{8}$').hasMatch(digits);
    return ok ? null : 'Enter a valid phone number, e.g. 0772 123456';
  }
}
