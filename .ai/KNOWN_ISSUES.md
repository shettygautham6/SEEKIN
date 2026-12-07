# KNOWN_ISSUES.md — SEEKIN Known Bugs, Resolutions & Operational Constraints

## Customer workflow follow-up — 2026-12-07

- Reorder and return-selection gaps were fixed locally and covered by fixture tests. Real inventory/RPC behavior was not verified against Supabase.
- Customer order ownership RLS, cancellation/return mutation permissions, actual payment or shipping events, and address-provider/GPS behavior still require designated test accounts and a controlled environment. Fixture E2E passing does not clear those checks.
- Existing production build advisory remains: lazy `model-viewer` chunk is 1,024.72 kB. No application error or test failure was observed in this run.
- The Vite fixture server logged repeated `Couldn't load preload assets` warnings during Playwright navigation. All E2E assertions passed; the warning source and any user impact have not been isolated.

## Premium storefront checkpoint — 2026-12-07

- **Catalogue connectivity in browser environment:** The campaign artwork and layout load locally, but external Supabase requests return `ERR_NETWORK_ACCESS_DENIED`. The homepage now presents an explicit retry/browse fallback after a bounded wait. Dynamic brands, product cards, bestseller/new-arrival content and search suggestions were not verifiable here.
- **Browser console:** One generic 404 message remained during the Playwright browser run; local promotional images all loaded, and the failed-request event only identified blocked external requests plus an expected desktop hero-image abort on viewport change. The 404 source is not identified yet.
- **Full E2E remains unverified/failed:** No full suite run in this design checkpoint. The prior full run reported 14 passed / 20 failed because the fixture server stopped and desktop gallery/filter assertions failed. Do not treat historical 34/34 status text elsewhere as current evidence.
- **Product asset separation:** Bundled generic campaign artwork is not catalogue photography. Exact-SKU licensed image coverage remains 0/16.


**Last Updated:** 2026-12-06T16:45:00+05:30  
**Historical Ledger:** Earlier Phase 1–2 tracker IDs `ISS-001`–`ISS-012` are preserved in [`.ai/BUGS_AND_ISSUES.md`](BUGS_AND_ISSUES.md).

---

## 2026-12-07 Catalogue and verification updates

- **Exact-product photography remains blocked:** 0/16 cited product references has an authorized image in the repository. Public manufacturer pages identify products but did not provide a reuse licence. Synthetic SVGs remain demo art and must not be mapped to branded SKUs.
- **E2E verification is not green:** latest run ended 14 passed / 20 failed. The fixture Vite server stopped during the run, causing connection-refused errors; the mobile project also produced setup failures. Desktop gallery image expectation and size-filter count expectation failed independently. Rerun after stabilizing the fixture server and correcting fixture selectors/count assumptions.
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
