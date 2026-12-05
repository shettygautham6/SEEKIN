# PROJECT_OVERVIEW.md — SEEKIN

**Tagline:** Best or Nothing  
**Version:** 1.0 | Requirements baseline | 3 December 2026  
**Purpose:** MCA academic project  
**Companion document:** DESIGN.md — Kinetic Minimalism  
**Target timeline:** 1–2 months

## 1. Executive summary

SEEKIN is a proposed hybrid footwear, apparel and accessories e-commerce platform for customers across price ranges. It combines multi-brand retail, own-brand direct sales, independent seller participation and business-to-business purchasing. Its differentiator is a premium product-first shopping experience with interactive product exploration and AI-assisted discovery. The initial catalogue target is 50–200 products, with local city or district delivery and INR pricing. The academic demonstration is the immediate objective; commercial operation is a separate readiness milestone.

### Requirement conventions
- **Confirmed:** explicitly selected in the questionnaire; describes desired scope, not completed functionality.
- **Recommended:** proposed clarification, safeguard or prioritisation, not an approved business decision.
- **Undecided:** requires owner confirmation or external eligibility checks.
- P0 = essential demonstration; P1 = professional enhancement; P2 = advanced prototype; P3 = later expansion. Priorities are recommendations, not removal of confirmed requirements.

## 2. Brand identity and objectives

**Confirmed:** Name `seekin` (presented as SEEKIN for display), tagline `best or nothing` (displayed as Best or Nothing), MCA project, mixed budget/mid-range/premium positioning. Serve diverse customers rather than exclusively luxury buyers.

**Recommended:** Create an original wordmark, photography direction and brand voice: confident, energetic, informative and inclusive. Verify name, domain and tagline availability before commercial use; the tagline may conflict with existing brand slogans. Do not imply affiliation with listed manufacturers. Objectives: easy product discovery, accurate variant selection, trustworthy checkout, efficient administration and a demonstrable AI-assisted shopping journey.

## 3. Business model and selling approach

**Confirmed:** Hybrid store; B2C, D2C and B2B; website, Instagram/social media and WhatsApp orders; hybrid inventory. Fixed retail prices, discounts, coupons, flash sales, bundles, wholesale pricing, loyalty rewards, seasonal offers and referral discounts.

**Recommended interpretation:** Hybrid means three catalogue ownership modes: retailer-owned multi-brand stock, SEEKIN-owned products, and approved independent seller listings. This interpretation is consistent with selected seller features but own-brand manufacturing and seller fulfilment are not yet decided. B2B is a separate customer/pricing mode, with business verification, minimum quantities and quantity tiers where approved. Retail and wholesale orders share the catalogue but use eligible price rules. Social and WhatsApp orders should be recorded centrally to prevent duplicate stock allocation; no physical storefront is assumed. Store pickup requires a confirmed pickup location.

Potential revenue: retail margin, own-brand margin, wholesale margin and marketplace commissions. Commission rate, payout timing, supplier contracts, cost allocation, discount funding and actual revenue targets remain undecided. Never represent hypothetical revenue as actual sales.

## 4. Customers and operating region

**Confirmed:** Men, women, kids, students, working professionals, athletes, fitness enthusiasts, sneaker enthusiasts, general public and premium shoppers; all age groups. Local city/district service, INR, English, Hindi, Kannada and additional regional languages.

**Undecided:** Business address, exact serviceable PIN codes, price range, additional languages and customer age policy. Do not infer a city from the user's location.

**Recommended:** English-first demonstration, with Hindi and Kannada localisation for navigation, product information, checkout and policies. Provide language fallback and suitable script fonts; avoid translating brand names. Children are a product audience, not necessarily independent account holders; require appropriate adult purchasing and consent rules for commercial operation.

## 5. Product taxonomy and brands

**Confirmed:** Sneakers, shoes, sandals, T-shirts and accessories. Main categories Men, Women, Kids, Accessories. Subcategories Running, Walking, Lifestyle, Training, Basketball and Dailywear. Brands Nike, Adidas, Puma, Comet, Gully Labs, New Balance, Vans and Reebok.

