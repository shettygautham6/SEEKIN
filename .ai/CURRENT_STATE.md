# CURRENT_STATE.md — SEEKIN Resume Point

## Live Supabase Sync & 6-Category Catalogue Verification — 2026-12-07 (IST)

- **Supabase Migrations Executed Live (`hlafprfbpeqlzfbgtleq.supabase.co`):**
  - Owner executed [step_8_payments_gst_prod.sql](../step_8_payments_gst_prod.sql) (`4.0.0-step8-payments-gst`), [hybrid_product_photography_upgrade.sql](../hybrid_product_photography_upgrade.sql) (`4.1.0-hybrid-product-photography`), and [category_products_expansion.sql](../category_products_expansion.sql) (`4.2.0-category-products-expansion`) in Supabase Dashboard SQL Editor (`"Success. No rows returned"`).
- **Live Storefront Fixes (`CatalogueBrowsePage.jsx` + `ProductCard.jsx`):**
  - Removed hardcoded `product_type: "sneakers"` filter in [CatalogueBrowsePage.jsx](../src/features/storefront/catalogue/CatalogueBrowsePage.jsx) so `/shop`, `/category/*`, and `/search` include all product types (`accessories`, `shoes`, `t-shirts`, `sneakers`, `sandals`), and updated pagination to read `first?.total ?? first?.total_count ?? 0`.
  - Updated [ProductCard.jsx](../src/components/storefront/ProductCard.jsx) to fall back to `""` (`Image unavailable` / `ImageOff` in `CatalogueImage`) instead of `/demo-assets/sneakers-obsidian.svg` when `product_media` is empty, preventing sneaker graphics on socks, bags, T-shirts, and cleaning kits.
- **Verified (post-final edit):** `pnpm lint` (`0` errors), `pnpm test` (`50/50` across `8` files in `1.11s`), `pnpm build` (`2.38s`), Playwright + `axe-core` (`38/38` across `desktop-chrome` & `mobile-320` in `1.7m`), and live `http://localhost:5173/` QA (`159 published product(s)` on `/shop`; `16` in `accessories-gear`, `15` in `acc-socks`, `15` in `acc-bags`, `15` in `kids-school-shoes`, `15` in `kids-tshirts`, `16` in `men-tshirts`; `/search?q=Socks` = `11`; `/search?q=Dri-FIT` = `1`; 6/6 WebP gallery on `seekin-apex-runner-demo`; Add to Bag -> `/checkout`; mobile `390x844` zero overflow; `0` console/page/RPC errors).
- **Remaining Pending / Unverified Gates:**
  - The `72` expansion products (`category_products_expansion.sql`) show `Image unavailable` until authorized product photography is uploaded via `/admin/catalogue` or AI studio images are generated (`gemini-3.1-flash-image` `HTTP 429` ~`21:02 IST` reset), alongside `175` queued SEEKIN AI slots, `67` third-party `blocked_license` items, and `4` flagged category mismatches.
  - Supabase Edge Function secrets (`RAZORPAY_KEY_ID`, `RAZORPAY_KEY_SECRET`, `RAZORPAY_WEBHOOK_SECRET`, `APP_URL`, `ALLOWED_ORIGINS`) and live Razorpay capture/webhook remain pending.
  - `vercel.json` SPA rewrite (`/* -> /index.html`) is not yet added for Vercel deep-link refreshes.

## Hybrid Product Photography checkpoint — 2026-12-07

