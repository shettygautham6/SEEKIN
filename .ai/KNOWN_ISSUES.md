# KNOWN_ISSUES.md — SEEKIN Known Bugs, Resolutions & Operational Constraints

## Catalogue media and fixture warning follow-up - 2026-12-09

- The current `/shop` viewport has many missing product photos: 4 loaded product images and 13 unavailable-image placeholders among rendered cards. This is a viewport sample only. Do not claim complete catalogue photography coverage or replace exact branded-product photos with generated/unrelated imagery; obtain authorized assets.
- Fixture Vite still reports preload/Lit development-update and occasional rAF warnings. Full fixture E2E passes 40/40 with exit 0; the warnings remain for diagnosis.


## Immersive 3D Viewer & Asset Boundaries — 2026-12-07 (IST)

- **3D & Category Cleanup Migrations Executed Live (`2026-12-08`):** Owner executed `seekin_3d_experience_upgrade.sql` and `category_mismatch_cleanup.sql` in Supabase SQL Editor. Verified live on `http://localhost:5173/`: `/product/seekin-3d-studio-demo` now adds `SKN-3DLAB-STREET-UK8` cleanly into Bag Drawer -> `/cart` -> `/checkout` (`0` SQL warnings), and `/shop?category=men-tshirts` (`14 published product(s)`) contains `0` sneaker-titled or Comet/Gully Labs T-shirt rows.
- **Branded & Expansion Media Boundaries:** `seekin-studio-sneaker-demo.glb` (`© 2021 Shopify`, `CC-BY 4.0`) is restricted strictly to the Homepage 3D Hero Tech Demo and `/product/seekin-3d-studio-demo`; it is never attached to third-party Nike/Adidas/Puma/Vans/NB/Reebok/Comet/Gully Labs products (`67` blocked_license + `4` flagged category mismatches) or the `72` expansion items (`category_products_expansion.sql`).
- **Live Admin `.glb` Storage Upload QA Pending:** Authenticated `aal2` MFA admin UI upload of a `.glb` to Supabase `product-media` Storage bucket awaits live interactive owner session (validation, `.glb` magic-byte header inspection, and RLS policies verified in code/unit tests).

## Website issue repair checkpoint - 2026-12-07

**Latest verification supersedes the E2E setup status below:** fixture Playwright is managed by `playwright.config.js`; full suite passed 40/40 across desktop/mobile. Latest commands passed lint, unit 56/56, and build. Previous 38-test connection-refused attempt is a historical failed setup, not the current status.

- Resolved locally: Vercel SPA rewrite added; search suggestions load all catalogue pages and have a retry state; generic demo shoe SVGs are no longer used for other brands; recommendations exclude explicit type/department mismatches; category filters reject explicit apparel/footwear contradictions; ordinary gallery images no longer masquerade as a 360-degree spin; unverified default care copy was removed; demo reviews, reference codes, price, offers, and stock are labeled.
- Pending deployment verification: the live Vercel build was not redeployed. Direct-route and refresh behavior must be checked on a preview after authorized deployment.
- Pending production data correction: the live `men-tshirts` category returned sneaker-titled records in the earlier audit. Local UI now filters explicit product-type contradictions, but source category/product records remain inconsistent and were not modified. Prepare read-only diagnosis and an authorized data correction proposal.
- Product media limitation: exact product photography still requires authorized SKU/colourway assets. Synthetic art is retained only for designated SEEKIN demo products; branded records without approved images show an unavailable-image state.
- E2E setup: fixed by having Playwright own the local fixture Vite server. Full result is 40/40; see `TEST_REPORT.md`.
- Build advisory: `model-viewer` is a 1,024.82 kB lazy chunk (290.40 kB gzip), above Vite's 650 kB advisory. Leave the warning visible and review safe code splitting separately.
- Browser console: 390x844 reload had no console errors and no input/select missing both `id` and `name`. Lit dev/update warnings and `rAF timed out in updateSource` remain to assess against a production preview.
- Responsive card path: the prior UI test exposed small-screen image-link click interception by overlay actions. Tests now activate the visible product-title link and pass at 320px; visually confirm whether those image overlay targets need a layout adjustment.
- Local production-preview audit identified the automatic `/favicon.ico` request as the only 404. Added the SEEKIN ribbon-S `/favicon.svg`; rebuilt preview served it with HTTP 200. Desktop and 390x844 preview showed zero console messages/errors and loaded the GLB. This does not verify the deployed Vercel build.
- Fixture dev-server output still includes `Couldn't load preload assets`, Lit dev/update, and occasional `rAF timed out in updateSource` warnings. These were not reproduced in the production preview. Final full run exited 0 with 40/40 passing in 2.1m; post-favicon root smoke passed 2/2.

