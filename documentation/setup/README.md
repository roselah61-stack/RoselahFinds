# Setup, configuration and deployment

## 1. Local development

### Backend

Requirements: PHP 8.3 with `pdo_pgsql`, `intl`, `gd`, `bcmath`; Composer 2; PostgreSQL 16.

```bash
createuser -P roselah            # choose a password
createdb -O roselah roselah_finds
createdb -O roselah roselah_finds_test   # used by the test suite

cd backend
cp .env.example .env             # set DB_PASSWORD, ADMIN_EMAIL, ADMIN_PASSWORD
composer install
php artisan key:generate
php artisan migrate --seed       # categories, collections, delivery zones, owner account
php artisan storage:link
php artisan serve                # http://localhost:8000  (admin: /admin)
php artisan queue:work           # sends notifications
php artisan schedule:work        # every 5 min: cancels unpaid online orders past their hold time
```

Sample products for trying the app (never in production): `php artisan db:seed --class=DemoCatalogueSeeder`.

Run the tests: `php artisan test` (uses the `roselah_finds_test` database from `phpunit.xml`).

### Mobile

Requirements: Flutter 3.50 or newer (Dart 3.14), Android Studio with an emulator, Xcode for iOS.

```bash
cd mobile
flutter pub get
flutter run                                              # Android emulator -> http://10.0.2.2:8000
flutter run --dart-define=API_BASE_URL=http://192.168.1.20:8000/api/v1   # a phone on your Wi-Fi
flutter test
```

Debug builds may use plain HTTP to `10.0.2.2`/`localhost` only; release builds require HTTPS.

Build-time settings (`--dart-define`):

| Name | Default | Meaning |
| --- | --- | --- |
| `API_BASE_URL` | `http://10.0.2.2:8000/api/v1` | API address |
| `PAYMENT_RETURN_URL` | `http://10.0.2.2:8000/payments/complete` | Must equal the server's `FLUTTERWAVE_REDIRECT_URL` (or `APP_URL/payments/complete`) |
| `ENABLE_ANALYTICS` | `false` | Turn on Firebase Analytics (customers can still opt out in Account) |

## 2. Payments (Flutterwave)

The code supports MTN MoMo and Airtel Money (Uganda mobile money charge) and Visa/Mastercard (Flutterwave hosted page). Online methods stay hidden in the app until keys are set.

1. Create a Flutterwave business account and complete KYC for Uganda (UGX collections, mobile money enabled).
2. In **Settings → API keys**, copy the **test** secret and public keys into `FLUTTERWAVE_SECRET_KEY` and `FLUTTERWAVE_PUBLIC_KEY`.
3. In **Settings → Webhooks**, set the URL to `https://<api-domain>/api/v1/payments/webhook/flutterwave`, choose a long random **secret hash**, and put the same value in `FLUTTERWAVE_WEBHOOK_HASH`.
4. Set `APP_URL` to the public API URL (Flutterwave must reach the webhook; for local testing use a tunnel such as `cloudflared tunnel --url http://localhost:8000`).
5. In the admin, **Settings → Payments**, tick the methods to offer.
6. Sandbox checklist, all must pass before switching to live keys:
   - MTN and Airtel test numbers: order becomes **Paid** only after the app shows success, and the admin payment shows "verified".
   - Card with Flutterwave test cards: success, decline and abandoned page.
   - Wrong amount or currency in a manipulated callback is rejected (covered by `PaymentTest`).
   - Leaving the app mid-payment and coming back: the order page shows the right status.
   - Unpaid order is cancelled and stock released after `SHOP_RESERVATION_MINUTES`.
7. Swap to live keys, keep the webhook hash secret, and make one small real payment of each type.

Staff can **Re-verify** a payment in the admin (asks Flutterwave again) and **Record cash collected** for cash on delivery; both are logged. Nobody can mark an online payment paid by hand.

## 3. Firebase (push notifications, Crashlytics, Analytics)

The app runs without Firebase; push simply stays off and notifications still appear in the in-app inbox.

1. Create a Firebase project; add an Android app with package `com.roselahfinds.roselah_finds` and an iOS app with the bundle id from Xcode.
2. Install the FlutterFire CLI (`dart pub global activate flutterfire_cli`) and run `flutterfire configure` in `mobile/`. It adds `google-services.json`, `GoogleService-Info.plist`, the Gradle plugins and `lib/firebase_options.dart`.
3. In `lib/services/firebase_service.dart`, change `Firebase.initializeApp()` to `Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)` and import `../firebase_options.dart`.
4. iOS: in Xcode enable **Push Notifications** and **Background Modes → Remote notifications**, and upload an APNs key in Firebase **Project settings → Cloud Messaging**.
5. Server: in Firebase **Project settings → Service accounts**, generate a private key JSON. Copy it to the server outside the web root (e.g. `/etc/roselah/firebase.json`, readable only by the PHP user) and set `FIREBASE_CREDENTIALS=/etc/roselah/firebase.json`.

