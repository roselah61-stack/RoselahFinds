# Database

PostgreSQL 16. All money columns are integers in UGX (no decimals). Migrations live in `backend/database/migrations`; run `php artisan migrate`.

## Entity relationship diagram

```mermaid
erDiagram
  users ||--o{ addresses : has
  users ||--o| carts : has
  users ||--o| wishlists : has
  users ||--o{ orders : places
  users ||--o{ device_tokens : registers
  users ||--o{ reviews : writes
  users ||--o{ notifications : receives
  delivery_zones ||--o{ addresses : covers
  delivery_zones ||--o{ orders : prices

  categories ||--o{ categories : "parent of"
  categories ||--o{ products : contains
  products ||--o{ product_images : has
  products ||--|{ product_variants : "has at least one"
  product_variants ||--|| inventory : "stock row"
  product_variants ||--o{ inventory_movements : logs
  collections }o--o{ products : "collection_product"
  promotions }o--o{ products : "promotion_products"
  promotions }o--o{ categories : "promotion_categories"

  carts ||--o{ cart_items : holds
  cart_items }o--|| product_variants : of
  wishlists ||--o{ wishlist_items : holds
  wishlist_items }o--|| products : of

  orders ||--|{ order_items : contains
  order_items }o--o| product_variants : "snapshot of"
  orders ||--o{ payments : "paid by"
  orders ||--o{ order_status_history : tracks
  orders ||--o| deliveries : "delivered by"
  products ||--o{ reviews : receives

  users {
    bigint id PK
    string email UK
    string phone UK
    string role "customer | staff | admin"
    bool is_active
  }
  products {
    bigint id PK
    bigint category_id FK
    string slug UK
    int price "UGX"
    int compare_at_price "UGX, optional"
    jsonb option_names
    string status "draft | published | archived"
    int sales_count
  }
  product_variants {
    bigint id PK
    bigint product_id FK
    string sku UK
    jsonb options "e.g. Colour: Sand"
    int price "UGX, optional override"
    bool is_default
  }
  inventory {
    bigint product_variant_id UK
    int quantity_on_hand "CHECK >= 0"
    int quantity_reserved "CHECK 0..on_hand"
    int low_stock_threshold
  }
  orders {
    bigint id PK
    string order_number UK
    string status
    string payment_status
    string payment_method
    int subtotal
    int discount_total
    int delivery_fee
    int total
    jsonb shipping_address "snapshot"
    bool stock_committed
    timestamp reservation_expires_at
  }
  order_items {
    string product_name "snapshot"
    string variant_name "snapshot"
    string sku "snapshot"
    int unit_price
    int quantity
    int line_total
  }
  payments {
    string reference UK
    string idempotency_key UK
    string provider
    string provider_reference
    int amount
    string currency "UGX"
    string status
    timestamp verified_at
    bigint reconciled_by FK
  }
```

## Tables

| Table | Purpose and key rules |
| --- | --- |
| users | Customers, staff and the owner. `role` is never taken from app input. Soft deletes. |
| addresses | Customer delivery addresses, each in an active delivery zone. One default per customer. |
| delivery_zones | Areas with a flat delivery fee and an estimate (e.g. "Same day"). |
| categories | Two-level tree via `parent_id`. |
| products | Catalogue items. Full-text search index on name + descriptions (GIN). |
| product_images | Ordered images; `url` holds the storage path or full URL. |
| product_variants | Sellable units. Every product has at least one (a default variant when there are no options). Unique SKU. |
| inventory | One row per variant: on hand and reserved, with CHECK constraints so stock can't go negative or be over-reserved. |
| inventory_movements | Append-only log of every stock change (received, adjusted, reserved, committed, released, restocked) with the resulting levels and who did it. |
| collections, collection_product | Curated edits with manual ordering. |
| carts, cart_items | One cart per customer; unique (cart, variant). |
| wishlists, wishlist_items | One wishlist per customer; unique (wishlist, product). |
| orders | Totals and the address are snapshots at checkout. `reservation_expires_at` set for unpaid online orders. |
| order_items | Product name, variant, SKU, image and prices copied at checkout. |
| payments | One row per attempt. Unique `reference` and `idempotency_key`; raw provider responses kept for audit; manual reconciliation records who and why. |
| payment_webhook_events | Every webhook received, unique per (provider, event_id), with signature result. |
| order_status_history | Every status change with note and who made it; drives the app's tracking timeline. |
| deliveries | Courier, tracking number, schedule and delivery time per order. |
| banners | Home screen hero banners with schedule and link (product, category, collection or https URL). |
| promotions, promotion_products, promotion_categories | Automatic percentage or fixed discounts for the whole store, chosen products or categories, with start/end dates. |
| reviews | Product ratings (moderated: `is_approved`). |
| notifications | Laravel database notifications (`data` is jsonb) – the in-app inbox. |
| device_tokens | FCM registration tokens per customer device. |
| admin_activity_logs | Audit trail of admin and staff actions. |
| store_settings | Key/value store settings edited in the admin (contact details, payment methods, minimum order…). |

Laravel's own tables (`sessions`, `cache`, `jobs`, `failed_jobs`, `personal_access_tokens`, `password_reset_tokens`, `migrations`) are also present.

## Concurrency

Checkout and stock changes run in a transaction that locks the affected `inventory` rows with `SELECT … FOR UPDATE`, always in variant id order. If another customer took the last item first, checkout fails with HTTP 409 and nothing is written. Payment processing locks the payment row, so a webhook and an app status check arriving together apply the result once.

## Backups

Back up PostgreSQL daily (e.g. `pg_dump -Fc roselah_finds > roselah_finds-$(date +%F).dump`, kept off-server for at least 30 days) and the image bucket. See [setup](../setup/README.md#backups).
