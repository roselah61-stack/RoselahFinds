# API reference (`/api/v1`)

- Base URL: `https://<your-api-domain>/api/v1` (locally `http://localhost:8000/api/v1`).
- Send `Accept: application/json`. Authenticated endpoints need `Authorization: Bearer <token>` from login/register (Laravel Sanctum).
- Money is always `{"amount": 85000, "formatted": "UGX 85,000"}` (integer UGX).
- Errors: `{"message": "...", "errors": {"field": ["..."]}}`. Status codes: 401 signed out, 403 not yours, 404 not found, 409 out of stock, 422 validation or business rule, 429 rate limited.
- Lists are paginated Laravel-style: `data`, `links`, `meta.current_page`, `meta.last_page`, `meta.total`.
- Rate limits per minute: auth endpoints (per IP and per email), catalogue 180, signed-in API 120, checkout and payment start 10, webhooks 300.

## Authentication

| Method | Path | Body / notes |
| --- | --- | --- |
| POST | `/register` | `name, email, phone?, password, password_confirmation, device_name` → `{data: {token, user}}`. Always creates a customer. |
| POST | `/login` | `email, password, device_name` → `{data: {token, user}}` |
| POST | `/logout` 🔒 | `fcm_token?` (removes that device from push) |
| GET | `/me` 🔒 | Current user |
| POST | `/forgot-password` | `email` → emails a 6-digit code (same response whether or not the email exists) |
| POST | `/reset-password` | `email, code, password, password_confirmation` (code valid 60 minutes) |

## Catalogue (public; wishlist flags filled in when signed in)

| Method | Path | Notes |
| --- | --- | --- |
| GET | `/settings` | Store name, slogan, contact, minimum order, enabled `payment_methods` (online methods appear only when the gateway is configured) |
| GET | `/home` | `banners, categories, featured_collections, new_arrivals, trending {collection, products}, best_sellers, special_offers, recommended` |
| GET | `/categories` | Top-level categories with `children` and `products_count` |
| GET | `/categories/{slug}` | One category |
| GET | `/collections` | Published collections |
| GET | `/collections/{slug}` | One collection |
| GET | `/products` | Filters: `search, category, collection, min_price, max_price, in_stock=1, on_sale=1, sort (newest, popular, price_asc, price_desc, name, relevance), page, per_page` |
| GET | `/products/{slug}` | Full product with `images, options, variants (price, available_quantity, low_stock)`, plus top-level `related` |
| GET | `/delivery-zones` | Active zones with fee and estimate |

## Customer 🔒

| Method | Path | Notes |
| --- | --- | --- |
| GET / PATCH / DELETE | `/profile` | Profile with `stats {orders, wishlist, unread_notifications}`; update `name, email, phone`; delete needs `password` |
| POST | `/profile/password` | `current_password, password, password_confirmation` |
| GET / POST | `/addresses` | `label?, recipient_name, phone, district?, city, area?, street?, landmark?, delivery_zone_id, is_default?` |
| PATCH / DELETE | `/addresses/{id}` | Own addresses only |
| GET / POST | `/wishlist` | POST `product_id` |
| DELETE | `/wishlist/{productId}` | |
| GET | `/cart` | Optional `delivery_zone_id` to include the delivery fee. Lines carry `issue` when stock or availability changed; `can_checkout` false until fixed. |
| POST | `/cart/items` | `variant_id` (or `product_id` for products without options), `quantity` (max 20 per line, never above stock) |
| PATCH / DELETE | `/cart/items/{id}` | `quantity` |
| POST | `/checkout` | `address_id, payment_method (mtn_momo, airtel_money, card, cash_on_delivery), contact_name?, contact_phone?, delivery_instructions?` → 201 order. Reserves stock; 409 if an item ran out. |
| GET | `/orders` | `filter=all|active|completed|cancelled` |
| GET | `/orders/{id}` | Items, `timeline`, delivery, `latest_payment`, `can_pay`, `pay_before` |
| POST | `/orders/{id}/cancel` | Only while the order is Pending |
| POST | `/payments/initiate` | `order_id, method (not cash), phone (mobile money), idempotency_key (8–64 chars, new per attempt)` → payment with `status` and `redirect_url` |
| GET | `/payments/{id}` | Re-verifies with the provider and returns the current status. Poll this; never trust the redirect alone. |
| GET | `/notifications` | Inbox, `meta.unread_count` |
| PATCH | `/notifications/{id}/read` | |
| POST | `/notifications/read-all` | |
| POST | `/devices` | `token, platform (android|ios)` – FCM registration |

## Webhooks

| Method | Path | Notes |
| --- | --- | --- |
| POST | `/payments/webhook/flutterwave` | Configure in the Flutterwave dashboard. The `verif-hash` header must equal `FLUTTERWAVE_WEBHOOK_HASH`. The payload only triggers a server-side verification; it is never trusted on its own. |

## Web (not API)

| Path | Notes |
| --- | --- |
| `/admin` | Filament admin panel (path set by `ADMIN_PATH`) |
| `/payments/complete` | Page Flutterwave returns to; the app closes its in-app browser here. Changes nothing. |

## Payment status values

`pending → processing → successful | failed | cancelled | expired`. Order `payment_status`: `unpaid, pending, paid, failed, refunded`. Order `status`: `pending, confirmed, processing, ready_for_delivery, shipped, delivered, cancelled`.