These files are git-ignored. Never commit them.

## 4. Product images (Cloudflare R2 or any S3-compatible storage)

Locally images go to `storage/app/public`. For production:

1. Create an R2 bucket, enable public access (or connect a custom domain such as `images.roselahfinds.com`).
2. Create an R2 API token with read/write on that bucket.
3. Set `MEDIA_DISK=s3`, `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_BUCKET`, `AWS_DEFAULT_REGION=auto`, `AWS_ENDPOINT=https://<account-id>.r2.cloudflarestorage.com`, `AWS_URL=<public bucket URL>`, `AWS_USE_PATH_STYLE_ENDPOINT=true`.

Uploads in the admin accept JPEG, PNG and WebP up to 5 MB and are resized to 1600 px.

## 5. Email

Password-reset codes and staff password resets are emailed. Set `MAIL_MAILER` and its credentials (SMTP, Postmark or Resend) and `MAIL_FROM_ADDRESS`. Until then emails go to `storage/logs/laravel.log`.

## 6. Deploying the backend

Any Linux VPS (2 GB RAM is enough to start) with Nginx, PHP-FPM 8.3 and PostgreSQL 16, or a managed platform such as Laravel Cloud / Forge.

```bash
git clone <repo> /var/www/roselah && cd /var/www/roselah/backend
composer install --no-dev --optimize-autoloader
cp .env.example .env   # APP_ENV=production, APP_DEBUG=false, APP_URL=https://api.<domain>, real secrets
php artisan key:generate
php artisan migrate --force
php artisan db:seed --force          # first deploy only: categories, zones, owner
php artisan storage:link
php artisan config:cache route:cache view:cache
php artisan filament:optimize
```

- Point Nginx `root` to `backend/public`, force HTTPS (Let's Encrypt), and set `client_max_body_size 10m`.
- Queue worker (Supervisor or systemd): `php artisan queue:work --tries=3 --max-time=3600`.
- Scheduler (cron, every minute): `* * * * * cd /var/www/roselah/backend && php artisan schedule:run >> /dev/null 2>&1`.
- After each deploy: `php artisan migrate --force && php artisan optimize && php artisan queue:restart`.
- Optionally move the admin to a less obvious path with `ADMIN_PATH`.

### Backups

- Database: nightly `pg_dump -Fc roselah_finds > /backups/roselah-$(date +%F).dump`, copied off the server (e.g. to a separate R2 bucket), kept 30 days. Test a restore (`pg_restore -d roselah_restore file.dump`) at least once a month.
- Images: enable R2 object versioning or a periodic bucket copy.
- Keep `.env`, the Firebase JSON and the Android upload keystore in a password manager.

## 7. Releasing the app

### Android

1. Create an upload keystore: `keytool -genkey -v -keystore ~/roselah-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload`.
2. Create `mobile/android/key.properties` (git-ignored) and configure `signingConfigs` in `android/app/build.gradle.kts` as in the Flutter docs ("Build and release an Android app").
3. Build: `flutter build appbundle --release --dart-define=API_BASE_URL=https://api.<domain>/api/v1 --dart-define=PAYMENT_RETURN_URL=https://api.<domain>/payments/complete`.
4. Upload to Google Play Console; fill in the Data safety form (name, email, phone, address for orders; payments handled by Flutterwave).

### iOS

`flutter build ipa --release` with the same `--dart-define` values, then upload with Xcode or Transporter. Needs an Apple Developer account.

## 8. Before going live

- [ ] Real products, photos and stock entered in the admin; demo seeder never run on production.
- [ ] Store settings: contact phone, WhatsApp, email, address, about text, minimum order, payment methods.
- [ ] Delivery zones and fees reviewed.
- [ ] Flutterwave sandbox checklist passed, live keys set.
- [ ] Firebase configured and a test push received on Android and iPhone.
- [ ] Mail sending works (try "Forgot password").
- [ ] Backups running and a restore tested.
- [ ] Registered with Uganda's Personal Data Protection Office (PDPO) as a data controller/processor.
- [ ] Staff accounts created with the `staff` role; only the owner has `admin`.
