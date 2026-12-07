# SNEAKIN demo verification

## Latest verification run (Complete Customer Shopping Experience, post-final source edit)

- **ESLint (`pnpm lint`):** Passed (`0` errors, `0` warnings).
- **Unit tests (`pnpm test`):** Passed **`37/37` tests across 7 files** in `511ms` (`product-media.test.js` 4, `catalogue-filters.test.js` 3, `staff.test.js` 3, `extensions.test.js` 5 including PDF 1.4 receipt generation, `storefront.test.js` 8, `settings.test.js` 6, `core.test.js` 8).
- **Production build (`pnpm build`):** Passed in `1.03s`; main `index` chunk `216.66 kB` (`58.74 kB` gzip), lazy `leaflet-src` `148.48 kB` (`43.24 kB` gzip), `DashboardPage` `8.93 kB`, lazy `model-viewer` `1,024.72 kB`.
- **Full Playwright + `axe-core` E2E (`SEEKIN_E2E_FIXTURES=1 pnpm.cmd test:e2e --workers 2`):** Passed **`34/34` tests across `desktop-chrome` (`1440px`) and `mobile-320` (`320px`) in `1.1m`**, covering Wishlist -> Move to Bag, Checkout -> Interactive Leaflet Map with draggable marker & Lat/Lng coordinates, fixed WCAG `label-content-name-mismatch` & `/checkout` disabled contrast, PDP 360° viewer, UK/US/EU/CM size guide, intelligent search, `/compare`, mega-menu, Account menu, breadcrumbs, Staff/Admin guards, and **`0` `axe-core` violations / `0` JS page errors**.

| Check | Observed result |
|---|---|
| `pnpm lint` | Passed (`0` errors). |
| `pnpm test` | `37` passed across `7` files (`511ms`). |
| `pnpm build` | Passed (`1.03s`); main bundle `216.66 kB` (`58.74 kB` gzip). |
| Isolated Playwright + `axe-core` (`desktop-chrome` & `mobile-320`) | `34` passed, `0` failed (`1.1m`). |

## Preview

For an isolated demonstration, start Vite in one PowerShell terminal using the fake host below. Use the Playwright tests in a second terminal. Playwright supplies all responses for that host, including orders and payment availability. A normal browser on the fixture port will have no catalogue connection unless the test is running.

```powershell
Set-Location C:\ecommerce
$env:VITE_SUPABASE_URL = 'https://seekin-test.invalid'
$env:VITE_SUPABASE_PUBLISHABLE_KEY = 'local-fixture-key'
$env:VITE_LIVE_MANUAL_UPI = 'false'
pnpm.cmd dev --host localhost --port 5174 --strictPort
```

```powershell
Set-Location C:\ecommerce
$env:SEEKIN_E2E_FIXTURES = '1'
pnpm.cmd test:e2e --workers 2
```

Add `--headed` for a visual run or `--grep 'retail demo checkout|manufacturer references|owner dashboard'` for a shorter demonstration. For ordinary local preview outside fixture mode use `pnpm dev` and your privately configured public Supabase URL and publishable/anonymous key. Avoid submitting orders against a live project during demonstration.

## Constraints

- No external credential is required for fixture demonstrations. Live Supabase needs public client configuration, an isolated environment and designated accounts. Live payments additionally require approved server-side provider integration, test credentials and webhook signing verification. The existing map flow has manual fallback.
- The seven reference entries at `/sneaker-guide` link to manufacturer pages only. No image license, stock, or merchant price is implied. Bundled synthetic demo art stays explicitly labelled.
- No database migration, real order, real payment, data deletion or deployment occurred.
# Product catalogue/media checkpoint — 2026-12-07

## Commands and actual results

- `pnpm.cmd lint` — passed (exit code 0).
- `pnpm.cmd test` — passed: 7 test files, 36 tests.
- `pnpm.cmd build` — passed (Vite 8.4.1, 2.32s). Build warns that the lazy `model-viewer` chunk is 1,024.72 kB, above the 650 kB threshold.
- `$env:SEEKIN_E2E_FIXTURES='1'; pnpm.cmd test:e2e --workers 2` — failed: 14 passed / 20 failed. The fixture server at localhost:5174 stopped during the run (connection refused). Mobile-browser tests were also reported failed during setup. Two desktop assertions failed: gallery fixture did not show the expected pink SVG, and filtered product count did not match the asserted zero. E2E is not verified/passing.

## Scope and limits

- Browser inspection of the running storefront and `/sneaker-guide` confirmed that the 16 manufacturer references are not active catalogue records. Storefront products still come from Supabase RPCs and local rows include demo products with synthetic SVG art.
- No licensed exact-SKU photography was available (0/16). No image was downloaded or hotlinked. No live database or Storage records were changed.
- Admin upload/preview validation was reviewed locally; actual Storage upload, live authorization, customer checkout and admin order processing were not tested in this checkpoint.
