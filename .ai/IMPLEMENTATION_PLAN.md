# SNEAKIN submission sequence

Current P0 priority is approved catalogue media, compound filtering and retail workflow verification. Multi-select now runs against the existing deployed API shape. Production SQL and the actual asset import remain approval-gated.

1. Demo freeze scope: stabilize retail routes, remove wholesale and marketplace UI entry points, preserve demo labels and ensure demonstrated orders use browser fixtures.
2. Acceptance: run lint, unit tests, production build and full local browser regression. Demonstrate discovery, variant selection, bag, account support, order fixture flow and role boundaries.
3. Catalogue release prerequisite: obtain supplier rights, exact product and colour media, product identifiers, current stock and real INR retail prices. The manufacturer reference guide provides leads for seven brands without promising SNEAKIN inventory.
4. Production gate: verify backup and recovery, review and apply approved access and B2C server hardening on staging first, verify accounts and concurrency, and integrate a verified payment provider only when test credentials and approved infrastructure are ready.
5. Later: multi-select, expanded sneaker facets, customer-visible ticket threads and authorized 360°/GLB files. Add server indexes and additional filters after verifying query behavior with staging data.