## Customer workflow follow-up — 2026-12-07

- Reorder and return-selection gaps were fixed locally and covered by fixture tests. Real inventory/RPC behavior was not verified against Supabase.
- Customer order ownership RLS, cancellation/return mutation permissions, actual payment or shipping events, and address-provider/GPS behavior still require designated test accounts and a controlled environment. Fixture E2E passing does not clear those checks.
- Existing production build advisory remains: lazy `model-viewer` chunk is 1,024.72 kB. No application error or test failure was observed in this run.
- The Vite fixture server logged repeated `Couldn't load preload assets` warnings during Playwright navigation. All E2E assertions passed; the warning source and any user impact have not been isolated.

## Premium storefront checkpoint — 2026-12-07

**Historical interim status:** The E2E and console notes in this section predate the managed fixture-server rerun documented at the top of this file and in `TEST_REPORT.md`.

- **Catalogue connectivity in browser environment:** The campaign artwork and layout load locally, but external Supabase requests return `ERR_NETWORK_ACCESS_DENIED`. The homepage now presents an explicit retry/browse fallback after a bounded wait. Dynamic brands, product cards, bestseller/new-arrival content and search suggestions were not verifiable here.
- **Browser console:** One generic 404 message remained during the Playwright browser run; local promotional images all loaded, and the failed-request event only identified blocked external requests plus an expected desktop hero-image abort on viewport change. The 404 source is not identified yet.
- **At that checkpoint, full E2E was unverified:** The later final fixture suite passed 40/40. Keep this historical result for context only; use the current result above.
- **Product asset separation:** Bundled generic campaign artwork is not catalogue photography. Exact-SKU licensed image coverage remains 0/16.


**Last Updated:** 2026-12-06T16:45:00+05:30  
**Historical Ledger:** Earlier Phase 1–2 tracker IDs `ISS-001`–`ISS-012` are preserved in [`.ai/BUGS_AND_ISSUES.md`](BUGS_AND_ISSUES.md).

---

## 2026-12-07 Catalogue and verification updates

This is an earlier product-media checkpoint. Its 14/20 result was superseded by the final 40/40 fixture run documented above.

- **Exact-product photography remains blocked:** 0/16 cited product references has an authorized image in the repository. Public manufacturer pages identify products but did not provide a reuse licence. Synthetic SVGs remain demo art and must not be mapped to branded SKUs.
- **Historical E2E result:** 14 passed / 20 failed before fixture server management and selector corrections. Current result: 40/40 passed on desktop and mobile.
- **Admin Storage integration unverified:** local staging, file validation, variant association and rights/source metadata are implemented, but a real authorized upload was not performed. Existing Storage RLS remains the enforcement layer.

## 1. Open Blockers & Unresolved Items

**P0 catalogue media:** Manufacturer references establish product identity only. Photos reviewed on Commons did not establish the exact requested style identifiers. No manufacturer photography was copied. Product replacement is blocked on licensed exact-SKU photography plus approved stock and prices. Existing synthetic assets remain demo-labelled.

**P0 catalogue scaling:** Multi-select uses the existing read RPCs and only loads variant details when a matching variant or category is needed. Details are cached and fetched with at most six concurrent requests. A larger production catalogue should use a reviewed batching or server-side faceting RPC. Live performance and data coverage were not measured.

**SNEAKIN B2C release:** UI restrictions do not change the legacy wholesale and marketplace database contracts. Production requires reviewed server-side enforcement, a verified backup/restore, access hardening, approved catalogue photography and stock, and authenticated/staging tests. The B2C submission uses demonstration catalogue transactions and separate factual manufacturer references.

**Phase 3 access hardening:** [`phase_3_access_hardening.sql`](../phase_3_access_hardening.sql) restricts direct stock balance and movement reads to MFA-verified owners, preserving the location-scoped and cost-redacted staff RPC path. It also narrows payment proof and metadata reads and checks the exact finance RPC guards. The legacy policy gaps were identified in source. Live application and authenticated verification remain pending.

