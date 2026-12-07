# SNEAKIN demo verification

## Live SQL Sync & 6-Category Catalogue Verification (2026-12-07, post-final source edit)

- **ESLint (`pnpm lint`):** Passed (`0` errors, `0` warnings).
- **Unit tests (`pnpm test`):** Passed **`50/50` tests across 8 files** (`1.11s`).
- **Production build (`pnpm build`):** Passed in `2.38s` (`dist/assets/index-Rwhl4ztW.js` `217.64 kB`; existing `model-viewer` `1,024.72 kB` chunk warning).
- **Full Playwright + `axe-core` E2E (`SEEKIN_E2E_FIXTURES=1 pnpm.cmd test:e2e --workers 2`):** Passed **`38/38` tests across `desktop-chrome` (`1440px`) and `mobile-320` (`320px`) in `1.7m`**.
- **Live Browser QA (`http://localhost:5173/` against executed Supabase `hlafprfbpeqlzfbgtleq`):** Verified `0` console/page/RPC errors (`HTTP >= 400`); `/shop` returned **`159 published product(s)`** (`Page 1 of 10`); category filters returned `16` (`accessories-gear`), `15` (`acc-socks`), `15` (`acc-bags`), `15` (`kids-school-shoes`), `15` (`kids-tshirts`), `16` (`men-tshirts`); `/search?q=Socks` returned `11` and `/search?q=Dri-FIT` returned `1`; `/product/seekin-apex-runner-demo` rendered all `6/6` WebP angles (`HTTP 200`); `/product/socks-nike-everyday-plus-crew-3pk` & `/product/men-tee-nike-dri-fit-legend` rendered pricing/sizes/stock/reviews & Add to Bag -> `/checkout`; `390×844` mobile layout rendered cleanly with zero horizontal overflow. Expansion items currently show `Image unavailable` fallback (`ImageOff`) rather than generic sneaker SVGs until product photos are added.

## Hybrid Product Photography verification run (2026-12-07, post-final source edit)

- **ESLint (`pnpm.cmd lint`):** Passed (`0` errors, `0` warnings).
- **Unit tests (`pnpm.cmd test`):** Passed **`50/50` tests across 8 files** (`759ms`), adding `computeProductMediaStats`, `summarizeCatalogueMediaCompletion`, `MEDIA_CLASSIFICATIONS`, `resolveCardMediaPaths`, and `mergeLocalHybridGallery` coverage in `tests/unit/product-media.test.js`.
- **Production build (`pnpm.cmd build`):** Passed in `1.15s` (`dist/assets/index-Bc3RRpRK.js` `217.64 kB`; existing `model-viewer` `1,024.72 kB` chunk warning).
- **Full Playwright + `axe-core` E2E (`SEEKIN_E2E_FIXTURES=1 pnpm.cmd test:e2e --workers 2`):** Passed **`38/38` tests across `desktop-chrome` (`1440px`) and `mobile-320` (`320px`) in `1.2m`**, including `6-image 1200x1200 studio WebP gallery, AI demonstration badge, thumbnail switch, and zoom lightbox load cleanly` on `/product/seekin-apex-runner-demo` (`naturalWidth === 1200`, `0` axe violations).
- **Live Browser QA (`http://localhost:5173/`):** Verified `/`, `/shop`, and `/product/seekin-apex-runner-demo` (`HTTP 200`, 0 console/page errors, all 6 WebP gallery angles + thumbnail switcher + `Zoom 1.75x` lightbox functional).

## Step 8 verification run (Razorpay Gateway, GST & Production Configuration, post-final source edit)

