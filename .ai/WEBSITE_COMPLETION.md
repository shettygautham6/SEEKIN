# Website completion audit and homepage discovery

## Autonomous implementation checkpoint

- Homepage now uses a cinematic featured catalogue component and a shorter browse path. The standalone Aero Drift HTML was not found in the workspace. The implementation follows the supplied interaction description and SEEKIN's Kinetic Minimalism motifs.
- Featured products use existing home and detail RPC data, cart and wishlist state, and public shipping settings. Motion uses scoped CSS; horizontal swipes and horizontal wheel input switch products without intercepting vertical scroll. The browse anchor exits the feature.
- Product detail prioritizes matching colour photography and shared image fallbacks now cover cards, product detail, header search, wishlist, and cart. The demo cut-outs are transparent derivatives of checked-in synthetic SVGs.
- Local manifest covers 100 numbered seed products and 600 generated variant SKU patterns. The 100 product-level assignments reuse 25 illustrations, with up to seven products sharing one asset. All 25 images and eight campaign illustrations exist locally. Five new transparent shoe derivatives were generated and XML-parsed. The seed does not assign separate variant views. Live media URLs, uploaded photography, genuine brand rights, and the two baseline demo products with no matching seed-pattern assignment are outside this count.
- Customer order details link to the existing Help form with an order reference as text. The form now reads the signed-in session from AuthContext. A separately reviewed SQL proposal adds order ownership validation to the existing ticket RPC. The client does not depend on that migration for the text shortcut.
- Admin Settings can edit or order existing banners, toggle banner visibility, and edit the existing published information and policy sections. Admin direct links now check the same permission as the module navigation. The dashboard ranks bestselling SKUs by revenue and links permitted operators to the existing queues. Staff receiving requires an explicit destination and is withheld from location-scoped staff until the server-side receipt path can enforce that scope.

Local preview with the normal configuration uses `pnpm dev`. The isolated browser suite uses two PowerShell terminals:

```powershell
$env:VITE_SUPABASE_URL = 'https://seekin-test.invalid'
$env:VITE_SUPABASE_PUBLISHABLE_KEY = 'local-fixture-key'
$env:VITE_LIVE_MANUAL_UPI = 'false'
pnpm.cmd dev --host localhost --port 5174 --strictPort
```

```powershell
$env:SEEKIN_E2E_FIXTURES = '1'
pnpm.cmd test:e2e --workers 2
```

The .invalid host is intercepted by Playwright. Fixture tests do not establish live permissions, signed-in Supabase behavior, actual inventory or payment readiness.

### Files changed in this implementation

- Featured presentation: `src/features/storefront/home/{HomePage.jsx,FeaturedProduct.jsx,featured-product.css}`.
- Storefront and account: `src/app/StorefrontLayout.jsx`, `src/components/storefront/{CatalogueImage.jsx,CartDrawer.jsx,ProductCard.jsx}`, `src/features/storefront/cart/CartWishlistPages.jsx`, `src/features/storefront/content/ContentPages.jsx`, `src/features/storefront/orders/CustomerOrdersPage.jsx`, `src/features/storefront/product/ProductDetailPage.jsx`, and `src/lib/storefrontHelpers.js`.
- Operations: `src/app/AdminLayout.jsx`, `src/features/admin/dashboard/DashboardPage.jsx`, `src/features/admin/settings/SettingsPage.jsx`, and `src/features/staff/inventory/StaffInventoryPages.jsx`.
- Assets and SQL: `public/demo-assets/manifest.json`, five `public/demo-assets/cutout-sneakers-*.svg` derivatives, and pending `storefront_support_order_guard.sql`.
- Tests: `playwright.config.js`, `tests/e2e/{account-access.spec.js,catalogue-fixture.js,featured-product.spec.js,storefront.spec.js}`, and `tests/unit/storefront.test.js`.
- Memory: `.ai/{WEBSITE_COMPLETION.md,CURRENT_STATE.md,TASKS.md,TESTING.md,KNOWN_ISSUES.md}` and ECC handoff.