**Recommended taxonomy:**

| Department | Product types | Activity / use filters |
|---|---|---|
| Men | Sneakers, shoes, sandals, T-shirts | Running, walking, lifestyle, training, basketball, dailywear |
| Women | Sneakers, shoes, sandals, T-shirts | Running, walking, lifestyle, training, basketball, dailywear |
| Kids | Sneakers, shoes, sandals, T-shirts | Applicable activities and dailywear |
| Accessories | Proposed socks, laces, shoe care, bags | Product type and compatible use |

Product type, department, activity and brand are distinct attributes; allow unisex products and multiple applicable activities without duplicating stock. Not every activity applies to every product. Accessory examples are proposals, not confirmed inventory. Use only authentic, authorised merchandise and licensed brand assets for commercial operation. Academic sample listings must be identified as demonstration data.

## 6. Catalogue and inventory

**Confirmed:** 50–200 products; size, colour, material, brand, gender, style, multiple images, videos, size chart, specifications, variant-specific stock and pricing. Sourcing undecided; hybrid inventory.

**Recommended:** Count 50–200 parent products separately from sellable variants. Each listing includes title, description, category, brand, seller/owner, product status, media, specifications and tax classification. Each sellable variant has a unique SKU, size/colour combination, price, available quantity, reserved quantity and stock source. Support footwear size systems and brand-specific charts; apparel sizes and accessory variants may differ. Show unavailable combinations and prevent overselling. Reserve stock during checkout for a limited period, release on expiry/failure and reconcile cancellation/returns. Returned items require inspection before restocking. Keep stock movement history and low-stock thresholds. Supplier and seller stock updates must be distinguishable from own stock. Barcode support is optional, not confirmed.

## 7. Pages and sitemap

**Recommended page structure:**
- Public: home, department pages, activity collections, brand pages, search/results, product listing, product detail, lookbooks, offers, about, contact, FAQ/help, shipping, returns, privacy and terms.
- Shopping: wishlist, cart, guest/account checkout, payment result, order confirmation, tracking, return/exchange request, gift card and loyalty views.
- Account: login/register, profile, saved addresses, order history/details, invoice downloads, alerts and preferences.
- Business: wholesale enquiry/registration, eligible wholesale catalogue and order workflow.
- Seller: registration, verification, dashboard, listings, orders, commissions, disputes and performance.
- Admin: dashboard, catalogue, inventory, orders, finance, customers, sellers, marketing, content, analytics, settings and audit history.

## 8. Customer features and workflows

All features below are **confirmed desired scope**; priorities are recommended.

| Feature group | Requirements | Priority |
|---|---|---|
| Identity | Registration/login, guest checkout, Google sign-in, mobile OTP login | P0 basic/guest; P1 external sign-in/OTP |
| Discovery | Search, category navigation, advanced filters, sorting, smart suggestions | P0 basic; P1 advanced |
| Product selection | Size/colour selection, size charts, reviews/ratings, product comparison | P0 variants; P1 reviews/comparison |
| Purchase | Wishlist, cart, buy now, saved addresses | P0 cart/buy now; P1 wishlist/addresses |
| After purchase | Order history, tracking, cancellation, return/exchange requests, invoice download | P0 core order history; P1 remaining workflows |
| Communications | Email and WhatsApp notifications, customer support | P1; simulated where provider unavailable |
| Support | FAQ/help centre, phone, WhatsApp, email, contact form, live chat, AI chatbot | P0 FAQ/contact; P1 channels; P2 chat/AI |
| Personalisation | AI recommendations, personalised size recommendations, recently viewed products | P1 recently viewed; P2 AI/size |
| Immersive shopping | Interactive hotspots, 360° view, 3D viewer, virtual shoe try-on, shoppable lookbooks | P1 hotspots; P2 remaining |
| Retention | Back-in-stock alerts, price-drop alerts, loyalty points, gift cards, referral programme | P1 alerts; P2 rewards |
| Delivery | PIN code checker | P0 basic serviceability |
| Assistance | AI shopping assistant | P2 |

