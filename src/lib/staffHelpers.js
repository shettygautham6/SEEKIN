import { downloadSafeCsv } from "./csv.js";

export const PROTECTED_OWNER_PERMS = new Set([
  "governance:manage",
  "settings:write",
  "finance:verify_payment",
  "finance:refund",
  "staff:manage",
]);

export const STAFF_SYSTEM_ROLES = new Set([
  "owner",
  "staff_manager",
  "staff_inventory",
  "staff_orders",
  "staff_support",
]);

export const NON_STAFF_ROLES = new Set(["customer", "seller", "b2b_buyer"]);

export const STAFF_LIFECYCLE_STATUSES = [
  "invited",
  "pending_activation",
  "active",
  "suspended",
  "deactivated",
];

export const TASK_CATEGORIES = [
  { value: "order_processing", label: "Order Processing" },
  { value: "product_packing", label: "Product Packing" },
  { value: "inventory_check", label: "Inventory Check" },
  { value: "stock_receiving", label: "Stock Receiving" },
  { value: "product_update", label: "Product Update" },
  { value: "customer_support", label: "Customer Support" },
  { value: "shipment_prep", label: "Shipment Prep" },
  { value: "return_inspection", label: "Return Inspection" },
  { value: "general", label: "General Operational Task" },
];

export const TASK_STATUSES = [
  "pending",
  "assigned",
  "in_progress",
  "blocked",
  "completed",
  "cancelled",
];

export const TICKET_CATEGORIES = [
  { value: "order_enquiry", label: "Order Enquiry" },
  { value: "delivery_issue", label: "Delivery Issue" },
  { value: "product_issue", label: "Product Issue" },
  { value: "payment_enquiry", label: "Payment Enquiry" },
  { value: "cancellation_request", label: "Cancellation Request" },
  { value: "return_request", label: "Return Request" },
  { value: "exchange_request", label: "Exchange Request" },
  { value: "general_enquiry", label: "General Enquiry" },
];

export const TICKET_STATUSES = [
  "open",
  "assigned",
  "in_progress",
  "waiting_customer",
  "escalated",
  "resolved",
  "closed",
];

export function isStaffEligibleRole(roles = []) {
  return (roles || []).some((r) => STAFF_SYSTEM_ROLES.has(r) || (r && !NON_STAFF_ROLES.has(r)));
}

/**
 * Mirrors SQL `app_has_permission` evaluation order on the client for UI state & unit testing.
 * 1. Inactive profile or non-active staff lifecycle -> deny all
 * 2. Owner -> allow all
 * 3. Protected owner-only perm -> deny for non-owners
 * 4. Explicit deny override -> deny
 * 5. Explicit allow override -> allow
 * 6. Active role permissions -> allow
 */
export function evaluateEffectivePermissions({
  profileActive = false,
  staffStatus = "active",
  isOwner = false,
  rolePermissions = [],
  overrides = [],
  allPermissionCodes = [],
}) {
  if (!profileActive) return new Set();
  if (!isOwner && staffStatus && staffStatus !== "active") {
    return new Set();
  }
  if (isOwner) {
    return new Set([...allPermissionCodes, ...rolePermissions]);
  }

  const effective = new Set(
    (rolePermissions || []).filter((code) => !PROTECTED_OWNER_PERMS.has(code))
  );

  for (const ov of overrides || []) {
    if (!ov?.code || PROTECTED_OWNER_PERMS.has(ov.code)) continue;
    if (ov.effect === "deny") {
      effective.delete(ov.code);
    } else if (ov.effect === "allow") {
      effective.add(ov.code);
    }
  }

  return effective;
}

export function mapStaffStatusTone(status) {
  switch (status) {
    case "active":
    case "completed":
    case "resolved":
    case "delivered":
    case "inspected_pass":
      return "success";
    case "pending_activation":
    case "invited":
    case "waiting_customer":
    case "in_progress":
    case "assigned":
    case "escalated":
      return "warning";
    case "suspended":
    case "deactivated":
    case "blocked":
    case "cancelled":
    case "inspected_fail":
      return "danger";
    default:
      return "neutral";
  }
}

export function filterStaffNavItems(items = [], canFn = () => false) {
  return items.filter((item) => {
    if (!item.perm && !item.anyPerms) return true;
    if (item.perm && canFn(item.perm)) return true;
    if (Array.isArray(item.anyPerms) && item.anyPerms.some((p) => canFn(p))) return true;
    return false;
  });
}

export function maskEmail(email) {
  if (!email) return "—";
  const parts = String(email).split("@");
  if (parts.length !== 2) return "***";
  return `${parts[0].slice(0, 2)}***@${parts[1]}`;
}

export function maskPhone(phone) {
  if (!phone) return "—";
  const str = String(phone).trim();
  return str.length <= 4 ? "****" : `******${str.slice(-4)}`;
}

export function exportStaffPerformanceCsv(rows = [], filename = "seekin-staff-performance.csv") {
  const headers = [
    "staff_code",
    "staff_name",
    "designation",
    "department",
    "status",
    "tasks_assigned",
    "tasks_completed",
    "tasks_overdue",
    "avg_task_hours",
    "order_actions",
    "inventory_ops",
    "tickets_resolved",
  ];
  const safeRows = (rows || []).map((r) => ({
    staff_code: r.staff_code || "",
    staff_name: r.staff_name || "",
    designation: r.designation || "",
    department: r.department || "",
    status: r.status || "",
    tasks_assigned: r.tasks_assigned ?? 0,
    tasks_completed: r.tasks_completed ?? 0,
    tasks_overdue: r.tasks_overdue ?? 0,
    avg_task_hours: r.avg_task_hours ?? "Not collected",
    order_actions: r.order_actions ?? 0,
    inventory_ops: r.inventory_ops ?? 0,
    tickets_resolved: r.tickets_resolved ?? 0,
  }));
  downloadSafeCsv(filename, headers, safeRows);
}
