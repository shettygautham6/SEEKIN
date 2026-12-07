# PHASE_3_ROLE_PERMISSION_MATRIX.md — SEEKIN Role & Permission Specification

**Phase:** 3 — Staff Panel and Management System (`P3-02`)  
**Principle:** Default-deny, least privilege, explicit-deny overrides, MFA (`aal2`) enforcement, and strict separation of operational fulfilment from financial/payment approval.

---

## 1. Effective Permission Evaluation Order (`app_has_permission` & `app_has_staff_permission`)

Every privileged query, RLS check, and `SECURITY DEFINER` RPC evaluates access in this exact order:

1. **Account & Profile Active Check:** Reject if `auth.uid() IS NULL` or `profiles.is_active = FALSE`.
2. **Staff Lifecycle Check:** Reject staff workspace access if `staff_profiles.status IN ('invited', 'pending_activation', 'suspended', 'deactivated')`.
3. **MFA Assurance Check:** Enforce `app_is_mfa_verified()` (`auth.jwt() ->> 'aal' = 'aal2'`) for all state-changing operations, administrative reads of sensitive records, and `/staff/*` routes.
4. **Owner-Only Protected Guard:** Reserved permissions (`governance:manage`, `settings:write`, `finance:verify_payment`, `finance:refund`, `staff:manage`) cannot be granted to non-owner roles via self-service or unintended role inheritance unless explicitly assigned by the Owner, and Owner cannot lock out the last active Owner.
5. **Explicit Individual Deny (`staff_permission_overrides.effect = 'deny'`):** Immediately denies access **even if** the staff member's role includes the permission.
6. **Explicit Individual Allow (`staff_permission_overrides.effect = 'allow'`):** Grants access **only** if not on an owner-only protected lock.
7. **Active Role Permissions (`user_roles` -> `role_permissions` -> `permissions`):** Evaluates permissions bound to active assigned roles.
8. **Operational Scope Check (`staff_location_assignments`):** When `staff_profiles.enforce_location_scope = TRUE`, inventory/order warehouse operations require the target `stock_locations.id` to be assigned to the actor.
9. **Default Deny:** Return `FALSE` otherwise.

---

## 2. Preserved & Supported Roles

| Role Code | Classification | Operational Workspace | Financial / Payment Approval | Description |
|---|---|---|---|---|
| `owner` | System Reserved | `/admin/*` & `/staff/*` | Full (UTR verify, refunds, settings) | Full platform owner authority; protected against last-owner removal/suspension |
| `staff_manager` | System Role | `/staff/*` (+ permitted `/admin/*`) | None by default (except read summaries) | Team coordination, task assignment, catalogue, inventory, orders, support escalation |
| `staff_inventory` | System Role | `/staff/*` | None | Warehouse stock overview, receiving, adjustments, transfers, discrepancy reporting |
| `staff_orders` | System Role | `/staff/*` | None *(hardened: `finance:verify_payment` & `finance:refund` removed)* | Order picking, packing, dispatch preparation, shipment updates, return inspection |
| `staff_support` | System Role | `/staff/*` | None | Masked customer lookup, support tickets (replies/notes/escalation), review moderation |
| Custom Operational Roles | Owner-Created (`is_system = FALSE`) | `/staff/*` | Owner-restricted | Owner may clone/create roles (e.g., Shipping Coordinator, Returns Inspector) and toggle active state |
| `seller`, `b2b_buyer`, `customer` | Storefront/Non-Staff | `/` Storefront only | None | Explicitly denied `/staff/*` and `/admin/*` access |

---

## 3. Granular Permission Catalogue (Additive + Backward-Compatible)

