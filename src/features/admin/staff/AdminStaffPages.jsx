import { useMemo, useState } from "react";
import { Link, useParams } from "react-router-dom";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Plus, ShieldAlert, UserPlus } from "lucide-react";
import { Badge, Button, Card, ConfirmDialog, EmptyState, ErrorState, Input, PageHeader, Select } from "../../../components/ui/Primitives.jsx";
import {
  createStaffInvitation,
  fetchAdminStaffOverview,
  fetchStaffActivityLogs,
  fetchStaffReports,
  fetchStaffTasks,
  setStaffPermissionOverride,
  setStaffStatus,
  updateStaffProfileAdmin,
  upsertStaffRole,
  upsertStaffTask,
} from "../../../services/staffApi.js";
import { callRpc } from "../../../services/adminApi.js";
import { PROTECTED_OWNER_PERMS, TASK_CATEGORIES, exportStaffPerformanceCsv, mapStaffStatusTone } from "../../../lib/staffHelpers.js";

export function AdminStaffDirectoryPage() {
  const qc = useQueryClient();
  const [search, setSearch] = useState("");
  const [statusFilter, setStatusFilter] = useState("");
  const [deptFilter, setDeptFilter] = useState("");
  const [confirmSuspend, setConfirmSuspend] = useState(null);
  const [reason, setReason] = useState("");
  const [err, setErr] = useState("");

  const overviewQ = useQuery({ queryKey: ["admin-staff-overview"], queryFn: fetchAdminStaffOverview });
  const statusMut = useMutation({
    mutationFn: setStaffStatus,
    onSuccess: () => {
      setConfirmSuspend(null);
      setReason("");
      setErr("");
      qc.invalidateQueries({ queryKey: ["admin-staff-overview"] });
    },
    onError: (e) => setErr(e.message),
  });

  if (overviewQ.isLoading) return <p className="text-sm text-[var(--muted-text)]">Loading staff directory...</p>;
  if (overviewQ.isError) return <ErrorState message={overviewQ.error.message} onRetry={overviewQ.refetch} />;

  const { staffProfiles, profiles, roles, userRoles, invitations } = overviewQ.data;
  const profileMap = new Map(profiles.map((p) => [p.id, p]));
  const roleMap = new Map(roles.map((r) => [r.id, r]));

  const rows = staffProfiles
    .map((sp) => {
      const p = profileMap.get(sp.user_id) || {};
      const assignedRoles = userRoles
        .filter((ur) => ur.user_id === sp.user_id && ur.is_active)
        .map((ur) => roleMap.get(ur.role_id))
        .filter(Boolean);
      return { ...sp, email: p.email || "", full_name: `${sp.first_name} ${sp.last_name}`.trim() || p.full_name, assignedRoles };
    })
    .filter((row) => {
      if (statusFilter && row.status !== statusFilter) return false;
      if (deptFilter && row.department !== deptFilter) return false;
      if (search.trim()) {
        const q = search.toLowerCase();
        return (
          row.full_name.toLowerCase().includes(q) ||
          row.staff_code.toLowerCase().includes(q) ||
          row.email.toLowerCase().includes(q) ||
          row.designation.toLowerCase().includes(q)
        );
      }
      return true;
    });

  const activeCount = staffProfiles.filter((s) => s.status === "active").length;
  const suspendedCount = staffProfiles.filter((s) => s.status === "suspended").length;
  const pendingInvites = invitations.filter((i) => i.status === "pending").length;

  return (
    <div className="space-y-6">
      <PageHeader
        breadcrumb="Owner Staff Governance"
        title="Staff Management & Monitoring"
        description="Complete owner control over staff accounts, onboarding invitations, roles, permission overrides, tasks, and activity logs."
        actions={
          <div className="flex flex-wrap gap-2">
            <Link to="/admin/staff/roles" className="inline-flex min-h-[44px] items-center rounded-lg border border-[var(--subtle-border)] px-3 text-xs font-semibold hover:bg-[var(--soft-surface)]">
              Role Matrix
            </Link>
            <Link to="/admin/staff/tasks" className="inline-flex min-h-[44px] items-center rounded-lg border border-[var(--subtle-border)] px-3 text-xs font-semibold hover:bg-[var(--soft-surface)]">
              Staff Tasks
            </Link>
            <Link to="/admin/staff/reports" className="inline-flex min-h-[44px] items-center rounded-lg border border-[var(--subtle-border)] px-3 text-xs font-semibold hover:bg-[var(--soft-surface)]">
              Performance Reports
            </Link>
            <Link to="/admin/staff/create" className="inline-flex min-h-[44px] items-center gap-1.5 rounded-lg bg-[var(--ink)] px-4 text-xs font-semibold text-[var(--ink-inverse)]">
              <UserPlus className="h-4 w-4" aria-hidden="true" /> Invite Staff
            </Link>
          </div>
        }
      />

      {err ? <ErrorState message={err} /> : null}

      <div className="grid grid-cols-2 lg:grid-cols-4 gap-4">
        <Card className="p-4"><p className="text-xs text-[var(--muted-text)]">Total Staff</p><p className="font-display text-3xl font-bold mt-1">{staffProfiles.length}</p></Card>
        <Card className="p-4"><p className="text-xs text-[var(--muted-text)]">Active Staff</p><p className="font-display text-3xl font-bold text-[var(--success)] mt-1">{activeCount}</p></Card>
        <Card className="p-4"><p className="text-xs text-[var(--muted-text)]">Pending Invites</p><p className="font-display text-3xl font-bold text-[var(--warning)] mt-1">{pendingInvites}</p></Card>
        <Card className="p-4"><p className="text-xs text-[var(--muted-text)]">Suspended</p><p className="font-display text-3xl font-bold text-[var(--danger)] mt-1">{suspendedCount}</p></Card>
      </div>

      <Card title="Staff Directory">
        <div className="mb-4 grid grid-cols-1 md:grid-cols-4 gap-3">
          <Input id="stf-search" label="Search Staff" placeholder="Name, code, email..." value={search} onChange={(e) => setSearch(e.target.value)} />
          <Select id="stf-status-f" label="Status" value={statusFilter} onChange={(e) => setStatusFilter(e.target.value)}>
            <option value="">All statuses</option>
            <option value="active">Active</option>
            <option value="pending_activation">Pending Activation</option>
            <option value="suspended">Suspended</option>
            <option value="deactivated">Deactivated</option>
          </Select>
          <Select id="stf-dept-f" label="Department" value={deptFilter} onChange={(e) => setDeptFilter(e.target.value)}>
            <option value="">All departments</option>
            <option value="operations">Operations</option>
            <option value="warehouse">Warehouse</option>
            <option value="support">Support</option>
            <option value="catalogue">Catalogue</option>
          </Select>
        </div>

        {rows.length === 0 ? (
          <EmptyState title="No matching staff records" description="Invite a staff member or clear active filters." />
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="border-b border-[var(--subtle-border)] text-[var(--muted-text)]">
                <tr>
                  <th className="py-2 pr-3">Code & Name</th>
                  <th className="py-2 pr-3">Designation / Dept</th>
                  <th className="py-2 pr-3">Roles</th>
                  <th className="py-2 pr-3">Status</th>
                  <th className="py-2 pr-3 text-right">Actions</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[var(--subtle-border)]">
                {rows.map((r) => (
                  <tr key={r.user_id}>
                    <td className="py-3 pr-3">
                      <p className="font-semibold text-[var(--ink)]">{r.full_name} <span className="font-mono text-[11px] text-[var(--muted-text)]">({r.staff_code})</span></p>
                      <p className="text-[var(--muted-text)]">{r.email}</p>
                    </td>
                    <td className="py-3 pr-3 capitalize">{r.designation} • {r.department}</td>
                    <td className="py-3 pr-3">
                      <div className="flex flex-wrap gap-1">
                        {r.assignedRoles.map((rl) => (
                          <Badge key={rl.id} tone="neutral">{rl.code}</Badge>
                        ))}
                      </div>
                    </td>
                    <td className="py-3 pr-3"><Badge tone={mapStaffStatusTone(r.status)}>{r.status}</Badge></td>
                    <td className="py-3 pr-3 text-right space-x-2">
                      <Link to={`/admin/staff/${r.user_id}`} className="underline font-medium text-[var(--focus-ring)]">Manage</Link>
                      {!r.assignedRoles.some((rl) => rl.code === "owner") ? (
                        r.status === "active" ? (
                          <button type="button" onClick={() => setConfirmSuspend({ userId: r.user_id, nextStatus: "suspended", name: r.full_name })} className="text-[var(--danger)] underline">
                            Suspend
                          </button>
                        ) : (
                          <button type="button" onClick={() => setConfirmSuspend({ userId: r.user_id, nextStatus: "active", name: r.full_name })} className="text-[var(--success)] underline">
                            Reactivate
                          </button>
                        )
                      ) : null}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </Card>

      {invitations.length > 0 ? (
        <Card title="Recent Staff Invitations">
          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="border-b border-[var(--subtle-border)] text-[var(--muted-text)]">
                <tr><th className="py-2">Staff Code</th><th className="py-2">Name & Email</th><th className="py-2">Role</th><th className="py-2">Status</th><th className="py-2">Expires</th></tr>
              </thead>
              <tbody className="divide-y divide-[var(--subtle-border)]">
                {invitations.slice(0, 15).map((inv) => (
                  <tr key={inv.id}>
                    <td className="py-2 font-mono">{inv.staff_code}</td>
                    <td className="py-2">{inv.first_name} {inv.last_name} ({inv.email})</td>
                    <td className="py-2"><Badge tone="neutral">{inv.role_code}</Badge></td>
                    <td className="py-2"><Badge tone={mapStaffStatusTone(inv.status === "accepted" ? "active" : inv.status === "pending" ? "invited" : "suspended")}>{inv.status}</Badge></td>
                    <td className="py-2">{new Date(inv.expires_at).toLocaleDateString()}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </Card>
      ) : null}

      <ConfirmDialog
        open={Boolean(confirmSuspend)}
        title={confirmSuspend?.nextStatus === "active" ? "Reactivate Staff Account" : "Suspend Staff Account"}
        message={`Change status for ${confirmSuspend?.name} to ${confirmSuspend?.nextStatus}? Suspended staff immediately lose all backend/RPC access.`}
        onCancel={() => { setConfirmSuspend(null); setReason(""); }}
        onConfirm={() => {
          if (reason.trim().length < 3) return setErr("Enter an audit reason (min 3 characters).");
          statusMut.mutate({ userId: confirmSuspend.userId, status: confirmSuspend.nextStatus, reason: reason.trim() });
        }}
        confirmLabel="Confirm Status Change"
        destructive={confirmSuspend?.nextStatus !== "active"}
      >
        <div className="mt-3">
          <Input id="suspend-reason" label="Audit Reason" required value={reason} onChange={(e) => setReason(e.target.value)} placeholder="e.g. Shift change / security suspension" />
        </div>
      </ConfirmDialog>
    </div>
  );
}

export function AdminStaffCreatePage() {
  const qc = useQueryClient();
  const [form, setForm] = useState(() => ({
    first_name: "", last_name: "", email: "", mobile: "",
    staff_code: `STF-${Math.random().toString(36).slice(2, 8).toUpperCase()}`,
    designation: "Operations Associate", department: "operations",
    role_code: "staff_orders", enforce_location_scope: false, admin_notes: "",
  }));
  const [selectedLocs, setSelectedLocs] = useState([]);
  const [createdToken, setCreatedToken] = useState(null);
  const [err, setErr] = useState("");

  const overviewQ = useQuery({ queryKey: ["admin-staff-overview"], queryFn: fetchAdminStaffOverview });
  const inviteMut = useMutation({
    mutationFn: () => createStaffInvitation({ ...form, location_ids: selectedLocs }),
    onSuccess: (res) => {
      setErr("");
      setCreatedToken(res);
      qc.invalidateQueries({ queryKey: ["admin-staff-overview"] });
    },
    onError: (e) => setErr(e.message),
  });

  const roles = (overviewQ.data?.roles || []).filter((r) => !["owner", "customer", "seller", "b2b_buyer"].includes(r.code) && r.is_active !== false);
  const locations = overviewQ.data?.locations || [];

  return (
    <div className="space-y-6">
      <PageHeader
        breadcrumb="Owner Staff Governance"
        title="Invite New Staff Member"
        description="Creates an encrypted staff onboarding invitation without exposing service_role credentials in the browser."
        actions={<Link to="/admin/staff" className="text-xs font-semibold underline">← Back to Staff Directory</Link>}
      />

      {err ? <ErrorState message={err} /> : null}

      {createdToken ? (
        <Card title="Staff Invitation Issued (Copy Activation Details)" className="border-emerald-500/40 bg-emerald-500/5">
          <div className="space-y-2 text-xs">
            <p><strong>Staff Code:</strong> <code className="font-mono text-sm">{createdToken.staff_code}</code></p>
            <p><strong>Email:</strong> {createdToken.email}</p>
            <p><strong>One-Time Activation Token:</strong> <code className="font-mono break-all bg-[var(--canvas)] px-2 py-1 rounded">{createdToken.activation_token}</code></p>
            <p className="text-[var(--muted-text)] pt-2">
              <strong>Next Step:</strong> Ensure an Auth account exists for <code>{createdToken.email}</code> in Supabase Dashboard → Authentication → Users (academic test mode skips sending real emails). Have the employee sign in at <code>/staff/login</code>, complete MFA at <code>/staff/mfa</code>, and enter the Staff Code + Token at <code>/staff/activate</code>.
            </p>
          </div>
        </Card>
      ) : null}

      <Card title="Staff Details & Initial Role">
        <form
          onSubmit={(e) => {
            e.preventDefault();
            inviteMut.mutate();
          }}
          className="grid grid-cols-1 md:grid-cols-2 gap-4"
        >
          <Input id="ci-fn" label="First Name" required value={form.first_name} onChange={(e) => setForm({ ...form, first_name: e.target.value })} />
          <Input id="ci-ln" label="Last Name" value={form.last_name} onChange={(e) => setForm({ ...form, last_name: e.target.value })} />
          <Input id="ci-email" label="Work Email" type="email" required value={form.email} onChange={(e) => setForm({ ...form, email: e.target.value })} />
          <Input id="ci-mob" label="Mobile Number" value={form.mobile} onChange={(e) => setForm({ ...form, mobile: e.target.value })} />
          <Input id="ci-code" label="Staff Code" required value={form.staff_code} onChange={(e) => setForm({ ...form, staff_code: e.target.value.toUpperCase() })} />
          <Input id="ci-desig" label="Designation" required value={form.designation} onChange={(e) => setForm({ ...form, designation: e.target.value })} />
          <Select id="ci-dept" label="Department" value={form.department} onChange={(e) => setForm({ ...form, department: e.target.value })}>
            <option value="operations">Operations</option>
            <option value="warehouse">Warehouse & Inventory</option>
            <option value="fulfilment">Orders & Shipping</option>
            <option value="support">Customer Support</option>
            <option value="catalogue">Catalogue</option>
          </Select>
          <Select id="ci-role" label="Assigned Staff Role" value={form.role_code} onChange={(e) => setForm({ ...form, role_code: e.target.value })}>
            {roles.map((r) => (
              <option key={r.id} value={r.code}>{r.name} ({r.code})</option>
            ))}
          </Select>

          <div className="md:col-span-2 space-y-2">
            <p className="text-xs font-semibold uppercase tracking-[0.04em] text-[var(--muted-text)]">Operational Warehouse Scope (Optional)</p>
            <div className="flex flex-wrap gap-3">
              {locations.map((loc) => (
                <label key={loc.id} className="inline-flex items-center gap-2 text-xs border border-[var(--subtle-border)] rounded-lg px-3 py-2 cursor-pointer">
                  <input
                    type="checkbox"
                    checked={selectedLocs.includes(loc.id)}
                    onChange={(e) =>
                      setSelectedLocs((prev) =>
                        e.target.checked ? [...prev, loc.id] : prev.filter((id) => id !== loc.id)
                      )
                    }
                  />
                  {loc.name} ({loc.city})
                </label>
              ))}
            </div>
            <label className="inline-flex items-center gap-2 text-xs pt-1 cursor-pointer">
              <input
                type="checkbox"
                checked={form.enforce_location_scope}
                onChange={(e) => setForm({ ...form, enforce_location_scope: e.target.checked })}
              />
              Enforce strict stock-location restriction for this staff member
            </label>
          </div>

          <div className="md:col-span-2">
            <Input id="ci-notes" label="Internal Administrative Notes" value={form.admin_notes} onChange={(e) => setForm({ ...form, admin_notes: e.target.value })} />
          </div>

          <div className="md:col-span-2 flex justify-end">
            <Button type="submit" disabled={inviteMut.isPending}>
              {inviteMut.isPending ? "Generating Invitation..." : "Create Staff Invitation"}
            </Button>
          </div>
        </form>
      </Card>
    </div>
  );
}

export function AdminStaffDetailPage({ initialTab = "profile" }) {
  const { id } = useParams();
  const qc = useQueryClient();
  const [tab, setTab] = useState(initialTab);
  const [overrideReason, setOverrideReason] = useState("Owner permission matrix review");
  const [err, setErr] = useState("");
  const [msg, setMsg] = useState("");

  const overviewQ = useQuery({ queryKey: ["admin-staff-overview"], queryFn: fetchAdminStaffOverview });
  const activityQ = useQuery({
    queryKey: ["admin-staff-activity", id],
    queryFn: () => fetchStaffActivityLogs({ userId: id, limit: 50 }),
    enabled: Boolean(id),
  });

  const overrideMut = useMutation({
    mutationFn: setStaffPermissionOverride,
    onSuccess: () => {
      setErr("");
      setMsg("Individual permission override saved & audited.");
      qc.invalidateQueries({ queryKey: ["admin-staff-overview"] });
    },
    onError: (e) => setErr(e.message),
  });

  const roleMut = useMutation({
    mutationFn: ({ code, active }) =>
      callRpc("admin_assign_user_role", { p_target_user_id: id, p_role_code: code, p_active: active, p_reason: overrideReason }),
    onSuccess: () => {
      setErr("");
      setMsg("Role assignment updated.");
      qc.invalidateQueries({ queryKey: ["admin-staff-overview"] });
    },
    onError: (e) => setErr(e.message),
  });

  const profileMut = useMutation({
    mutationFn: updateStaffProfileAdmin,
    onSuccess: () => {
      setErr("");
      setMsg("Staff operational profile updated.");
      qc.invalidateQueries({ queryKey: ["admin-staff-overview"] });
    },
    onError: (e) => setErr(e.message),
  });

  if (overviewQ.isLoading) return <p className="text-sm text-[var(--muted-text)]">Loading staff details...</p>;
  if (overviewQ.isError) return <ErrorState message={overviewQ.error.message} />;

  const { staffProfiles, profiles, roles, userRoles, overrides, permissions, rolePermissions } = overviewQ.data;
  const sp = staffProfiles.find((s) => s.user_id === id);
  const baseProfile = profiles.find((p) => p.id === id);
  if (!sp || !baseProfile) return <ErrorState message="Staff profile not found." />;

  const activeUserRoleIds = new Set(userRoles.filter((ur) => ur.user_id === id && ur.is_active).map((ur) => ur.role_id));
  const inheritedPermIds = new Set(rolePermissions.filter((rp) => activeUserRoleIds.has(rp.role_id)).map((rp) => rp.permission_id));
  const overrideMap = new Map(overrides.filter((o) => o.user_id === id).map((o) => [o.permission_id, o.effect]));

  return (
    <div className="space-y-6">
      <PageHeader
        breadcrumb={`Staff Detail • ${sp.staff_code}`}
        title={`${sp.first_name} ${sp.last_name}`.trim() || baseProfile.full_name}
        description={`${sp.designation} • ${sp.department} • ${baseProfile.email}`}
        actions={<Link to="/admin/staff" className="text-xs font-semibold underline">← All Staff</Link>}
      />

      {err ? <ErrorState message={err} /> : null}
      {msg ? <p className="rounded-lg border border-emerald-500/30 bg-emerald-500/10 p-3 text-xs text-[var(--success)]">{msg}</p> : null}

      <div className="flex flex-wrap gap-2 border-b border-[var(--subtle-border)] pb-3">
        {[
          { key: "profile", label: "Profile & Roles" },
          { key: "permissions", label: "Permission Matrix (Allow / Deny / Inherit)" },
          { key: "activity", label: "Audit Activity History" },
        ].map((t) => (
          <button
            key={t.key}
            type="button"
            onClick={() => setTab(t.key)}
            className={`min-h-[40px] rounded-lg px-3 text-xs font-semibold ${
              tab === t.key ? "bg-[var(--ink)] text-[var(--ink-inverse)]" : "border border-[var(--subtle-border)] text-[var(--muted-text)]"
            }`}
          >
            {t.label}
          </button>
        ))}
      </div>

      {tab === "profile" ? (
        <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
          <Card title="Operational Profile Metadata">
            <form
              onSubmit={(e) => {
                e.preventDefault();
                const fd = new FormData(e.currentTarget);
                profileMut.mutate({
                  user_id: id,
                  designation: fd.get("designation"),
                  department: fd.get("department"),
                  mobile: fd.get("mobile"),
                  enforce_location_scope: fd.get("enforce_location_scope") === "on",
                  admin_notes: fd.get("admin_notes"),
                });
              }}
              className="space-y-3"
            >
              <Input id="ed-desig" name="designation" label="Designation" defaultValue={sp.designation} />
              <Input id="ed-dept" name="department" label="Department" defaultValue={sp.department} />
              <Input id="ed-mob" name="mobile" label="Mobile" defaultValue={sp.mobile || ""} />
              <label className="inline-flex items-center gap-2 text-xs cursor-pointer">
                <input type="checkbox" name="enforce_location_scope" defaultChecked={sp.enforce_location_scope} />
                Restrict inventory operations to assigned warehouses
              </label>
              <Input id="ed-notes" name="admin_notes" label="Admin Notes" defaultValue={sp.admin_notes || ""} />
              <Button type="submit" disabled={profileMut.isPending}>Save Profile Changes</Button>
            </form>
          </Card>

          <Card title="Assigned Roles">
            <div className="space-y-2 text-xs">
              {roles
                .filter((r) => !["customer", "seller", "b2b_buyer"].includes(r.code))
                .map((r) => {
                  const active = activeUserRoleIds.has(r.id);
                  return (
                    <div key={r.id} className="flex items-center justify-between rounded-lg border border-[var(--subtle-border)] p-3">
                      <div>
                        <p className="font-semibold">{r.name} <span className="font-mono text-[var(--muted-text)]">({r.code})</span></p>
                        <p className="text-[var(--muted-text)]">{r.description}</p>
                      </div>
                      <Button
                        variant={active ? "danger" : "secondary"}
                        disabled={roleMut.isPending}
                        onClick={() => roleMut.mutate({ code: r.code, active: !active })}
                      >
                        {active ? "Revoke" : "Assign"}
                      </Button>
                    </div>
                  );
                })}
            </div>
          </Card>
        </div>
      ) : null}

      {tab === "permissions" ? (
        <Card title="Individual Permission Overrides" subtitle="Explicit DENY always overrides role grants. Owner-only financial/governance capabilities are locked.">
          <div className="mb-4 max-w-md">
            <Input id="ov-reason" label="Audit Reason for Changes" value={overrideReason} onChange={(e) => setOverrideReason(e.target.value)} required />
          </div>
          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="border-b border-[var(--subtle-border)] text-[var(--muted-text)]">
                <tr><th className="py-2">Permission</th><th className="py-2">Role Inherited</th><th className="py-2">Override</th><th className="py-2">Effective</th></tr>
              </thead>
              <tbody className="divide-y divide-[var(--subtle-border)]">
                {permissions.map((perm) => {
                  const isProtected = PROTECTED_OWNER_PERMS.has(perm.code);
                  const inherited = inheritedPermIds.has(perm.id);
                  const ov = overrideMap.get(perm.id) || "inherit";
                  const effective = !isProtected && (ov === "deny" ? false : ov === "allow" ? true : inherited);
                  return (
                    <tr key={perm.id}>
                      <td className="py-2 pr-3">
                        <p className="font-mono font-semibold">{perm.code} {isProtected ? <Badge tone="danger">OWNER ONLY</Badge> : null}</p>
                        <p className="text-[var(--muted-text)]">{perm.description}</p>
                      </td>
                      <td className="py-2 pr-3"><Badge tone={inherited ? "success" : "neutral"}>{inherited ? "Allow" : "None"}</Badge></td>
                      <td className="py-2 pr-3">
                        {isProtected ? (
                          <span className="text-[var(--muted-text)] flex items-center gap-1"><ShieldAlert className="h-3.5 w-3.5" /> Locked</span>
                        ) : (
                          <div className="inline-flex rounded-lg border border-[var(--subtle-border)] overflow-hidden">
                            {["inherit", "allow", "deny"].map((eff) => (
                              <button
                                key={eff}
                                type="button"
                                disabled={overrideMut.isPending}
                                onClick={() => overrideMut.mutate({ userId: id, permCode: perm.code, effect: eff, reason: overrideReason })}
                                className={`px-2.5 py-1.5 capitalize font-semibold ${
                                  ov === eff ? "bg-[var(--ink)] text-[var(--ink-inverse)]" : "hover:bg-[var(--soft-surface)]"
                                }`}
                              >
                                {eff}
                              </button>
                            ))}
                          </div>
                        )}
                      </td>
                      <td className="py-2"><Badge tone={effective ? "success" : "danger"}>{effective ? "ALLOWED" : "DENIED"}</Badge></td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        </Card>
      ) : null}

      {tab === "activity" ? (
        <Card title="Recorded Audit Activity">
          {(activityQ.data || []).length === 0 ? (
            <EmptyState title="No audit activity recorded yet" />
          ) : (
            <ul className="divide-y divide-[var(--subtle-border)] text-xs">
              {activityQ.data.map((a) => (
                <li key={a.id} className="py-2.5 flex flex-wrap justify-between gap-2">
                  <div>
                    <p className="font-semibold">{a.action} <span className="text-[var(--muted-text)]">({a.entity_type} {a.entity_id})</span></p>
                    {a.reason ? <p className="text-[var(--muted-text)]">{a.reason}</p> : null}
                  </div>
                  <span className="text-[var(--muted-text)] tabular-nums">{new Date(a.created_at).toLocaleString()}</span>
                </li>
              ))}
            </ul>
          )}
        </Card>
      ) : null}
    </div>
  );
}

export function AdminStaffRolesPage() {
  const qc = useQueryClient();
  const [name, setName] = useState("");
  const [code, setCode] = useState("");
  const [description, setDescription] = useState("");
  const [cloneId, setCloneId] = useState("");
  const [err, setErr] = useState("");
  const [editingRoleId, setEditingRoleId] = useState("");

  const overviewQ = useQuery({ queryKey: ["admin-staff-overview"], queryFn: fetchAdminStaffOverview });
  const roleMut = useMutation({
    mutationFn: upsertStaffRole,
    onSuccess: () => {
      setErr("");
      setName("");
      setCode("");
      setDescription("");
      qc.invalidateQueries({ queryKey: ["admin-staff-overview"] });
    },
    onError: (e) => setErr(e.message),
  });

  const { roles = [], permissions = [], rolePermissions = [] } = overviewQ.data || {};
  const activeRoleId = editingRoleId || roles.find((r) => r.code === "staff_orders")?.id || "";
  const activeRole = roles.find((r) => r.id === activeRoleId);
  const activePermCodes = useMemo(() => {
    const idSet = new Set(rolePermissions.filter((rp) => rp.role_id === activeRoleId).map((rp) => rp.permission_id));
    return permissions.filter((p) => idSet.has(p.id)).map((p) => p.code);
  }, [rolePermissions, permissions, activeRoleId]);

  if (overviewQ.isLoading) return <p className="text-sm text-[var(--muted-text)]">Loading roles...</p>;

  return (
    <div className="space-y-6">
      <PageHeader
        breadcrumb="Owner Staff Governance"
        title="Roles & Template Permissions"
        description="Create approved custom roles, clone existing roles, preview permissions, and safely toggle custom roles."
        actions={<Link to="/admin/staff" className="text-xs font-semibold underline">← Staff Directory</Link>}
      />
      {err ? <ErrorState message={err} /> : null}

      <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <Card title="Create / Clone Custom Role">
          <form
            onSubmit={(e) => {
              e.preventDefault();
              roleMut.mutate({ name, code, description, clone_from_role_id: cloneId || null });
            }}
            className="space-y-3"
          >
            <Input id="cr-name" label="Role Name" required value={name} onChange={(e) => setName(e.target.value)} placeholder="e.g. Dispatch Coordinator" />
            <Input id="cr-code" label="Role Code" required value={code} onChange={(e) => setCode(e.target.value.toLowerCase().replace(/[^a-z0-9_]/g, "_"))} placeholder="e.g. shipping_staff" />
            <Input id="cr-desc" label="Description" value={description} onChange={(e) => setDescription(e.target.value)} />
            <Select id="cr-clone" label="Clone Template Permissions (Optional)" value={cloneId} onChange={(e) => setCloneId(e.target.value)}>
              <option value="">Empty custom role</option>
              {roles.filter((r) => !["owner", "customer", "seller", "b2b_buyer"].includes(r.code)).map((r) => (
                <option key={r.id} value={r.id}>{r.name} ({r.code})</option>
              ))}
            </Select>
            <Button type="submit" disabled={roleMut.isPending} className="w-full">
              <Plus className="h-4 w-4 mr-1" /> Create Custom Role
            </Button>
          </form>
        </Card>

        <Card title="Role Permissions Editor" className="lg:col-span-2">
          <div className="mb-4 flex flex-wrap items-end gap-3">
            <div className="flex-1 min-w-[200px]">
              <Select id="er-select" label="Select Role to Configure" value={activeRoleId} onChange={(e) => setEditingRoleId(e.target.value)}>
                {roles.filter((r) => !["owner", "customer", "seller", "b2b_buyer"].includes(r.code)).map((r) => (
                  <option key={r.id} value={r.id}>{r.name} ({r.code}) {r.is_system ? "[System]" : "[Custom]"}</option>
                ))}
              </Select>
            </div>
            {activeRole && !activeRole.is_system ? (
              <Button
                variant={activeRole.is_active ? "danger" : "secondary"}
                onClick={() => roleMut.mutate({ id: activeRole.id, is_active: !activeRole.is_active, reason: "Toggle custom role state" })}
              >
                {activeRole.is_active ? "Disable Custom Role" : "Enable Custom Role"}
              </Button>
            ) : null}
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-2 text-xs">
            {permissions.map((perm) => {
              const locked = PROTECTED_OWNER_PERMS.has(perm.code);
              const checked = activePermCodes.includes(perm.code);
              return (
                <label key={perm.id} className={`flex items-start gap-2 rounded-lg border border-[var(--subtle-border)] p-2.5 ${locked ? "opacity-50" : "cursor-pointer"}`}>
                  <input
                    type="checkbox"
                    disabled={locked || roleMut.isPending}
                    checked={checked}
                    onChange={(e) => {
                      const next = e.target.checked
                        ? [...activePermCodes, perm.code]
                        : activePermCodes.filter((c) => c !== perm.code);
                      roleMut.mutate({ id: activeRoleId, permission_codes: next, reason: `Updated ${perm.code}` });
                    }}
                  />
                  <div>
                    <p className="font-mono font-semibold">{perm.code}</p>
                    <p className="text-[var(--muted-text)]">{perm.description}</p>
                  </div>
                </label>
              );
            })}
          </div>
        </Card>
      </div>
    </div>
  );
}

export function AdminStaffTasksPage() {
  const qc = useQueryClient();
  const [title, setTitle] = useState("");
  const [category, setCategory] = useState("general");
  const [priority, setPriority] = useState("normal");
  const [assignedTo, setAssignedTo] = useState("");
  const [dueAt, setDueAt] = useState("");
  const [description, setDescription] = useState("");
  const [err, setErr] = useState("");

  const overviewQ = useQuery({ queryKey: ["admin-staff-overview"], queryFn: fetchAdminStaffOverview });
  const tasksQ = useQuery({ queryKey: ["admin-staff-tasks"], queryFn: () => fetchStaffTasks({}) });

  const createMut = useMutation({
    mutationFn: () => upsertStaffTask({ title, category, priority, assigned_to: assignedTo || null, due_at: dueAt || null, description }),
    onSuccess: () => {
      setErr("");
      setTitle("");
      setDescription("");
      qc.invalidateQueries({ queryKey: ["admin-staff-tasks"] });
    },
    onError: (e) => setErr(e.message),
  });

  const staffList = (overviewQ.data?.staffProfiles || []).filter((s) => s.status === "active");
  const tasks = tasksQ.data?.rows || [];

  return (
    <div className="space-y-6">
      <PageHeader breadcrumb="Owner Staff Governance" title="Staff Operational Tasks" description="Create, assign, and monitor operational work across warehouse, orders, and support teams." />
      {err ? <ErrorState message={err} /> : null}

      <Card title="Assign New Task">
        <form
          onSubmit={(e) => {
            e.preventDefault();
            createMut.mutate();
          }}
          className="grid grid-cols-1 md:grid-cols-3 gap-4"
        >
          <Input id="tsk-title" label="Task Title" required value={title} onChange={(e) => setTitle(e.target.value)} />
          <Select id="tsk-cat" label="Category" value={category} onChange={(e) => setCategory(e.target.value)}>
            {TASK_CATEGORIES.map((c) => <option key={c.value} value={c.value}>{c.label}</option>)}
          </Select>
          <Select id="tsk-prio" label="Priority" value={priority} onChange={(e) => setPriority(e.target.value)}>
            <option value="low">Low</option><option value="normal">Normal</option><option value="high">High</option><option value="urgent">Urgent</option>
          </Select>
          <Select id="tsk-assign" label="Assign To" value={assignedTo} onChange={(e) => setAssignedTo(e.target.value)}>
            <option value="">Unassigned (Pending Queue)</option>
            {staffList.map((s) => <option key={s.user_id} value={s.user_id}>{s.first_name} {s.last_name} ({s.staff_code})</option>)}
          </Select>
          <Input id="tsk-due" label="Due Date & Time" type="datetime-local" value={dueAt} onChange={(e) => setDueAt(e.target.value)} />
          <Input id="tsk-desc" label="Description" value={description} onChange={(e) => setDescription(e.target.value)} />
          <div className="md:col-span-3 flex justify-end"><Button type="submit" disabled={createMut.isPending}>Create & Assign Task</Button></div>
        </form>
      </Card>

      <Card title={`All Operational Tasks (${tasks.length})`}>
        {tasks.length === 0 ? <EmptyState title="No tasks created yet" /> : (
          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="border-b border-[var(--subtle-border)] text-[var(--muted-text)]">
                <tr><th className="py-2">Ref</th><th className="py-2">Title & Category</th><th className="py-2">Assignee</th><th className="py-2">Priority</th><th className="py-2">Status</th><th className="py-2">Due</th></tr>
              </thead>
              <tbody className="divide-y divide-[var(--subtle-border)]">
                {tasks.map((t) => (
                  <tr key={t.id}>
                    <td className="py-2 font-mono">{t.task_ref}</td>
                    <td className="py-2"><p className="font-semibold">{t.title}</p><p className="text-[var(--muted-text)]">{t.category}</p></td>
                    <td className="py-2">{t.assignee_name || "Unassigned"}</td>
                    <td className="py-2 uppercase font-semibold">{t.priority}</td>
                    <td className="py-2"><Badge tone={mapStaffStatusTone(t.status)}>{t.status}</Badge></td>
                    <td className="py-2">{t.due_at ? new Date(t.due_at).toLocaleString() : "—"}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </Card>
    </div>
  );
}

export function AdminStaffReportsPage() {
  const reportsQ = useQuery({ queryKey: ["admin-staff-reports"], queryFn: () => fetchStaffReports({}) });

  if (reportsQ.isLoading) return <p className="text-sm text-[var(--muted-text)]">Calculating staff operational reports...</p>;
  if (reportsQ.isError) return <ErrorState message={reportsQ.error.message} onRetry={reportsQ.refetch} />;

  const { rows = [], attendance_hr_metrics } = reportsQ.data || {};

  return (
    <div className="space-y-6">
      <PageHeader
        breadcrumb="Owner Staff Governance"
        title="Staff Performance Reports"
        description="Transparent Asia/Kolkata operational throughput from verified DB tasks, audit logs, inventory movements, and support resolutions."
        actions={
          <Button variant="secondary" onClick={() => exportStaffPerformanceCsv(rows)}>
            Export Formula-Safe CSV
          </Button>
        }
      />

      <p className="text-xs text-[var(--muted-text)]">
        Scope Notice: HR attendance/payroll/login tracking: <strong>{attendance_hr_metrics}</strong>.
      </p>

      <Card title="Team Operational Summary">
        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead className="border-b border-[var(--subtle-border)] text-[var(--muted-text)]">
              <tr>
                <th className="py-2">Staff</th><th className="py-2">Department</th><th className="py-2">Tasks (Done / Assigned)</th>
                <th className="py-2">Overdue</th><th className="py-2">Avg Completion (hrs)</th><th className="py-2">Order Actions</th>
                <th className="py-2">Inventory Ops</th><th className="py-2">Tickets Resolved</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-[var(--subtle-border)]">
              {rows.map((r) => (
                <tr key={r.user_id}>
                  <td className="py-2 font-semibold">{r.staff_name} <span className="font-mono text-[var(--muted-text)]">({r.staff_code})</span></td>
                  <td className="py-2 capitalize">{r.department}</td>
                  <td className="py-2 tabular-nums">{r.tasks_completed} / {r.tasks_assigned}</td>
                  <td className="py-2 tabular-nums text-[var(--danger)]">{r.tasks_overdue}</td>
                  <td className="py-2 tabular-nums">{r.avg_task_hours ?? "Not collected"}</td>
                  <td className="py-2 tabular-nums">{r.order_actions}</td>
                  <td className="py-2 tabular-nums">{r.inventory_ops}</td>
                  <td className="py-2 tabular-nums">{r.tickets_resolved}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </Card>
    </div>
  );
}