Recommended customer flow: browse/search → product detail → select valid variant → verify delivery → cart or buy now → address and payment → confirmation → tracking → eligible cancellation/return. Guest checkout must not force registration; guest order access requires secure verification. Show total cost before payment and preserve selections on recoverable errors. Reviews should identify verified purchases where possible and support moderation.

## 9. Admin dashboard

**Confirmed:** All following capabilities are requested.

| Module | Required capabilities |
|---|---|
| Overview | Sales statistics, key operational alerts |
| Catalogue | Product, category, brand and variant management; bulk product upload |
| Inventory | Stock management, low-stock alerts, supplier management, purchase records |
| Orders | Order management, payments/refunds, returns/exchanges |
| Customers | Customer management, review moderation |
| Marketing | Coupons/offers, homepage banners, content management, SEO management |
| Finance | Sales/revenue reports, GST/tax reports, invoices, profit/expense reports |
| Governance | CSV/Excel export, activity/audit logs, website settings |

**Recommended:** Validate bulk imports before committing; preview errors and duplicates. Require confirmation for destructive actions. Record actor, time, reason and before/after values for sensitive changes. Do not allow edits to historical paid order totals without an auditable adjustment. Admin dashboard should prioritise actionable tasks over decorative metrics.

## 10. Staff and permissions

**Confirmed:** One administrator (owner/super admin); separate staff login desired. No other staff roles or HR features selected.

**Recommended:** Use a private administrative sign-in separate from customer login. Initially provision only the owner. Make permissions extensible for future product, inventory, order and support staff without implementing payroll or attendance. Seller accounts are separate from owner/staff accounts and restricted to their own records. Enforce authorisation on every privileged operation, not just by hiding UI. Admin 2FA and recovery are required. Staff invitations and delegated permissions are future-ready recommendations.

## 11. Seller marketplace

**Confirmed:** Seller registration, verification, dashboard, product approval, commission management, performance reports and dispute management.

**Recommended:** Seller lifecycle: application → pending review → approved/rejected → active/suspended. Listing lifecycle: draft → submitted → approved/rejected → published. Sellers manage only authorised listings and their own orders; owner can moderate and suspend. Record commission basis, discounts, refunds and seller liabilities per order line. Multi-seller carts may create separate fulfilment groups while presenting a single customer order. Define who issues invoices and handles returns before commercial launch.

**Undecided:** Seller payouts were not selected; settlement/reconciliation is necessary for real marketplace operation but can be a simulated ledger for academic scope. Seller KYC requirements, commission rates, settlement schedule, shipping responsibilities and dispute escalation are pending. No real seller onboarding or money movement is assumed.

## 12. Payments and transactions

**Confirmed:** Razorpay preferred; UPI, credit/debit cards, net banking, COD, wallets, EMI and bank transfer.

**Recommended:** Use Razorpay test mode for the academic demonstration. Gateway methods depend on account eligibility and provider availability; do not promise every method is enabled. COD is an offline payment workflow, not a successful online payment. Bank transfer requires separate reconciliation if not supported by the chosen gateway. EMI is conditional on eligible orders/customers. Store gateway references and transaction status, not raw card details or OTPs. Verify payment outcomes through trusted server-side confirmation; handle duplicate events, failed payments, retries, partial/full refunds and reconciliation. Keep order, payment and fulfilment statuses separate. No live payments without merchant onboarding and security review.

## 13. Shipping and logistics

**Confirmed:** Shiprocket, Delhivery, Blue Dart, DTDC, India Post, local delivery service, own delivery team and store pickup are desired options. Fixed shipping charge. PIN code availability, delivery estimate, tracking, shipping labels, notifications, multiple addresses, reverse pickup and COD serviceability.

**Recommended:** Start with a configurable local serviceability table and one simulated or supported aggregator integration (Shiprocket preferred for evaluation). Add direct courier adapters only if necessary; selected couriers are candidates, not confirmed integrations. Store shipping fee, serviceability and delivery estimate at order time. Support shipment groups, tracking number, carrier, label, dispatch and delivery events. Manual fulfilment fallback for local/own delivery. Store pickup only when a pickup point is defined. Fixed fee amount, per-order versus per-shipment application, pickup address and courier accounts remain undecided. Reverse pickup depends on actual provider serviceability.

