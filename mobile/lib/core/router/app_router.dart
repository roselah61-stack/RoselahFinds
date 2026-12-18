import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/authentication/auth_screens.dart';
import '../../features/cart/cart_screen.dart';
import '../../features/categories/categories_screen.dart';
import '../../features/checkout/address_screens.dart';
import '../../features/checkout/checkout_screen.dart';
import '../../features/collections/collections_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/notifications/notifications_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/orders/order_screens.dart';
import '../../features/payments/payment_screen.dart';
import '../../features/products/product_details_screen.dart';
import '../../features/products/product_listing_screen.dart';
import '../../features/profile/profile_screens.dart';
import '../../features/search/search_screen.dart';
import '../../features/splash/splash_screen.dart';
import '../../features/wishlist/wishlist_screen.dart';
import '../../models/catalogue.dart';
import '../../providers/session_provider.dart';
import 'app_shell.dart';

/// Routes that need a signed-in customer. Guests are sent to /login and brought back after.
const _protected = ['/wishlist', '/cart', '/checkout', '/payment', '/orders', '/addresses', '/profile', '/notifications'];

final rootNavigatorKey = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref.listen(sessionProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) {
      final session = ref.read(sessionProvider);
      if (session.isLoading && !session.hasValue) return null; // splash waits
      final signedIn = session.value != null;
      final path = state.uri.path;
      if (!signedIn && _protected.any((p) => path == p || path.startsWith('$p/'))) {
        return '/login?from=${Uri.encodeComponent(state.uri.toString())}';
      }
      if (signedIn && (path == '/login' || path == '/register')) {
        return state.uri.queryParameters['from'] ?? '/home';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingScreen()),
      GoRoute(path: '/login', builder: (_, s) => LoginScreen(from: s.uri.queryParameters['from'])),
      GoRoute(path: '/register', builder: (_, s) => RegisterScreen(from: s.uri.queryParameters['from'])),
      GoRoute(path: '/forgot-password', builder: (_, _) => const ForgotPasswordScreen()),
      GoRoute(path: '/reset-password', builder: (_, s) => ResetPasswordScreen(email: s.uri.queryParameters['email'] ?? '')),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: '/home', builder: (_, _) => const HomeScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/collections', builder: (_, _) => const CollectionsScreen())]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/search', builder: (_, s) => SearchScreen(initialQuery: s.uri.queryParameters['q'])),
          ]),
          StatefulShellBranch(routes: [GoRoute(path: '/wishlist', builder: (_, _) => const WishlistScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/account', builder: (_, _) => const AccountScreen())]),
        ],
      ),
      GoRoute(path: '/categories', builder: (_, _) => const CategoriesScreen()),
      GoRoute(
        path: '/category/:slug',
        builder: (_, s) => ProductListingScreen(
          title: s.uri.queryParameters['name'] ?? 'Shop',
          query: ProductQuery(category: s.pathParameters['slug']),
        ),
      ),
      GoRoute(path: '/collection/:slug', builder: (_, s) => CollectionProductsScreen(slug: s.pathParameters['slug']!)),
      GoRoute(
        path: '/products',
        builder: (_, s) => ProductListingScreen(
          title: s.uri.queryParameters['title'] ?? 'Shop Catalogue',
          query: ProductQuery(sort: s.uri.queryParameters['sort'] ?? 'newest', onSale: s.uri.queryParameters['on_sale'] == '1'),
        ),
      ),
      GoRoute(path: '/product/:slug', builder: (_, s) => ProductDetailsScreen(slug: s.pathParameters['slug']!)),
      GoRoute(path: '/cart', builder: (_, _) => const CartScreen()),
      GoRoute(path: '/checkout', builder: (_, _) => const CheckoutScreen()),
      GoRoute(
        path: '/payment/:orderId',
        builder: (_, s) => PaymentScreen(orderId: int.parse(s.pathParameters['orderId']!), method: s.uri.queryParameters['method']),
      ),
      GoRoute(path: '/order-confirmation/:id', builder: (_, s) => OrderConfirmationScreen(orderId: int.parse(s.pathParameters['id']!))),
      GoRoute(path: '/orders', builder: (_, _) => const OrdersScreen()),
      GoRoute(path: '/orders/:id', builder: (_, s) => OrderDetailScreen(orderId: int.parse(s.pathParameters['id']!))),
      GoRoute(path: '/addresses', builder: (_, s) => AddressesScreen(selecting: s.uri.queryParameters['select'] == '1')),
      GoRoute(path: '/addresses/new', builder: (_, _) => const AddressFormScreen()),
      GoRoute(path: '/addresses/:id/edit', builder: (_, s) => AddressFormScreen(addressId: int.parse(s.pathParameters['id']!))),
      GoRoute(path: '/profile/edit', builder: (_, _) => const EditProfileScreen()),
      GoRoute(path: '/profile/password', builder: (_, _) => const ChangePasswordScreen()),
      GoRoute(path: '/notifications', builder: (_, _) => const NotificationsScreen()),
      GoRoute(path: '/about', builder: (_, _) => const AboutScreen()),
    ],
  );
});