- **Implemented & Verified Code Upgrades (`hybrid_product_photography_upgrade.sql` + UI):**
  - Extracted `sneakin-image-planning-kit.zip` into `product-media/` (`612` rows across `102` products).
  - Phase 1 model verification completed for all `71` third-party branded products (`67` mapped to verified manufacturer families/style references & marked `blocked_license` pending brand authorization; `4` flagged `flagged_category_mismatch` — `Comet` T-Shirts `demo-seed-p-073`/`082` & `Gully Labs` T-Shirts `demo-seed-p-074`/`083`). See [BRANDED_MODEL_IDENTIFICATION.md](BRANDED_MODEL_IDENTIFICATION.md).
  - Phase 3/4/5: Generated & converted **`11` photorealistic `1200×1200` WebP studio images** into `product-media/products/` and `public/product-media/products/`: complete **6/6** gallery for `seekin-apex-runner-demo` (`01-side`..`06-outsole`) plus **5** primary `01-side.webp` images (`demo-seed-p-001`, `demo-seed-p-002`, `demo-seed-p-003`, `demo-seed-p-004`, `demo-seed-p-009`). Remaining **`175`** SEEKIN AI rows are preserved in `product-media/ai-photo-prompts.md` and `image-manifest.csv` (`queued_quota_exhausted`) after `gemini-3.1-flash-image` hit `HTTP 429 RESOURCE_EXHAUSTED` (~2h20m reset).
  - Upgraded [ProductCard.jsx](../src/components/storefront/ProductCard.jsx) (secondary hover photo transition, responsive `sizes`, `AI Demo` badge), [ProductDetailPage.jsx](../src/features/storefront/product/ProductDetailPage.jsx) (full-screen 1.75x zoom lightbox with keyboard/thumbnail navigation, colour-specific galleries, `AI Demonstration` badge), [localProductMedia.js](../src/lib/localProductMedia.js), [CataloguePage.jsx](../src/features/admin/catalogue/CataloguePage.jsx) (catalogue `X/6` completion metrics & filter, asset classification, source URL, angle tag, image replace button), and [hybrid_product_photography_upgrade.sql](../hybrid_product_photography_upgrade.sql).
- **Verified (post-final edit):** `pnpm.cmd lint` (`0` errors), `pnpm.cmd test` (`50/50` across `8` files in `759ms`), `pnpm.cmd build` (`1.15s`), Playwright + `axe-core` (`38/38` across `desktop-chrome` & `mobile-320` in `1.2m`), and live `http://localhost:5173/` browser QA (6/6 WebP studio gallery & lightbox verified visually on `/product/seekin-apex-runner-demo`).
- **Pending Owner / External Gates:** Run [hybrid_product_photography_upgrade.sql](../hybrid_product_photography_upgrade.sql) in Supabase SQL Editor alongside [step_8_payments_gst_prod.sql](../step_8_payments_gst_prod.sql), resume queued SEEKIN AI batch generation after model quota resets, and obtain written brand/supplier image licenses for the 67 verified third-party branded products (plus resolve 4 flagged category mismatches).

## Step 8: Razorpay Gateway, GST & Production Configuration checkpoint — 2026-12-07

- **Implemented:**
  - Additive SQL migration [step_8_payments_gst_prod.sql](../step_8_payments_gst_prod.sql) (`4.0.0-step8-payments-gst`): `razorpay_orders`, `payment_attempts`, `webhook_events`, `payment_records` / `refunds` / `reconciliation_records` / `invoices` expansions, non-secret `business_profile` / `invoice_config` / `notification_config` settings, and `service_role` RPCs (`backend_issue_order_invoice`, `backend_confirm_razorpay_payment`, `backend_mark_razorpay_payment_failed`, `backend_record_razorpay_refund`).
  - Supabase Edge Functions (`supabase/functions/`): `_shared/razorpay.ts`, `create-razorpay-order`, `verify-razorpay-payment`, `razorpay-webhook`, and `admin-process-razorpay-refund` using native Web Crypto HMAC-SHA256 verification and strict server-side amount/currency/order validation.
  - Canonical URL helper (`src/lib/appUrl.js`), Auth `VITE_APP_URL` redirect routing across Customer/Admin/Staff auth pages, live/test Razorpay Checkout flow in `CheckoutPage.jsx` (preserving COD / Manual UPI Demo / Razorpay Test Simulator fallbacks), formal GST Tax Invoice & DEMO receipt PDF generation (`src/lib/receiptPdf.js`, `CustomerOrdersPage.jsx`), Admin GST 0/5/12/18/28% slab presets (`PricingPage.jsx`), Admin Payments & Razorpay tab + Edge refund controls (`OrdersPage.jsx`), unlocked Live Razorpay toggle + Business Profile/Invoice/Email preferences (`SettingsPage.jsx`), and full [DEPLOYMENT.md](DEPLOYMENT.md) runbook + `.env.example`.