## 14. GST, invoices and accounting

**Confirmed:** Planning GST registration; retail and B2B pricing; automatic PDF invoices, GST-compliant invoices, GSTIN/HSN fields, CGST/SGST/IGST calculation, invoice download/email, GST export and e-invoicing where legally applicable. Daily sales, supplier/purchase records, expenses, profit/loss, reconciliation, outstanding payments and Tally export/integration.

**Recommended:** Academic invoices must be visibly marked DEMO and must not impersonate a registered taxpayer. Configure tax rates by product classification and effective date; do not hard-code a universal footwear rate. Retail display should make final payable price clear; B2B quotes should identify tax-exclusive/inclusive amounts and totals. Record supplier/seller identity, place of supply, customer GSTIN where applicable, HSN, taxable value, discounts, tax components and totals. Use unique sequential invoice references and credit notes/adjustments for eligible refunds. Preserve historical tax snapshots. Marketplace tax responsibilities, registration, e-invoicing eligibility and other obligations require professional verification before launch. Tally export first; live integration subject to format and access validation.

Profit reports require actual cost of goods, discounts, refunds, shipping, gateway fees, seller commissions and expenses; label estimates and avoid double counting marketplace gross merchandise value as platform revenue. Reconcile paid/refunded amounts against transaction records and COD settlements. Outstanding payments must distinguish customer receivables, supplier payables and seller liabilities.

## 15. Returns, refunds and exchanges

**Confirmed:** Seven-day return, exchange and size exchange with conditions.

**Recommended policy draft (not approved):** Start eligibility from delivery date; define unused condition, original packaging, tags, proof of purchase and exclusions before publication. Show eligibility per item. Request → eligibility check → approval/rejection with reason → pickup/drop-off → inspection → refund or replacement → closure. Size exchanges require replacement stock reservation and price-difference rules. Support partial returns and cancellation before dispatch subject to policy. Refund to original payment method where possible; COD refund method must be agreed. Return shipping fees, refund timelines, excluded products and defective-item treatment remain undecided. Do not restrict statutory consumer rights through the proposed policy.

## 16. Design direction and DESIGN.md alignment

**Confirmed:** Preserve DESIGN.md with improvements; light/dark mode, luxury editorial, Apple-inspired storytelling, sporty energy, premium minimalism, futuristic character, advanced interactive animations, 3D product viewing and 4K image quality.

**Source alignment:** Existing DESIGN.md v1.0 defines Kinetic Minimalism, neutral surfaces, oversized diagonal product imagery, asymmetric PDP hierarchy, accent hotspots, Barlow Condensed and Inter, 4 px spacing scale, 1440 px max content width and adaptive three-/two-/single-column layouts. Its screenshot is a static concept; inferred behaviours are not verified original features. Preserve these baseline rules unless an explicit design revision supersedes them.

**Recommended enhancements:** Define dark-mode semantic tokens and contrast checks rather than simply inverting colours. Use original SEEKIN branding; no copied Nike logo or marketing copy. Extend footwear layout to apparel and accessories with appropriate image proportions. Use 4K-class source photography where available, responsive compressed derivatives for browsing, and high-resolution zoom on demand. 3D and 360° are distinct experiences: 3D needs suitable models; 360° needs image sequences or model rotation. Lazy-load heavy assets, provide static gallery fallback and reduced-motion alternatives. Advanced motion must not delay purchase or navigation. Localised typography needs glyph coverage beyond the original Latin font pairing. A later DESIGN.md revision should formalise dark theme, 3D controls and multilingual typography; this overview does not overwrite the existing design file.

## 17. Security and privacy

**Confirmed:** Secure authentication, admin 2FA, privacy/consent management, fraud prevention and account recovery.

