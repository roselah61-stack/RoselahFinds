/// Build-time configuration. Pass values with --dart-define, e.g.
///   flutter run --dart-define=API_BASE_URL=https://api.roselahfinds.com/api/v1
class Env {
  Env._();

  /// Laravel API base. Default works for the Android emulator talking to `php artisan serve` on the host.
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:8000/api/v1');

  /// The URL Flutterwave returns to after a hosted payment; the in-app browser closes when it sees it.
  /// Must match FLUTTERWAVE_REDIRECT_URL on the server.
  static const paymentReturnUrl = String.fromEnvironment('PAYMENT_RETURN_URL', defaultValue: 'http://10.0.2.2:8000/payments/complete');

  static const enableAnalytics = bool.fromEnvironment('ENABLE_ANALYTICS', defaultValue: false);
}
