# SNEAKIN demo verification

## Latest catalogue and filtering regression

- ESLint passed, 28 unit tests passed, and Vite built successfully with its existing large-bundle warning (759.67 kB minified main chunk).
- The final full fixture browser run passed 30/30 across desktop and mobile in 1.5 minutes. Compound filters, URL reload, multi-select, chip removal, mobile Apply, invalid and valid coupons, idempotency token, and owner processing of the same simulated checkout order were exercised. Guest and owner used distinct browser contexts. These checks do not verify live RPC authorisation or database order writes.
- A direct Chromium inspection confirmed the mobile Apply action stayed in view, zero tested broken product images, zero JavaScript page errors and zero failed local requests. The sandbox blocked the external Google Fonts request and the system font fallback rendered. Screenshots are in `test-results/sneakin-filter-{desktop,mobile}.png`.
- Previous iterations found fixture-context and selector issues, and one suite run timed out before completing. The corrected final run returned exit zero.

## Results

| Check | Observed result |
|---|---|
| `pnpm lint` | Passed. |
| `pnpm test` | 25 passed across four files. |
| `pnpm build` | Passed. Vite reported a 759.55 kB minified main bundle warning. |
| Isolated Playwright, desktop and mobile | 30 passed, zero failed, about 1.3 minutes with two workers. |

The browser run covered keyboard discovery, URL-persistent size/colour/availability, the featured bag and wishlist, delivery PIN and map modal, legacy wholesale redirects, manufacturer references, valid and invalid fixture coupons, and a fixture order with an idempotency key. It also covered fixture customer support, Admin and Staff navigation and guards, axe checks and eight homepage viewports. The initial submission run caught outdated brand text and an inconsistent fixture flag name. Both were corrected and the full suite rerun.

No live concurrency, payment failure/webhook, customer registration and password reset delivery, actual refund/return processing, or every staff permission path was verified. There is no TypeScript check in the JavaScript stack.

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