| Module | Permission Code | Description | Protected Owner Lock | Default Staff Roles Holding Permission |
|---|---|---|---|---|
| **Dashboard & Reports** | `dashboard:read` | View role-appropriate Staff Panel operational dashboard | No | `staff_manager`, `staff_inventory`, `staff_orders`, `staff_support` |
| | `reports:self_read` | View personal operational activity & task completion metrics | No | `staff_manager`, `staff_inventory`, `staff_orders`, `staff_support` |
| | `reports:team_read` | View team/department operational performance summaries | Elevated | `staff_manager` |
| | `reports:export` | Export formula-safe CSV operational reports (non-PII) | Elevated | `staff_manager` |
| **Catalogue** | `catalogue:read` | View products, variants, categories, brands & media (no cost) | No | `staff_manager`, `staff_inventory`, `staff_orders`, `staff_support` |
| | `catalogue:create` | Create draft products and variants | No | `staff_manager`, `staff_inventory` |
| | `catalogue:edit` | Edit product descriptions, titles, categories & media | No | `staff_manager`, `staff_inventory` |
| | `catalogue:publish` | Publish approved products to storefront | Elevated | `staff_manager` |
| | `catalogue:archive` | Archive inactive products (cannot delete referenced items) | Elevated | `staff_manager` |
| | `catalogue:cost_read` | View supplier cost (`cost_paise`) & purchase margin | **Sensitive** | `owner` *(opt-in override only)* |
| **Inventory** | `inventory:read` | View balances, reserved stock & movement ledger (no avg_cost) | No | `staff_manager`, `staff_inventory`, `staff_orders` |
| | `inventory:adjust` | Adjust stock / report damaged or physical count discrepancies | No | `staff_manager`, `staff_inventory` |
| | `inventory:transfer` | Transfer stock atomically between warehouse locations | No | `staff_manager`, `staff_inventory` |
| | `inventory:receive` | Receive purchase orders into warehouse inventory | No | `staff_manager`, `staff_inventory` |
| | `inventory:approve` | Approve high-variance stock adjustments when approval rule is on | Elevated | `staff_manager` |
| **Orders & Shipments** | `orders:read` | View assigned/permitted orders & packing checklists | No | `staff_manager`, `staff_orders`, `staff_support` |
| | `orders:process` | Transition confirmed orders to processing | No | `staff_manager`, `staff_orders` |
| | `orders:pack` | Complete packing checklist & mark packed | No | `staff_manager`, `staff_orders` |
| | `orders:assign` | Assign or reassign orders to staff | Elevated | `staff_manager` |
| | `orders:cancel` | Cancel eligible pre-dispatch orders with mandatory reason | Elevated | `staff_manager` |
| | `shipments:read` | View dispatch queue, shipments & tracking events | No | `staff_manager`, `staff_orders`, `staff_support` |
| | `shipments:create` | Create shipment records for packed paid/COD orders | No | `staff_manager`, `staff_orders` |
| | `shipments:update` | Update tracking events, delivery status, failed/RTO status | No | `staff_manager`, `staff_orders` |
| **Customers & Support** | `customers:read` | View masked customer directory & order summaries | No | `staff_manager`, `staff_orders`, `staff_support` |
| | `customers:contact_read` | Unmask email/phone/delivery contact when operationally required | **Sensitive** | `staff_manager`, `staff_support` |
| | `customers:edit` | Update non-sensitive operational notes on customers | Elevated | `staff_manager` |
| | `support:read` | View support tickets and thread history | No | `staff_manager`, `staff_orders`, `staff_support` |
| | `support:create` | Create tickets on behalf of customers | No | `staff_manager`, `staff_support` |
| | `support:respond` | Post customer-visible replies & private internal notes | No | `staff_manager`, `staff_support` |
| | `support:resolve` | Resolve, close, or escalate support tickets | No | `staff_manager`, `staff_support` |
| **Returns** | `returns:read` | View return and exchange requests | No | `staff_manager`, `staff_orders`, `staff_support` |
| | `returns:inspect` | Record physical receipt, item condition & inspection recommendation | No | `staff_manager`, `staff_orders` |
| | `returns:approve` | Approve/reject return eligibility (refund stays owner-only) | Elevated | `staff_manager` |
| **Tasks & Reviews** | `tasks:read` | View own assigned operational tasks (and team tasks if manager) | No | `staff_manager`, `staff_inventory`, `staff_orders`, `staff_support` |
| | `tasks:update` | Update progress status & completion notes on assigned tasks | No | `staff_manager`, `staff_inventory`, `staff_orders`, `staff_support` |
| | `tasks:assign` | Create and assign/reassign operational tasks | Elevated | `staff_manager` |
| | `reviews:moderate` | Approve or reject pending customer product reviews | No | `staff_manager`, `staff_support` |
| **Protected Owner-Only** | `finance:verify_payment` | Approve or reject Manual UPI UTR payment proofs | **Owner Only** | `owner` *(never assigned to staff by default)* |
| | `finance:refund` | Record refunds / financial credit notes | **Owner Only** | `owner` *(never assigned to staff by default)* |
| | `staff:manage` | Manage staff lifecycle, onboarding, roles & overrides | **Owner Only** | `owner` |
| | `governance:manage` | System RBAC & last-owner protections | **Owner Only** | `owner` |
| | `settings:write` | Modify GST, shipping, commission & Razorpay settings | **Owner Only** | `owner` |
