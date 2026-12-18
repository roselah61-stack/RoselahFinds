import 'package:dio/dio.dart';

/// A failed API call, with a message that is safe to show the customer.
class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.fieldErrors = const {}});

  final String message;
  final int? statusCode;
  final Map<String, List<String>> fieldErrors;

  bool get isUnauthorized => statusCode == 401;
  bool get isNotFound => statusCode == 404;
  bool get isOutOfStock => statusCode == 409;
  bool get isOffline => statusCode == null;

  String? fieldError(String field) => fieldErrors[field]?.first;

  factory ApiException.fromDio(DioException e) {
    final res = e.response;
    if (res == null) {
      return ApiException(
        e.type == DioExceptionType.connectionTimeout || e.type == DioExceptionType.receiveTimeout
            ? 'The connection is slow. Please try again.'
            : 'You appear to be offline. Check your connection and try again.',
      );
    }
    final data = res.data;
    var message = 'Something went wrong. Please try again.';
    final fields = <String, List<String>>{};
    if (data is Map) {
      if (data['message'] is String && (data['message'] as String).isNotEmpty) message = data['message'];
      final errors = data['errors'];
      if (errors is Map) {
        errors.forEach((k, v) {
          if (v is List) fields['$k'] = v.map((x) => '$x').toList();
        });
      }
    }
    if (res.statusCode == 429) message = 'Too many attempts. Please wait a minute and try again.';
    if (res.statusCode != null && res.statusCode! >= 500) message = 'Our server had a problem. Please try again shortly.';
    return ApiException(message, statusCode: res.statusCode, fieldErrors: fields);
  }

  @override
  String toString() => message;
}
