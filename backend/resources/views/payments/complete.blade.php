<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <meta name="robots" content="noindex">
    <title>Return to {{ config('app.name') }}</title>
    <style>
        body { margin: 0; min-height: 100vh; display: grid; place-items: center; background: #FFF8F0; color: #29252B; font-family: system-ui, -apple-system, "Segoe UI", sans-serif; }
        main { max-width: 360px; padding: 32px 24px; text-align: center; }
        .dot { width: 72px; height: 72px; margin: 0 auto 20px; border-radius: 50%; background: #FFE4E8; display: grid; place-items: center; font-size: 32px; color: #FF6B81; }
        h1 { font-size: 22px; margin: 0 0 8px; }
        p { color: #77717A; line-height: 1.5; margin: 0; }
    </style>
</head>
<body>
<main>
    <div class="dot" aria-hidden="true">&#10003;</div>
    <h1>Return to the {{ config('app.name') }} app</h1>
    <p>We're confirming your payment with the provider. Your order will update in the app within a few moments.</p>
</main>
</body>
</html>