| ID | Area | Severity | Description & Impact | Current Workaround / Resolution Path |
|---|---|---|---|---|
| **ISS-013** | Phase 3 access hardening | **High** | Phase 3 is deployed. Both finance RPCs allow anonymous EXECUTE despite owner-only business guards. Legacy direct inventory reads and broad proof SELECT policies are still deployed. | Await approval for `phase_3_access_hardening.sql` only. Verify effective ACLs and authenticated behavior after installation. |
| **ISS-014** | Wholesale & Pan-India SQL | **Verified deployed** | Owner reported all latest wholesale markers true, cart limit 500, and zero saved-address cleanup matches. | Existing deployed checkout functions satisfy this verification gate. |
| **ISS-015** | Storefront Order Support | **Pending SQL review** | Local order detail now prefills the general support form. The RPC's optional structured order ID needs an ownership guard. | Review `storefront_support_order_guard.sql` and verify with isolated accounts before enabling structured order links. |
| **ISS-016** | Post-Edit E2E Re-Run | **Low** | `pnpm test:e2e` passed (`12/12`) prior to the 2-line `low_stock_threshold` fix in `StaffInventoryPages.jsx`; `pnpm lint`, `pnpm test` (`25/25`), and `pnpm build` ran cleanly after that edit. | Re-run `pnpm test:e2e` with dev server active on `http://localhost:5173`. |
| **ISS-017** | Missing Original Ref Assets | **Info** | `ref/Nike Zoom Shoe Design.jpeg`, `ref/QrCode.jpeg`, `MASTER_DEVELOPMENT_PROMPT.md`, and `PHASE_1_*` / `PHASE_2_*` prompt files are absent from the workspace. | Public storefront keeps `VITE_LIVE_MANUAL_UPI=false` (demo simulated mode); design tokens rely cleanly on `ref/DESIGN.md` & `ref/PROJECT_OVERVIEW.md` (`ADR-004`, `ADR-008`). |
| **ISS-018** | Environment / PowerShell / Git | **Info** | `git` (`2.56.1`) is installed at `"C:\Program Files\Git\cmd\git.exe"` rather than always on default shell `PATH`; initial remote `git push` awaits interactive GitHub auth; `vite` dev server binds IPv6 `[::1]:5173` (`127.0.0.1` fails, use `localhost`). | Invoke `"C:\Program Files\Git\cmd\git.exe"` explicitly when needed, use `http://localhost:5173`, and complete GitHub Credential Manager auth in an interactive terminal. |

---

## 2. Resolved Critical/High Defects & Root Causes (Reference for Next Agent)

- **RLS `FOR ALL` Delete Risk (`SEC-01`):** `database_setup.sql` granted `DELETE` on `ALL TABLES` to `authenticated` and used `FOR ALL ... USING (app_has_permission('...:read'))`, allowing read-only staff to delete rows. **Fixed in `phase_3_staff_panel_upgrade.sql`:** dropped all `*_admin_all` policies and replaced with separated `SELECT` / `INSERT` / `UPDATE` / `DELETE` policies.
- **`profiles` Self-Reactivation (`SEC-02`):** `profiles_self_update` allowed updating `is_active`. **Fixed:** `protect_profile_privileged_columns` trigger + column-level `GRANT UPDATE (full_name, phone, avatar_url, preferred_theme, preferred_locale)`.
- **Financial Permission Leak (`SEC-03`):** `admin_record_refund` & `admin_verify_manual_payment` checked `orders:write` (held by `staff_orders`). **Fixed:** moved strictly to `finance:refund` & `finance:verify_payment` (Owner-only), plus unpaid-order processing/dispatch block.
- **Phase 3 Schema Drift Errors (`42703` / `CHECK`):** Fixed `profiles.avatar_url` missing column, `roles.is_active` missing column, `reorder_threshold` -> `low_stock_threshold`, `customers.is_blocked` -> `customers.status`, `purchases.expected_at` -> `purchases.notes`, `inventory_movements.movement_type` -> `'adjustment'`, and expanded `notifications.category` `CHECK`.
- **Checkout Initialization & Quote Bugs (`ISS-010`, `ISS-011`, `ISS-012`):** Fixed TDZ `quote` ordering in `CheckoutPage.jsx`, unassigned `v_promo` SQLSTATE `55000` in `storefront_quote_checkout`, unconfirmed settings gate, and `place_of_supply_state` NULL on pan-India PINs.
- **Ledger Immutability (`ISS-004`):** `inventory_movements` and `audit_logs` enforce `BEFORE UPDATE OR DELETE` immutability triggers — never attempt direct deletes/updates on ledger/audit history.