**Recommended baseline:** Secure sessions, password hashing, rate limits, validated inputs/uploads, least-privilege access, seller isolation, secure secret storage, protected transport, audit logs, backups and recovery testing. Protect customer addresses, phone numbers and invoices from unauthorised access. Consent and opt-out for marketing; separate transactional notifications. Use synthetic customer data in academic demos. Virtual try-on requires explicit camera/photo permission, a non-camera alternative, clear retention policy and no unnecessary biometric collection. AI assistant must not expose private records or make unsupported product, stock or delivery claims. Fraud checks should flag suspicious activity for review rather than automatically penalise legitimate users. Production privacy and consumer compliance require separate review.

## 18. Special features and innovations

**Confirmed:** No additional unique idea supplied beyond selected advanced features.

**Recommended signature experience:** SEEKIN Product Lab — a product-detail experience combining interactive feature hotspots, optional 360°/3D viewing, comparison and size guidance. Begin with one or a few featured shoes using real available assets; do not fabricate technical claims. AI shopping assistant should retrieve catalogue facts, explain recommendations and link to products; disclose uncertainty and never autonomously purchase. Start with catalogue-based recommendation rules and evaluate whether a model improves results. Size guidance is advisory, not a fit guarantee. Virtual try-on is a visual approximation, not a measurement tool. Use a curated lookbook to connect footwear, apparel and accessories. Alerts, loyalty, referrals and gift cards need clear eligibility, expiry, abuse controls and accounting treatment before real use.

## 19. Functional and non-functional requirements

### Functional acceptance baseline (recommended)

| ID | Acceptance criterion |
|---|---|
| FR-01 | Browse catalogue by department, brand, type and activity; search returns relevant available listings. |
| FR-02 | Selecting a valid variant updates price, media and stock; invalid combinations cannot be purchased. |
| FR-03 | Guest or signed-in customer completes a test checkout with transparent totals and serviceability validation. |
| FR-04 | Duplicate payment notifications cannot create duplicate orders or stock deductions. |
| FR-05 | Owner can create/edit products, import validated catalogue data, update stock and process orders. |
| FR-06 | Customer can access own order and demo invoice, request eligible return/exchange and view status. |
| FR-07 | Seller cannot access another seller's records; owner approves listings and views commission ledger. |
| FR-08 | Retail and approved B2B pricing are distinct and correctly applied to order snapshots. |
| FR-09 | Reports reconcile to seeded transactions; exports respect permissions and selected filters. |
| FR-10 | Featured product supports hotspot exploration and an accessible fallback for immersive media. |
| FR-11 | AI recommendations/assistant use catalogue facts and gracefully handle unavailable service. |
| FR-12 | Language and theme preferences persist; checkout remains usable across supported layouts. |

### Quality targets (recommended, not measured results)
- Responsive desktop, tablet and mobile; keyboard-operable controls and WCAG 2.2 AA target. Provide visible focus, accessible labels, sufficient contrast, text alternatives and reduced motion.
- Aim for LCP ≤2.5 seconds, INP ≤200 ms and CLS ≤0.1 at the 75th percentile when real-user measurements become available. Use lab checks during academic development; do not claim field compliance without data.
- Preserve cart and order consistency across failures; clear loading, empty, error and success states. No broken media or misleading placeholder actions.
- Modular storefront, admin and seller boundaries; consistent reusable components and documented state transitions. No technology stack is selected here.
- Test key journeys on current major browsers and representative mobile sizes. Include access-control, stock, pricing, tax and payment failure tests.
- SEO: meaningful page titles, descriptions, accessible navigation and product metadata; prevent private account/admin pages from indexing.

### Analytics requirements (confirmed)
Daily/weekly/monthly sales, revenue/profit, bestsellers, customer growth, inventory performance, abandoned carts, traffic/conversion, category sales, payment method reports and returns/refunds. Recommended definitions: conversion = completed orders / eligible sessions; abandoned cart = eligible cart without completed purchase after a defined window; net sales = sales less discounts and returns under a documented convention. Define date range, timezone, cancellation treatment and consent-aware event collection. Use synthetic events for demo reports if real traffic is absent.

## 20. Feature priorities and project scope

**Confirmed:** Complete website with advanced AI features desired within 1–2 months; single administrator; budget undecided. This is an ambitious scope. The following phased plan is recommended for one developer using AI tools, not a guarantee.

