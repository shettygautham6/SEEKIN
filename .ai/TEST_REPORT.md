# SNEAKIN demo verification

## Latest verification run (Premium Storefront Redesign & Promotional Media, post-final source edit)

- **ESLint (`pnpm lint`):** Passed (`0` errors, `0` warnings).
- **Unit tests (`pnpm test`):** Passed **`36/36` tests across 7 files** in `460ms` (`product-media.test.js` 4, `catalogue-filters.test.js` 3, `staff.test.js` 3, `extensions.test.js` 4, `storefront.test.js` 8, `settings.test.js` 6, `core.test.js` 8).
- **Production build (`pnpm build`):** Passed in `987ms`; main `index` chunk `226.85 kB` (`62.41 kB` gzip), `HomePage` `27.03 kB` (`7.68 kB` gzip), `DashboardPage` `8.90 kB`, lazy `model-viewer` `1,024.72 kB`.
- **Full Playwright + `axe-core` E2E (`SEEKIN_E2E_FIXTURES=1 pnpm.cmd test:e2e --workers 2`):** Passed **`34/34` tests across `desktop-chrome` (`1440px`) and `mobile-320` (`320px`) in `50.4s`**, covering PDP 360° viewer, UK/US/EU/CM size guide, intelligent search, `/compare`, desktop Browse & Brands mega-menu, Account menu, breadcrumbs, editorial campaign hero, budget tiers, mobile gallery touch swipe, URL-persistent compound filters, Staff auth guards, Admin owner queues, and **`0` `axe-core` violations**.
- **Live Browser Visual Audit (`http://localhost:5173/` against Supabase, desktop `1440x900` & mobile `390x844`, dark & light modes):** Verified `17/17` homepage images loaded, bespoke text-free studio/lifestyle campaign artwork (`public/promo/*`), mega-menu & account menu popovers, `SEEKIN Apex Runner (DEMO)` graceful fallback SVG (zero broken icon), vertically centered `<select>` controls, dark-mode nested filter scrollbars, sticky sidebar alignment on `/shop?page=3`, `0` broken images, `0`px horizontal overflow, and `0` console/page errors.

| Check | Observed result |
|---|---|
| `pnpm lint` | Passed (`0` errors). |
| `pnpm test` | `36` passed across `7` files (`460ms`). |
| `pnpm build` | Passed (`987ms`); main bundle `226.85 kB` (`62.41 kB` gzip). |
| Isolated Playwright + `axe-core` (`desktop-chrome` & `mobile-320`) | `34` passed, `0` failed (`50.4s`). |
| Live Browser (`http://localhost:5173/`, Desktop `1440px` & Mobile `390px`, Dark & Light) | `0` broken images, `0`px overflow, `0` console/page errors. |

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