Source audit for the React storefront, Admin, and Staff workspaces. Route coverage is broad. Complete business workflows still need controlled authenticated QA. This plan preserves the existing Supabase architecture, checkout contracts and access-hardening gate.

| Area | Existing | Next improvement |
|---|---|---|
| Homepage | Data-driven hero and campaigns, departments, new arrivals, bestsellers, offers, brands, trust and content cards | Keep one campaign, expose product breadth early, reduce competing sections, provide resilient recovery when the home RPC fails. Replace developer-facing copy. |
| Navigation and discovery | Desktop and mobile navigation, debounced suggestions, URL-backed search, category, collection, activity and brand filters | Clarify mobile hierarchy and wholesale entry. Verify keyboard suggestion selection, focus return, filters with zero results, and restoration on back navigation. |
| Product listing, detail and media | Cards, facets, sort, gallery and zoom, variant selection and availability, size guide, delivery PIN, reviews | Audit actual SKU photography, establish clear image loading and fallback, connect gallery selection to exact variants where assets exist, and verify purchase states on narrow screens. |
| Cart, wishlist and checkout | Drawer, full cart, wishlist, guest/account checkout, addresses, PIN/map, COD and demo UPI, separate wholesale checkout | Improve recovery for stock, quote and network errors. Test guest-to-account merge and checkout regressions. Preserve authoritative server totals and wholesale minimum. |
| Customer account, tracking and support | Profile, saved addresses, order history, guest tracking, cancellation, returns, demo invoice, signed-in help form | Add order-to-help context after server ownership validation. Customer ticket history and replies need a separate contract and UI review. |
| Wholesale | Discovery and distinct wholesale checkout | Clarify eligibility, bulk minimum, tier pricing and GST up front. A buyer dashboard or quote workflow needs a business decision. |
| Admin | Dashboard, catalogue/taxonomy/media/CSV, stock/suppliers/POs, pricing/promotions, orders/payment queue, customers/reviews, marketplace, settings, staff | Improve exception queues and reporting. Existing banner UI adds and lists entries. Extend it with preview, edit, ordering and visibility using existing fields where permission and contract checks allow. No dedicated homepage-section editor was found. |
| Staff | Permission-filtered dashboard, catalogue, inventory, orders/packing, shipments/returns, customers, support, tasks, reports, activity, notifications and security | Test lifecycle and role boundaries locally. Receiving currently sends all remaining quantities to the first listed location using a legacy RPC. Review partial receipt UX, location selection and server permission alignment together. |

## Backend dependencies to retain

- The support-ticket creation RPC accepts an optional order ID without an explicit customer ownership check in its body. An order-linked submission needs a separate SQL review. A local shortcut can preserve the existing general enquiry flow and prefill a textual order reference.
- Staff receiving UI checks `inventory:receive`. Its legacy receipt RPC checks `inventory:write` and does not apply Phase 3 staff location enforcement in that function. Reconcile the contract before scoped staff rollout. Keep role restrictions intact.
- Access hardening remains pending before production. Preserve prior backup, rollback and verification artifacts and keep owner-only payment verification and refunds.

## Staff role matrix

Page scope and actions below describe the target operating model. Existing templates are in [Phase 3 role specification](../PHASE_3_ROLE_PERMISSION_MATRIX.md), with migration grants and legacy carryover requiring effective-permission review. C = create, R = read, U = update, D = delete.

