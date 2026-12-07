import { callRpc, requireClient, runQuery } from "./adminApi.js";

// Auth & Activation
export async function fetchMyStaffAccess() {
  return callRpc("staff_get_my_access");
}

export async function activateStaffInvitation({ staff_code, token }) {
  return callRpc("staff_activate_invitation", {
    p_staff_code: staff_code,
    p_token: token,
  });
}

// Owner Staff Management & RBAC (/admin/staff/*)
export async function createStaffInvitation(payload) {
  return callRpc("admin_create_staff_invitation", { p_payload: payload });
}

export async function setStaffStatus({ userId, status, reason }) {
  return callRpc("admin_set_staff_status", {
    p_user_id: userId,
    p_status: status,
    p_reason: reason,
  });
}

export async function updateStaffProfileAdmin(payload) {
  return callRpc("admin_update_staff_profile", { p_payload: payload });
}

export async function upsertStaffRole(payload) {
  return callRpc("admin_upsert_role", { p_payload: payload });
}

export async function setStaffPermissionOverride({ userId, permCode, effect, reason }) {
  return callRpc("admin_set_staff_permission_override", {
    p_user_id: userId,
    p_perm_code: permCode,
    p_effect: effect,
    p_reason: reason,
  });
}

export async function fetchAdminStaffOverview() {
  const sb = requireClient();
  const [staffProfiles, profiles, roles, userRoles, invitations, overrides, locations, locAssigns, permissions, rolePermissions] =
    await Promise.all([
      runQuery(sb.from("staff_profiles").select("*").order("created_at", { ascending: false })),
      runQuery(sb.from("profiles").select("id, email, full_name, phone, is_active, created_at")),
      runQuery(sb.from("roles").select("id, code, name, description, is_system, is_active").order("code")),
      runQuery(sb.from("user_roles").select("id, user_id, role_id, is_active")),
      runQuery(sb.from("staff_invitations").select("id, staff_code, email, first_name, last_name, designation, department, role_code, status, expires_at, created_at").order("created_at", { ascending: false })),
      runQuery(sb.from("staff_permission_overrides").select("id, user_id, permission_id, effect, reason, updated_at")),
      runQuery(sb.from("stock_locations").select("id, code, name, city").eq("is_active", true).order("name")),
      runQuery(sb.from("staff_location_assignments").select("id, user_id, location_id, is_primary")),
      runQuery(sb.from("permissions").select("id, code, description").order("code")),
      runQuery(sb.from("role_permissions").select("role_id, permission_id")),
    ]);

  return {
    staffProfiles,
    profiles,
    roles,
    userRoles,
    invitations,
    overrides,
    locations,
    locAssigns,
    permissions,
    rolePermissions,
  };
}

// Staff Operational RPCs
export async function fetchStaffDashboard() {
  return callRpc("staff_get_dashboard_payload");
}

export async function fetchStaffOrders(params = {}) {
  return callRpc("staff_list_orders", { p_params: params });
}

export async function fetchStaffOrderDetail(orderId) {
  return callRpc("staff_get_order_detail", { p_order_id: orderId });
}

export async function assignStaffOrder({ orderId, assignedTo, stage = "processing", priority = "normal", note = "" }) {
  return callRpc("staff_assign_order", {
    p_order_id: orderId,
    p_assigned_to: assignedTo,
    p_stage: stage,
    p_priority: priority,
    p_note: note,
  });
}

export async function processStaffOrder(payload) {
  return callRpc("staff_process_order", { p_payload: payload });
}

export async function fetchStaffProducts(params = {}) {
  return callRpc("staff_list_products", { p_params: params });
}

export async function saveStaffProductOperation(payload) {
  return callRpc("staff_save_product_operation", { p_payload: payload });
}

export async function fetchStaffInventory(params = {}) {
  return callRpc("staff_list_inventory", { p_params: params });
}

export async function executeStaffInventoryOp(payload) {
  return callRpc("staff_inventory_operation", { p_payload: payload });
}

export async function fetchStaffCustomers(params = {}) {
  return callRpc("staff_list_customers", { p_params: params });
}

export async function fetchStaffCustomerDetail(customerId) {
  return callRpc("staff_get_customer_detail", { p_customer_id: customerId });
}

export async function fetchStaffShipments() {
  return callRpc("staff_list_shipments");
}

export async function manageStaffShipment(payload) {
  return callRpc("staff_manage_shipment", { p_payload: payload });
}

export async function fetchStaffReturns() {
  return callRpc("staff_list_returns");
}

export async function inspectStaffReturn(payload) {
  return callRpc("staff_inspect_return", { p_payload: payload });
}

export async function fetchStaffTasks(params = {}) {
  return callRpc("staff_list_tasks", { p_params: params });
}

export async function upsertStaffTask(payload) {
  return callRpc("staff_upsert_task", { p_payload: payload });
}

export async function transitionStaffTask({ taskId, status, completionNotes = "" }) {
  return callRpc("staff_transition_task", {
    p_task_id: taskId,
    p_status: status,
    p_completion_notes: completionNotes,
  });
}

export async function fetchStaffTickets(params = {}) {
  return callRpc("staff_list_tickets", { p_params: params });
}

export async function fetchStaffTicketDetail(ticketId) {
  return callRpc("staff_get_ticket_detail", { p_ticket_id: ticketId });
}

export async function manageStaffTicket(payload) {
  return callRpc("staff_manage_ticket", { p_payload: payload });
}

export async function createStorefrontSupportTicket(payload) {
  return callRpc("storefront_create_support_ticket", { p_payload: payload });
}

export async function fetchStaffNotifications() {
  const sb = requireClient();
  return runQuery(
    sb
      .from("notifications")
      .select("id, category, title, message, entity_type, entity_id, is_read, read_at, action_url, created_at")
      .order("created_at", { ascending: false })
      .limit(80)
  );
}

export async function markStaffNotificationRead({ notificationId = null, markAll = false }) {
  return callRpc("staff_mark_notification_read", {
    p_notification_id: notificationId,
    p_mark_all: markAll,
  });
}

export async function fetchStaffActivityLogs({ userId = null, limit = 80 } = {}) {
  const sb = requireClient();
  let query = sb
    .from("audit_logs")
    .select("id, actor_id, action, entity_type, entity_id, reason, changes_redacted, created_at")
    .order("created_at", { ascending: false })
    .limit(limit);
  if (userId) query = query.eq("actor_id", userId);
  return runQuery(query);
}

export async function fetchStaffReports(params = {}) {
  return callRpc("staff_get_reports", { p_params: params });
}

export async function updateMyStaffProfile(payload) {
  return callRpc("staff_update_my_profile", { p_payload: payload });
}
