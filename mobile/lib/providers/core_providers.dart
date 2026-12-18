import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/network/api_client.dart';
import '../core/storage/token_storage.dart';
import '../services/auth_service.dart';
import '../services/catalogue_service.dart';
import '../services/shop_service.dart';

/// Overridden in main() once SharedPreferences has loaded.
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError('Override in main()'));

final tokenStorageProvider = Provider<TokenStorage>((ref) => TokenStorage());

final apiClientProvider = Provider<ApiClient>((ref) => ApiClient(tokens: ref.watch(tokenStorageProvider)));

final authServiceProvider = Provider((ref) => AuthService(ref.watch(apiClientProvider), ref.watch(tokenStorageProvider)));
final profileServiceProvider = Provider((ref) => ProfileService(ref.watch(apiClientProvider)));
final catalogueServiceProvider = Provider((ref) => CatalogueService(ref.watch(apiClientProvider)));
final cartServiceProvider = Provider((ref) => CartService(ref.watch(apiClientProvider)));
final wishlistServiceProvider = Provider((ref) => WishlistService(ref.watch(apiClientProvider)));
final orderServiceProvider = Provider((ref) => OrderService(ref.watch(apiClientProvider)));
final paymentServiceProvider = Provider((ref) => PaymentService(ref.watch(apiClientProvider)));
final notificationServiceProvider = Provider((ref) => NotificationService(ref.watch(apiClientProvider)));
