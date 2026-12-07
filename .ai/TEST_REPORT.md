# SNEAKIN demo verification

## Latest verification run (Advanced Extension Modules 5–19, post-final source edit)

- **ESLint (`pnpm lint`):** Passed (`0` errors, `0` warnings).
- **Unit tests (`pnpm test`):** Passed **`32/32` tests across 6 files** in `430ms` (`catalogue-filters.test.js` 3, `extensions.test.js` 4, `staff.test.js` 3, `storefront.test.js` 8, `settings.test.js` 6, `core.test.js` 8).
- **Production build (`pnpm build`):** Passed in `893ms`. Code-splitting reduced main `index-*.js` from `759.67 kB` to **`216.69 kB` (`61.15 kB` gzip)** and `DashboardPage-*.js` from `425.02 kB` to `8.90 kB` (`vendor-react` `281.24 kB`, `vendor-supabase` `218.88 kB`, `vendor-charts` `427.82 kB`, lazy `model-viewer` `1,024.72 kB` loaded only for interactive 3D).
- **Full Playwright + `axe-core` E2E (`SEEKIN_E2E_FIXTURES=1 pnpm.cmd test:e2e --workers 2`):** Passed **`32/32` tests across `desktop-chrome` and `mobile-320` in `37.8s`**, covering PDP `360° Interactive View`, `UK/US/EU/CM` Size Guide modal, typo-tolerant highlighted search overlay, side-by-side `/compare`, compound URL-persistent filters, valid/invalid coupons, idempotent fixture checkout, 16 manufacturer references, Staff auth guards, and Admin owner queues with **0 `axe-core` violations**.
- **Direct Chromium visual & responsive audit (`1440x900`, `768x1024`, `390x844`):** Verified `/`, `/shop`, `/product/studio-runner`, and `/compare` via scripted screenshot inspection with **`0` broken images**, **`0`px horizontal overflow**, **`0` console errors**, and **`0` page errors**. Caught and fixed an initial `axe-core` `region` landmark finding on the floating `Compare` tray (`<aside aria-label="Product comparison tray">`) and mobile sticky-bar overlap before re-running all checks cleanly.
- **Boundary note:** Fixture E2E validates frontend state transitions and accessibility deterministically without mutating live remote Supabase rows; live PostgreSQL RPC execution of `sneakin_extensions_upgrade.sql`, live Razorpay webhook signing, and multi-user concurrency QA remain outside isolated fixture mode.

## Results

| Check | Observed result |
|---|---|
| `pnpm lint` | Passed (`0` errors). |
| `pnpm test` | `32` passed across `6` files (`430ms`). |
| `pnpm build` | Passed (`893ms`); main bundle `216.69 kB` (`61.15 kB` gzip). |
| Isolated Playwright + `axe-core` (`desktop-chrome` & `mobile-320`) | `32` passed, `0` failed (`37.8s`). |
| Desktop (`1440px`), Tablet (`768px`), Mobile (`390px`) Chromium screenshots | `0` broken images, `0`px overflow, `0` console/page errors. |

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
