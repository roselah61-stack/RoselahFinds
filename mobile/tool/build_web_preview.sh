#!/usr/bin/env bash
# Builds the clickable web preview (sample data, no real backend) into build/web_preview.
# Preview only: lib/main_preview.dart and lib/preview/ are never used by the real app.
set -e

ROOT="$(cd "$(dirname "$0")/.." && pwd)"; cd "$ROOT"
flutter analyze lib/main_preview.dart lib/preview | tail -1
flutter build web --release -t lib/main_preview.dart --no-web-resources-cdn --no-source-maps -o "${OUT:-build/web_preview}" | tail -1
cd "${OUT:-build/web_preview}"
rm -f canvaskit/skwasm* .last_build_id assets/AssetManifest.bin assets/NOTICES canvaskit/*.symbols canvaskit/*/*.symbols
find . -name "*.frag" -delete  # not servable from a Claude page; not used on web
mkdir -p images && cp "$ROOT"/preview_images/*.jpg images/
python3 - <<'PY'
import re
p='index.html'; s=open(p).read()
s=s.replace('<base href="/">','')
s=re.sub(r'<title>[^<]*</title>','<meta name="viewport" content="width=device-width, initial-scale=1">\n  <title>Roselah Finds app preview</title>\n  <meta name="claude:search" content="A clickable web preview of the Roselah Finds shopping app with a sample catalogue. Browse collections and products, add to cart, save to a wishlist, check out with cash on delivery and track the order. Coral, lavender and cream mobile store design.">',s)
s=re.sub(r'<meta name="description" content="[^"]*">','<meta name="description" content="Roselah Finds app preview">',s)
s=s.replace('content="roselah_finds"','content="Roselah Finds"')
open(p,'w').write(s)
PY
