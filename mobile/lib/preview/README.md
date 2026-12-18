# Web preview (sample data only)

A clickable browser preview of the app for showing the design and flows.
It is **not** the real app and never talks to the real API.

- `lib/main_preview.dart` starts the app inside a phone-width frame with a PREVIEW banner.
- `lib/preview/preview_backend.dart` is an in-memory stand-in for the API: sample catalogue,
  any email and password signs in, only cash on delivery, data resets on reload.
  Online payment answers "not part of this preview".
- `lib/preview/preview_data.dart` is the sample catalogue, recorded from the demo seeder.
- Build: `mobile/tool/build_web_preview.sh` (output in `build/web_preview`).

The real entry point (`lib/main.dart`) does not import anything from here.
