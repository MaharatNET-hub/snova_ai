# Snova AI — Swift Deliver (Flutter)

A Flutter port of the **Swift Dispatch** courier-coordination platform, originally
built as a TanStack Start / React + TypeScript web app on Supabase.

The port keeps the original's behaviour, data model and copy: the same Supabase
project and schema, the same pricing rules, the same three-language dictionary
(English / Arabic / Urdu with RTL), and the same three portals.

## Portals

| Portal | Source it ports | Tabs |
| --- | --- | --- |
| Customer | `src/routes/_authenticated/customer.tsx` | Map · New order · Track · Account |
| Captain (driver) | `src/routes/_authenticated/driver.tsx` | Home · Orders · Wallet · Account |
| Admin | `src/routes/_authenticated/admin.tsx` | Dispatch · Customers · Captains · Finance · Payouts · Complaints · Ratings · Settings · Support |

## Layout

```
lib/
  core/          theme tokens, i18n, multi-stop routing, notification copy
  l10n/          dictionary.dart — 504 keys x 3 languages, generated from i18n.tsx
  models/        enums, orders/profiles/…, platform settings + the pricing engine
  services/      Supabase client wrapper, auth state, realtime live-query helper
  screens/       auth · customer · driver · admin · shared sheets and dialogs
  widgets/       the "Swift" design-system pieces, order cards, map
```

### What maps to what

- `src/lib/store.ts` → `lib/models/settings.dart` (`calcFare`, `driverEarnings`,
  `parseVehiclePricing`) and `lib/services/supabase_service.dart` (the actions).
- `src/lib/store.ts` → `useLiveQuery` → `lib/services/live_query.dart`, which
  re-runs a query on Postgres change events with an optional poll fallback.
- `src/lib/i18n.tsx` → `lib/core/i18n.dart` + `lib/l10n/dictionary.dart`.
- `src/lib/stops.ts` → `lib/core/stops.dart` (nearest-neighbour stop chaining).
- `src/lib/notifications.ts` → `lib/core/notifications.dart`.
- `src/lib/vehicle.tsx` → `lib/models/vehicle.dart`, including the shared
  per-vehicle gradient palette.
- `src/styles.css` design tokens → `lib/core/theme.dart`.

### Deliberate substitutions

- **Maps.** The web app uses the Google Maps JS SDK with a billed browser key.
  The port renders with `flutter_map` over OpenStreetMap tiles and falls back to
  a painted grid that preserves relative pin positions when tiles are
  unreachable, so the UI is never blank.
- **Toasts.** `sonner` → `ScaffoldMessenger` snack bars with the same tones.
- **Icons.** Lucide → Material icons; the vehicle artwork is the original PNG set.

## Running it

```bash
flutter pub get
flutter run -d chrome        # or an Android / iOS device
```

Supabase credentials default to the same project the web app used. Override them
without editing source:

```bash
flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
```

## Live build

Pushing to `main` or the development branch runs `.github/workflows/deploy-web.yml`,
which builds `flutter build web --release` and publishes it to GitHub Pages at
`https://<owner>.github.io/snova_ai/`.
