# Architecture

```mermaid
flowchart LR
  subgraph Phone["Flutter app (Android / iOS)"]
    UI[Screens & widgets] --> P[Riverpod providers]
    P --> S[Services]
    S --> C[ApiClient (Dio + bearer token)]
  end
  C -- HTTPS /api/v1 --> API
  subgraph Server["Laravel backend"]
    API[API controllers] --> SV[Services: Cart, Checkout, Inventory, Order, Payment, Pricing]
    ADM[Filament admin /admin] --> SV
    SV --> DB[(PostgreSQL)]
    SV --> Q[Queue: notifications]
    SCH[Scheduler] --> SV
  end
  SV -- verify_by_reference --> FW[Flutterwave]
  FW -- webhook --> API
  Q --> FCM[Firebase Cloud Messaging]
  SV --> R2[(R2 / S3 images)]
```

## Principles

- **One source of truth for business rules.** Prices, promotions, delivery fees, stock, order status rules and payment verification run only on the server. The app displays what the API returns (including formatted `UGX 85,000` strings) and re-reads the cart before checkout.
- **Every product has at least one variant.** A product without options has a single default variant, so cart lines, stock and order lines always point at a variant.
- **Stock is reserved, then committed.** Checkout locks the variant rows (`SELECT … FOR UPDATE`, in id order to avoid deadlocks) and moves stock to `quantity_reserved`. Cash-on-delivery orders commit immediately; online orders commit when payment is verified, and are cancelled with stock released after `SHOP_RESERVATION_MINUTES` (job `orders:expire-reservations`, every 5 minutes). Database CHECK constraints stop stock going negative.
- **Payments are provider-agnostic.** `App\Payments\Contracts\PaymentGateway` is implemented by `FlutterwaveGateway`; `config/payments.php` maps each method (MTN, Airtel, card) to a gateway, so Pesapal or a direct MTN integration can be added without touching checkout.
- **Order snapshots.** Order lines copy product name, variant, SKU, image and price at purchase time; the shipping address is copied into the order.

## Payment flow

```mermaid
sequenceDiagram
  participant App
  participant API
  participant FW as Flutterwave
  App->>API: POST /checkout (address, method)
  API-->>App: order (stock reserved, can_pay=true)
  App->>API: POST /payments/initiate (order, method, phone, idempotency_key)
  API->>FW: charge (mobile_money_uganda / hosted card link)
  FW-->>API: processing + redirect URL
  API-->>App: payment (processing, redirect_url)
  App->>FW: opens redirect in in-app browser (card / OTP), customer approves on phone
  FW-->>API: webhook (verif-hash checked) -> triggers verification only
  loop every 4 s, up to 3 min
    App->>API: GET /payments/{id}
    API->>FW: GET /transactions/verify_by_reference
    API-->>App: status
  end
  Note over API: Paid only if reference, amount and UGX match. Stock committed, customer notified.
```

- The same `idempotency_key` returns the same payment, so a double tap can't charge twice; a retry after a failure uses a new key.
- A second attempt within 2 minutes of an open one is refused; older open attempts are cancelled when a new one starts.
- Webhook events are stored with a unique `(provider, event_id)` so duplicates are processed once.
- A payment that succeeds after its order expired is recorded and flagged for staff (refund or restore), never silently dropped.

## Roles

| Role | Can |
| --- | --- |
| customer | Use the app. No admin panel access. The API has no admin endpoints, every endpoint is scoped to the signed-in person, and disabled accounts lose their tokens (`EnsureCustomerToken`). |
| staff | Admin panel: dashboard, products, categories, collections, inventory, orders, customers, promotions, banners, delivery zones. |
| admin (owner) | Everything staff can, plus settings, reports, payments (re-verify), team management and the activity log. |

Create the first owner with `php artisan store:create-admin owner@example.com` or via `ADMIN_EMAIL` / `ADMIN_PASSWORD` when seeding.

## Mobile app structure (`mobile/lib`)

| Folder | Contents |
| --- | --- |
| `config/` | Build-time settings (`--dart-define`): `API_BASE_URL`, `PAYMENT_RETURN_URL`, `ENABLE_ANALYTICS` |
| `core/theme` | Colours, type scale (Manrope / Inter / Spline Sans Mono), spacing, radii, motion from the Stitch design system |
| `core/network`, `core/storage` | Dio client, error mapping, secure token storage |
| `core/router` | GoRouter routes, sign-in guard, bottom navigation shell |
| `models/` | API models (Money is integer UGX + server-formatted string) |
| `services/` | One class per API area, plus Firebase bootstrap and push |
| `providers/` | Riverpod state: session, catalogue, product lists (infinite scroll), cart, wishlist, orders |
| `widgets/` | Reusable components: buttons, chips/tags, product cards, search field, stepper, state views, forms |
| `features/` | Screens: splash, onboarding, authentication, home, collections, categories, products, search, wishlist, cart, checkout, payments, orders, notifications, profile |
