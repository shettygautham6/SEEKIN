# SEEKIN Website Repair and Redesign Prompt

Act as the senior frontend engineer and QA engineer for the existing SEEKIN React/Vite storefront in `C:\ecommerce`. Continue from the current code and project handoff; do not restart the audit or rebuild working features.

## Goal

Fix the verified storefront defects below, improve the visual hierarchy within the existing SEEKIN Kinetic Minimalism design, and report remaining issues with evidence. Preserve the existing logo, brand identity, responsive behavior, customer flows, local demo mode, and all current user changes.

## Verified fixes already made locally

- Added a Vercel SPA rewrite for client-side routes and query-string filter links.
- Expanded local autocomplete matching from the first 24 products to all catalogue pages (48 per RPC page), cached the result, and added an explicit search error/retry state.
- Routed search thumbnails through the product-media resolver.
- Prevented generic demo shoe illustrations from representing products of other brands; retained designated SEEKIN demo artwork.
- Constrained recommendations to compatible product types and departments.
- Added a storefront category safeguard against explicit product-type/category contradictions.
- Made interactive 3D/360 controls appear only when a product has an actual GLB/GLTF model or at least two dedicated `spin_360` frames. Ordinary still photos must never be presented as a 360-degree spin.
- Removed invented default product-care instructions, labeled demo reference codes and reviews, and clarified simulated demo prices, offers, and stock.
- Added `id` and `name` metadata to storefront search and language fields.
- Stabilized fixture E2E: Playwright starts/manages its isolated Vite server automatically; customer-flow tests target the visible product-title anchor to avoid hidden navigation/image overlay interception on mobile.
- Latest verified checks: lint passed, 56/56 unit tests, production build passed, Playwright 40/40 across desktop Chrome and 320px mobile. Current build warning: lazy `model-viewer` chunk 1,024.82 kB (>650 kB advisory).
- Fixed the local production-preview `/favicon.ico` 404 by adding a branded `/favicon.svg`; rebuilt desktop/mobile preview had no console errors and the GLB loaded.

Verify these changes against source before repeating them. Update or add tests as needed.

## Remaining work

1. Confirm the deployed Vercel build uses the current source. Verify direct visits and refreshes for `/shop`, product pages, category pages, and filtered URLs after the rewrite is deployed. Do not deploy without authorization.
2. Investigate the live catalogue category mismatch (sneaker records appearing in a T-shirt category). Do not modify production data. Prepare a read-only diagnostic and a reviewed, narrowly scoped correction proposal for an authorized operator.
3. Do not fabricate branded product photos. Use exact-product images only when rights and colourway are verified. Keep an honest, visually consistent “product photography pending” state for records without approved images.
4. Reconcile local data/source differences with the deployed revision. The live shop count and local project notes have disagreed; record the exact build, query scope, and observed result.
5. Refine the homepage only where rendered inspection demonstrates a problem. Keep campaign art separate from product photography, consolidate truly redundant content, preserve functional routes, and do not invent sales, offers, ratings, stock, or policies.
6. Check the remaining Vite warning for the optional 1,024.82 kB `model-viewer` chunk. It is already lazy-loaded. Do not hide the warning by raising the limit; retain the feature unless a safe, tested size reduction is available.
7. Investigate dev-only Vite preload and Lit/rAF warnings if needed; production preview did not reproduce console warnings/errors.

## Workflow and acceptance

- Read `AGENTS.md`, then the required `.ai/HANDOFF.md`, `.ai/CURRENT_STATE.md`, `.ai/PROGRESS.md`, `.ai/DECISIONS.md`, `.ai/KNOWN_ISSUES.md`, `.ai/DEVELOPMENT_RULES.md`, `.ai/PROJECT_CONTEXT.md`, and `.ai/DATABASE_SCHEMA.md` before editing.
- Inspect `git status` first; preserve all existing changes and the untracked `.agents/` directory.
- Keep the React 19, Vite 8, JavaScript/JSX, Tailwind 4, Supabase stack. Use `pnpm` only.
- Never expose credentials, use a service-role key in the browser, run live SQL, change production data, create real orders/payments, or deploy.
- Use deterministic local fixtures for interactive tests. Run `$env:SEEKIN_E2E_FIXTURES='1'; pnpm.cmd test:e2e --workers 2`; Playwright now starts and manages its fixture Vite server at `http://localhost:5174` automatically.
- Run lint, unit tests, build, and relevant desktop/mobile browser tests. Record command, result, warnings, and failures accurately. Do not call a failed server setup an application failure or a test pass.
- Inspect rendered desktop and mobile pages, direct routes, search keyboard behavior, filters, product gallery, demo disclosures, recommendations, console, network failures, image fallbacks, overflow, and axe results.
- Update `.ai/CURRENT_STATE.md`, `.ai/TASKS.md`, `.ai/TESTING.md`, `.ai/TEST_REPORT.md`, and `.ai/KNOWN_ISSUES.md` with evidence and unresolved gates. Never record secrets, customer data, or invented test results.

Finish with a concise report of files changed, verified fixes, actual test counts, remaining image/data/deployment blockers, and the next safe action.
