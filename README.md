# Roselah Finds

*Discover Something You Love.*

Roselah Finds is a single-owner online store for fashion, accessories, beauty and lifestyle finds in Uganda, priced in UGX. This repository holds the whole system:

| Folder | What it is |
| --- | --- |
| `backend/` | Laravel 13 REST API (`/api/v1`), Filament 5 admin panel, PostgreSQL schema, payments, notifications, scheduled jobs |
| `mobile/` | Flutter app for Android and iOS (Riverpod, GoRouter, Dio), built from the Google Stitch designs |
| `documentation/` | Architecture, database (ERD), API reference and setup / deployment guides |

## Quick start (local)

```bash
# Backend (needs PHP 8.3, Composer, PostgreSQL 16)
cd backend
cp .env.example .env          # fill DB_* and ADMIN_EMAIL / ADMIN_PASSWORD
composer install
php artisan key:generate
php artisan migrate --seed    # categories, collections, delivery zones, owner account
php artisan storage:link
php artisan serve             # API at http://localhost:8000/api/v1, admin at /admin
php artisan queue:work        # notifications (separate terminal)
php artisan schedule:work     # releases stock held by unpaid orders (separate terminal)

# Mobile (needs Flutter 3.50+)
cd ../mobile
flutter pub get
flutter run                   # Android emulator talks to the API at http://10.0.2.2:8000
```

Optional sample catalogue for testing the app: `php artisan db:seed --class=DemoCatalogueSeeder` (refuses to run in production).

Full instructions, including Flutterwave, Firebase, image storage and going live: [documentation/setup](documentation/setup/README.md).

## Tests

```bash
cd backend && php artisan test     # 48 feature tests: auth, catalogue, cart, checkout, stock, payments, data isolation, admin
cd mobile && flutter test          # 32 tests: components, sign-in, listing, cart, checkout, payment flow
```

## What still needs real credentials

Nothing in the code fakes a payment or a notification. These features switch on once their configuration exists:

| Feature | Needs | Until then |
| --- | --- | --- |
| MTN MoMo, Airtel Money, card | Flutterwave secret key, public key and webhook hash; a sandbox payment verified end to end | The app offers cash on delivery only |
| Push notifications, Crashlytics, Analytics | Firebase project (`google-services.json`, `GoogleService-Info.plist`, service-account JSON on the server) | Notifications still appear in the in-app inbox |
| Product images in production | Cloudflare R2 (or any S3-compatible) bucket | Images are stored on the server's public disk |
| Password-reset emails | An SMTP or Postmark/Resend mail account | Emails are written to the log |

## Security rules this code follows

- `.env` files, keys and Firebase/Google files are git-ignored; only `.env.example` placeholders are committed.
- Payment secrets live only on the server. The app never decides a payment succeeded: orders are marked paid only after the server verifies the transaction with Flutterwave (reference, amount, UGX). Card details are entered on Flutterwave's page and never touch our servers.
- Staff can record cash collected on delivery and re-verify online payments; every such action is written to the activity log.
- Customers can't reach admin functions: the admin panel only admits active staff/admin accounts, the API has no admin endpoints and only returns the signed-in person's own data, and app registration always creates a customer.