| Role | Status and pages | C/R/U/D and approvals | Scope and sensitive access |
|---|---|---|---|
| Owner | Existing, Admin and Staff | Authorized management and approvals. Hard deletion only where supported. Payment verification and refunds reserved to owner. | All locations, cost and financial access. Last-owner protections. |
| Store Manager | Existing `staff_manager`, operational dashboard, team, orders, inventory and support | R and delegated C/U, assignments and configured operational approvals. No general D or payment approvals. | Assigned locations when enabled. Cost and sensitive exports require explicit justification and review. |
| Inventory Manager | Existing `staff_inventory`, stock and receiving | R balances, C/U approved receipts, adjustments and transfers. No ledger deletion or financial approvals. | Assigned locations, cost hidden by default. |
| Order Manager | Existing `staff_orders`, orders, packing, shipments and returns | R orders, C/U permitted fulfilment and inspection. No D, payment approval or refund. | Operational assignment and location limits must be verified per workflow. Minimal contact access. |
| Customer Support | Existing `staff_support`, customers, tickets and order context | R case context, C/U responses and internal notes, permitted resolution. No D or finance approvals. | Contact visibility only where required. No cost or finance access. |
| Catalogue Manager | Proposed custom role when a dedicated editor exists | C drafts, R catalogue, U content and media. Publish/archive only if delegated. No hard D. | No cost, finance or customer access by default. |
| Marketing Staff | Defer until a campaign workflow exists | Draft campaign C/R/U. Keep publish and promotion authority with owner until scoped controls are verified. | No PII, cost or finance. |
| Packing Staff | Proposed custom role when fulfilment is split | R assigned packing work and U packing checks. No shipment, cancellation, D, or approvals by default. | Assigned warehouse and minimal packing details. |
| Wholesale Manager | Defer until a wholesale queue and access boundary exists | R wholesale orders, U permitted operational actions. Owner retains commercial approvals. | Wholesale records only. No general customer directory, cost or finance by default. |
| Accountant | Defer until a dedicated read-only reporting surface exists | R approved reconciled reports and controlled exports. No C/U/D or verification/refund approvals. | Sensitive summaries by explicit grant. No proof objects by default. |

All privileged workspaces require MFA, active status, suspension enforcement and attributable activity logs. Navigation is not authorization. Reuse role permissions and explicit overrides, test actual RPC and RLS decisions, and reserve owner-only capabilities.

## Catalogue image pilot

The local demo set has 33 SVG assets. Audit real product media by SKU and colorway once an approved catalogue export or asset sheet is available. Track missing views, duplicates, inaccurate colors, source rights, and description quality. Pilot a representative group of footwear, apparel and accessories before scaling.

Use owner photography or supplier-authorized assets. Standardize neutral backgrounds, lighting, scale and framing. Capture footwear lateral, medial, front, heel, outsole and detail views. For apparel show front, back, fabric detail and fit where licensed. Keep lifestyle and category crops distinct from the SKU gallery and confirm rights for brand marks. Use existing `product-media` Storage and `product_media.variant_id` relationships. Retain originals, derive appropriately sized WebP/AVIF renditions where supported, and use responsive widths, explicit dimensions, lazy loading below the fold, and one prioritized hero image. Write descriptive alt text by view, such as “Black running shoe, lateral view.” Treat decorative crops with empty alt text where an adjacent label describes the link. The current uploader derives alt text from filenames and attaches at product level.

## Homepage discovery

Start with section selection. The recommended direction is one still hero with approved photography and a primary shop action, clear paths to footwear, apparel and accessories, then one product grid. Review campaigns, brands, policy links and editorial content individually. Add a collection feature only when approved content and assets exist. Move technical checkout explanations into the relevant help or checkout states while retaining clear demo payment disclosure.

## Implementation sequence

1. Homepage direction and storefront shell. Design approval, compact hierarchy, mobile interactions, resilient states. Estimate 2–4 developer days.
2. Discovery and product media. Search/filter/card/PDP polish and a representative asset pilot. Estimate 4–7 days plus asset acquisition.
3. Cart, checkout, account and support. Offline fixture coverage, authenticated QA plan, general support shortcut, and approved order association later. Estimate 4–7 days.
4. Admin content and operations. Banner workflow, taxonomy/media tools, dashboard exceptions, settings and exports. Estimate 5–8 days.
5. Staff and end-to-end readiness. Existing-role smoke tests, receiving fixes under scope review and test-account authorization matrix. Estimate 4–7 days, excluding approval and production rollout.

Homepage, navigation, accessibility, image rendering, customer-facing copy, error states, and much of the regression suite can be completed without SQL. Exact order-ticket authorization, receiving scope contracts, and any new permission or content lifecycle feature that the current schema cannot support need separately reviewed SQL. Asset upload and production records are separately gated.