| Priority | Deliverable |
|---|---|
| P0 | Responsive SEEKIN storefront, catalogue and variants, search/basic filters, cart, guest/login, test Razorpay/COD, local serviceability, order confirmation/history, owner catalogue/stock/order dashboard, demo invoice, basic security and FAQ/contact. |
| P1 | Advanced filters, wishlist, reviews, saved addresses, external sign-in/OTP if available, returns/exchanges, promotions, reports/exports, supplier/purchase records, basic B2B pricing, seller approval and isolated dashboard prototype, notifications, multilingual and dark theme, hotspots, tracking and alerts. |
| P2 | AI assistant/recommendations, size guidance, comparison enhancements, 360°/3D featured products, virtual try-on proof of concept, lookbooks, loyalty/referrals/gift cards, advanced analytics, richer accounting and simulated seller commissions/disputes. |
| P3 | Production marketplace settlement, live courier integrations beyond first provider, live GST/e-invoicing where applicable, full Tally integration, full catalogue 3D assets, additional languages, scaled fraud controls and commercial operations. |

Suggested 8-week sequence: week 1 scope/taxonomy/assets and design alignment; weeks 2–3 storefront and catalogue; week 4 checkout/orders/inventory; week 5 admin, invoices and returns; week 6 seller/B2B prototype and reporting; week 7 selected AI/immersive features; week 8 accessibility, testing, documentation and demonstration. For a four-week deadline, focus on P0 and one signature P2 demonstration; defer other modules. External services may be mocked only when clearly labelled and isolated from real transactions. No feature should be represented as complete merely because a UI exists.

## 21. Assumptions, dependencies and pending decisions

| Item | Status / action |
|---|---|
| Hybrid store definition | Recommended interpretation; confirm own-brand and independent seller scope |
| Product sourcing and authorisation | Undecided; verify suppliers and rights |
| Price range and wholesale rules | Undecided; define tiers, minimum quantities and eligibility |
| Business location and service PIN codes | Undecided; local region confirmed only |
| Additional languages | Undecided beyond English/Hindi/Kannada |
| Brand name/tagline rights | Not verified |
| GST registration and tax rates | Planned, not confirmed; obtain professional review |
| Payment methods and live gateway | Razorpay preference confirmed; eligibility unverified |
| Shipping charge and provider accounts | Fixed charge confirmed; amount and integrations undecided |
| Pickup and own delivery | Desired; operational location/resources undecided |
| Return conditions | Seven days confirmed; detailed conditions pending |
| Seller settlements and commissions | Commission management desired; rates/payout policy pending |
| Staff login | Separate login desired; no additional staff currently |
| Media/3D assets | Desired quality confirmed; asset availability/licensing unknown |
| AI services and costs | Undecided; evaluate privacy, accuracy and budget |
| Project budget and exact deadline | Budget undecided; 1–2 month target confirmed |
| Real commercial launch | Not confirmed; academic demonstration is primary |

## 22. Future expansion and documentation governance

Potential future expansion: pan-India delivery, additional warehouses, more seller/staff roles, expanded apparel/accessories, native mobile app and international commerce. These are optional proposals, not confirmed scope. Commercial launch requires legal, payment, tax, logistics, privacy and operational readiness checks.

Maintain PROJECT_OVERVIEW.md as the business/requirements baseline and DESIGN.md as the visual baseline. Future feature, architecture, database and implementation documents should reference these files and record approved changes. Resolve conflicts explicitly rather than silently changing requirements. Before development, approve the P0 scope, demo data approach, exact operating region, product taxonomy, asset availability and external-service simulation plan.

**Definition of academic success:** a coherent premium SEEKIN experience with a demonstrable end-to-end shopping journey, accurate variant stock and order handling, private owner administration, transparent demo payments/invoices and at least one credible advanced shopping feature. Document unfinished or simulated functionality honestly.

**Source:** User's 52 questionnaire answers in Step 3 and existing DESIGN.md v1.0. Recommendations and priorities are editorial proposals; no external provider eligibility, legal compliance or implementation has been verified. No website code or master development prompt is included.