- **Verified (post-final code edit):** `pnpm.cmd lint` (`0` errors), `pnpm.cmd test` (`48/48` passed across `8` files in `481ms`), `pnpm.cmd build` (`1.02s`; existing lazy `model-viewer` 1,024.72 kB chunk warning), and isolated Playwright + `axe-core` (`36/36` passed across `desktop-chrome` & `mobile-320` in `47.1s`).
- **Pending Manual Execution / External Gates:** `step_8_payments_gst_prod.sql` execution in Supabase SQL Editor, Edge Function secret setup & deployment (`create-razorpay-order`, `verify-razorpay-payment`, `razorpay-webhook --no-verify-jwt`, `admin-process-razorpay-refund`), Razorpay Webhook URL configuration, and live Test/Production credentials (`VITE_APP_URL`, `VITE_RAZORPAY_TEST_KEY_ID`, `RAZORPAY_KEY_SECRET`, `RAZORPAY_WEBHOOK_SECRET`). Zero live database writes or remote deployments were executed.

## Customer shopping experience checkpoint — 2026-12-07

- Preserved existing intelligent search, multi-select/filter URL behavior, wishlist/cart, demo checkout, comparison, UK/US/EU/CM size guide, Leaflet address picker with manual fallback, product recommendations, customer order pages, shipment timeline and PDF demo receipts after source review.
- Fixed customer reorder to resolve each ordered variant through `storefront_resolve_variants` and use current listing/stock availability rather than a hard-coded stock allowance. Unavailable variants are skipped with a clear status message.
- Fixed return requests to require explicit customer item and quantity selection. Payload quantities are capped to the purchased quantity; no item is silently selected. Added unit and fixture E2E coverage.
- Verified: `pnpm.cmd lint` passed; `pnpm.cmd test` passed (38 tests); `pnpm.cmd build` passed (existing `model-viewer` chunk warning at 1,024.72 kB); fixture Playwright passed 36/36 across desktop Chrome and 320px mobile, including selected return items, reorder stock lookup, checkout, filters, product gallery, map, route/access checks and accessibility assertions. New order-flow test passed separately on both viewports.
- Fixture data only. Live Supabase customer RLS, real address-provider connectivity/geolocation, actual fulfilment, return processing, payment, and deployed Storage/database behavior remain unverified. No live data or schema was changed.
- Resume: use isolated fixture E2E for frontend work; complete approved backup/access-hardening and authenticated live QA prerequisites before production deployment.

**Updated:** 2026-12-07 (IST)

## Premium storefront and campaign checkpoint — 2026-12-07

- Kept SNEAKIN logo, Kinetic Minimalism styling and the academic-demo INR notice. Promoted the generic campaign to the homepage H1 and made the interactive featured-product block render only when catalogue data exists, eliminating the blank hero observed in the browser.
- Added bounded loading behavior: Supabase catalogue requests retry once; after 8 seconds a clear retry and “Browse all sneakers” fallback replaces indefinite skeletons. No fictional products or product images were introduced.
- Reused local generic promo artwork in `public/promo/`; campaign images remain promotional visuals, not product photography. Promotional CTAs map to current routes/filter params.
- Browser verification via Playwright system Chrome: desktop 1440×900 and mobile 390×844 screenshots at [desktop](screenshots/sneakin-home-desktop.png) and [mobile](screenshots/sneakin-home-mobile.png); all 3 visible campaign images loaded, no horizontal overflow, 0 axe violations on both viewports, mobile Running link navigated to `/shop?activity=running`, desktop mega-menu/search opened.
- `pnpm.cmd lint` passed; `pnpm.cmd test` passed (7 files / 37 tests); `pnpm.cmd build` passed (1.20 s) with existing 1,024.72 kB model-viewer chunk warning. Full Playwright suite was not rerun; last full run remains 14 passed / 20 failed due fixture server/project setup and two desktop assertions. Browser reports external network access denied for the catalogue service and one unresolved 404 console message, so real data-backed home sections are unverified in this environment.
- Resume: verify the configured Supabase endpoint/network in the local browser, then run fixture E2E with stable server and fix remaining gallery/filter assertions. Preserve the pending database backup/access-hardening gates.

