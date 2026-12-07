# PROJECT_CONTEXT.md — SEEKIN

**Last updated:** 2026-12-05T12:52:00+05:30  
**Current Mandate:** SEEKIN — Phase 3 Staff Panel & Management System (`ADR-009`, extending Phase 1 Admin + Phase 2 Customer Storefront).

## 1. Verified Reference Inventory (`ref/` — Read-Only)
| Path | Size / Dimensions | Version | Coverage & Notes |
|---|---|---|---|
| `ref/DESIGN.md` | 25,824 bytes, 186 lines | v1.0 | Read in full. Visual baseline: Kinetic Minimalism tokens, Inter + Barlow Condensed, 4 px scale, WCAG 2.2 AA, light/dark semantic contrast. |
| `ref/PROJECT_OVERVIEW.md` | 28,549 bytes, 243 lines | v1.0 (3 Dec 2026) | Read in full. Business scope: SEEKIN ("Best or Nothing"), MCA project, hybrid B2C/D2C/B2B, INR, local delivery, 50–200 products, taxonomy, 8+1 brands, 7-day returns, GST planning. |
| `ref/Dynamic Sneaker Logo Banner.png` | 1,634,476 bytes, 1774 × 887 px | Undated PNG | Visually inspected. Ribbon-`S` sneaker emblem, bold italic `SEEKIN` wordmark with crimson `N`, "BEST OR NOTHING" tagline. |
| `ref/QrCode.jpeg` (`QrCode(1).jpeg`) | Expected JPEG | Prompt §6A | **Missing from `ref/` & workspace.** Requested from owner; kept out of `public/`/`dist/` until separate live activation gate. |
| `ref/Nike Zoom Shoe Design.jpeg` | Expected 736 × 552 px | N/A | **Missing from `ref/`.** Relying on `ref/DESIGN.md` specifications. |
| `MASTER_DEVELOPMENT_PROMPT.md` / `PHASE_1_ADMIN_DATABASE_PROMPT.md` | Referenced in v2.0 §2 | N/A | **Missing from workspace.** Relying on Phase 2 v2.0 prompt + `ref/` + `database_setup.sql`. |

## 2. Phase 1 & Phase 2 Scope Boundaries (`ADR-005`, `ADR-008`)
- **In Scope (Phase 1 Preserved under `/admin/*` + Phase 2 Customer Storefront):**
  - Consolidated PostgreSQL/Supabase schema (`database_setup.sql` + additive `database_phase2_storefront.sql`), RLS, Storage (`product-media`, `private-documents`), and Admin Modules A–H (`/admin/*`).
  - Public & authenticated **SEEKIN Customer Storefront** (`C1`–`C8`): Homepage, navigation, EN/HI/KN localization, light/dark contrast, multi-facet catalogue/search, PDP (`3/6/3` desktop + sticky mobile bar + PIN checker), persistent Cart & Wishlist + login merge, Customer Auth & Addresses, server-authoritative Quote/Tax/Shipping/Coupon Checkout, guest order lookup (`guest_access_token_hash`), Order tracking / DEMO invoices / self-cancel / 7-day returns / moderated reviews.
  - **Manual Razorpay Payment (§6A Scope Amendment):** COD (PIN-serviceable) + manual UPI (`demo_simulated` non-payable placeholder by default; pending-verification submissions + owner-scoped private proof uploads + Admin Pending Verification Queue + `reconciliation_records` + revenue isolation). Live QR/`razorpay.me` link strictly disabled unless separately approved.
- **Explicitly Out of Scope for Phase 2:**
  - Separate staff portal UI, separate seller portal UI, live Razorpay API keys/webhooks/auto-settlement, live card collection, live Shiprocket/courier APIs, live email/WhatsApp sending, production deployment, 3D/AR try-on, loyalty/gift cards, AI assistant (retained in backlog).

## 3. Actors & Access Boundaries (Database & Phase 2)
- **Owner / Staff (`/admin/*`):** `owner` and `staff_*` roles with TOTP MFA (`aal2`) required for privileged mutations and manual UPI verification; protected against customer/anon access.
- **Seller (`seller`):** Isolated tenant data; owner moderation only in Phase 2.
- **Customer / B2B / Guest (Storefront):** Self-registration grants `'customer'` role only; B2B tiers strictly gated on `business_accounts.verification_status = 'approved'`; guest access scoped by high-entropy SHA-256 `guest_access_token_hash`; `variants.cost_paise` and `inventory_balances.avg_cost_paise` inaccessible to `anon` and `customer`.