- **ESLint (`pnpm.cmd lint`):** Passed (`0` errors, `0` warnings).
- **Unit tests (`pnpm.cmd test`):** Passed **`48/48` tests across 8 files** (`481ms`), adding `tests/unit/step8.test.js` (`10` tests covering `getCanonicalAppUrl`, `buildAppUrl`, `validateRazorpayPaymentSummary`, `0/5/12/18/28%` intra/inter-state inclusive/exclusive `calculateGstBreakdown`, and formal GST Tax Invoice + DEMO PDF output).
- **Production build (`pnpm.cmd build`):** Passed in `1.02s`; main `index` chunk `217.58 kB` (`59.09 kB` gzip), `OrdersPage` `26.37 kB`, `SettingsPage` `35.15 kB`, lazy `model-viewer` `1,024.72 kB` (existing >650 kB warning).
- **Full Playwright + `axe-core` E2E (`SEEKIN_E2E_FIXTURES=1 pnpm.cmd test:e2e --workers 2`):** Passed **`36/36` tests across `desktop-chrome` (`1440px`) and `mobile-320` (`320px`) in `47.1s`**, including updated `/checkout` payment-method assertions.
- **Unverified / Pending Live Setup:** Remote `step_8_payments_gst_prod.sql` execution, live Razorpay Checkout `rzp_test_*` capture against Edge Functions, webhook delivery from Razorpay servers, and live `RESEND_API_KEY` email delivery remain unexecuted pending Owner credentials and Supabase CLI deploy.

## Latest verification run (Complete Customer Shopping Experience, post-final source edit)

- **ESLint (`pnpm lint`):** Passed (`0` errors, `0` warnings).
- **Unit tests (`pnpm.cmd test`):** Passed **`38/38` tests across 7 files** (latest run `640ms`), including explicit return-item payload bounds.
- **Production build (`pnpm.cmd build`):** Passed in `1.06s`; main `index` chunk `216.66 kB` (`58.74 kB` gzip), lazy `leaflet-src` `148.48 kB` (`43.24 kB` gzip), `DashboardPage` `8.93 kB`, lazy `model-viewer` `1,024.72 kB` (existing >650 kB warning).
- **Full Playwright + `axe-core` E2E (`SEEKIN_E2E_FIXTURES=1 pnpm.cmd test:e2e --workers 2`):** Passed **`36/36` tests across `desktop-chrome` (`1440px`) and `mobile-320` (`320px`) in `1.9m`**, including a new customer-order fixture test for reorder stock lookup and selected return quantities. Existing coverage includes wishlist -> bag, checkout, interactive map, gallery, filters, comparison, route/access checks and axe assertions. The new order-flow test also passed alone in both viewport projects (`2/2`).
- Vite logged `Couldn't load preload assets` warnings during test navigation. Tests passed; the warning is unresolved and its impact is unknown.

| Check | Observed result |
|---|---|
| `pnpm.cmd lint` | Passed (exit 0). |
| `pnpm.cmd test` | `38` passed across `7` files (`640ms`). |
| `pnpm.cmd build` | Passed (`1.06s`); existing large model-viewer chunk warning. |
| Isolated Playwright + `axe-core` (`desktop-chrome` & `mobile-320`) | `36` passed, `0` failed (`1.9m`). |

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
# Premium storefront verification — 2026-12-07

## Actual results

- `pnpm.cmd lint` — passed (exit 0).
- `pnpm.cmd test` — passed, 7 files / 37 tests.
- `pnpm.cmd build` — passed in 1.20 s. Existing chunk-size warning remains: lazy `model-viewer` bundle is 1,024.72 kB (threshold 650 kB).
- Playwright-driven browser audit using system Chrome, script `.ai/screenshots/capture-homepage.mjs` — desktop 1440×900 and mobile 390×844 screenshots captured. Both viewports had no horizontal overflow, all 3 visible campaign images loaded, and axe-core reported 0 violations. Mobile drawer navigated to `/shop?activity=running`; desktop mega-menu and search overlay opened.
- Browser console included external `ERR_NETWORK_ACCESS_DENIED` errors for backend/external requests and one generic 404 message. The source of the 404 is unresolved. Supabase-backed product/brand collections and suggestions were not verified because the backend could not be reached.
- Full Playwright E2E suite was not rerun for this checkpoint. The previous full attempt remains **14 passed / 20 failed** (fixture server termination, mobile setup failures and two desktop gallery/filter assertion failures); see existing results below and do not report E2E as green.

## Screenshots

- Desktop: `.ai/screenshots/sneakin-home-desktop.png`
- Mobile: `.ai/screenshots/sneakin-home-mobile.png`