**Updated:** 2026-12-07 (IST)

## Product media checkpoint (2026-12-07)

- `/sneaker-guide` contains 16 manufacturer identity references and is not the purchasable catalogue. Browser inspection found the local storefront still renders synthetic Supabase demo catalogue entries and SVG illustrations. No live catalogue or Storage records were changed.
- Authorized exact-product photo coverage remains 0/16; public product-page photographs were not reused because no reuse licence was established. See [PRODUCT_ASSET_SOURCES.md](PRODUCT_ASSET_SOURCES.md).
- Local admin media intake now stages previews and records source/rights notes, validates type/size/alt text, and can associate media with existing variants. It was not tested against live Storage.
- Latest local checks: lint passed; unit tests 36/36; build passed with existing large model-viewer chunk warning. Playwright is not green: 14 passed / 20 failed under a run where the fixture server terminated and browser-project setup failed; two desktop assertions also failed. See [TEST_REPORT.md](TEST_REPORT.md).
- Recommended resume: use licensed exact SKU assets and approved demo catalogue data, then run controlled catalogue/galleries/filters E2E with the fixture server kept alive. Do not change the database-security/backup status based on this checkpoint.

**Workspace:** `C:\ecommerce`, local checkpoint commit `32c042d` (`main`) with Advanced Implementation Extension (`Modules 5–19`) applied cleanly on top.

## Current status

- **Completed:** Configured the shared Codex and Antigravity documentation workflow. Start with [AGENTS.md](../AGENTS.md) and follow the [session and memory rules](DEVELOPMENT_RULES.md#3-session--memory-maintenance).
- **Active development — Complete Customer Shopping Experience (`2026-12-07`):** Verified existing discovery/search/filters/checkout/PDP/compare modules and implemented the remaining customer gaps without rebuilding working flows: inline Shopping Bag size switcher (`BagSizeChanger.jsx` + `changeBagVariant`), Wishlist inline size picker & Move to Bag (`CartWishlistPages.jsx`), Saved Address Edit & Set Default actions (`AccountPages.jsx`), Downloadable PDF 1.4 Order Receipt (`receiptPdf.js` + `CustomerOrdersPage.jsx`), Interactive Leaflet Map with draggable location marker & coordinates (`DeliveryMapModal.jsx`), plus `/checkout` and Bag badge WCAG accessibility fixes.
- **Verification (`2026-12-07`, post-final source edit):** `pnpm lint` (`0` errors), `pnpm test` (`7` files, `37/37` tests), `pnpm build` (`1.03s`), and Playwright + `axe-core` fixture E2E (`34/34` passed across `desktop-chrome` & `mobile-320` in `1.1m` with `0` WCAG violations and `0` JS errors).
- **Live Database Migrations (`schema_versions` verified `2026-12-07` via owner SQL output):** `1.0.0-phase1`, `2.0.0-phase2`, `3.0.0-phase3`, `3.0.1-access-hardening` (`phase_3_access_hardening.sql`), and `3.1.0-extensions` (`sneakin_extensions_upgrade.sql`) are all applied cleanly in Supabase. Keep the [backup and rollback runbook](../PHASE_3_BACKUP_AND_ROLLBACK.md) and read-only evidence intact.

## Next action

1. **Live Authenticated Smoke Check (`pnpm dev`):** Exercise Customer (`/`, `/shop`, `/product/:slug`, `/compare`, `/checkout` Razorpay Test Mode, `/account/orders`), Owner Admin (`/admin/catalogue` CSV export & `.glb`/`spin_360` upload), and Staff Portal (`/staff/login` -> MFA -> RBAC) against the live Supabase project.
2. **Production Prerequisites (Before Any Commercial Launch):** Genuine product photography, confirmed retailer stock/prices, live Razorpay server-side webhook verification, and live concurrency QA. See [TEST_REPORT.md](TEST_REPORT.md) for fixture demo verification.
