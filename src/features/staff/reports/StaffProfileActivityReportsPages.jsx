import { useState } from "react";
import { useMutation, useQuery } from "@tanstack/react-query";
import { ShieldCheck } from "lucide-react";
import { Badge, Button, Card, EmptyState, ErrorState, Input, PageHeader, Select } from "../../../components/ui/Primitives.jsx";
import { fetchStaffActivityLogs, fetchStaffReports, updateMyStaffProfile } from "../../../services/staffApi.js";
import { exportStaffPerformanceCsv } from "../../../lib/staffHelpers.js";
import { supabase } from "../../../lib/supabase.js";
import { useAuth } from "../../../app/AuthContext.jsx";

export function StaffActivityPage() {
  const auth = useAuth();
  const actQ = useQuery({
    queryKey: ["staff-activity", auth.session?.user?.id],
    queryFn: () => fetchStaffActivityLogs({ userId: auth.session?.user?.id, limit: 80 }),
  });

  if (actQ.isLoading) return <p className="text-sm text-[var(--muted-text)]">Loading activity history...</p>;
  if (actQ.isError) return <ErrorState message={actQ.error.message} onRetry={actQ.refetch} />;

  const rows = actQ.data || [];

  return (
    <div className="space-y-6">
      <PageHeader
        breadcrumb="Immutable Audit Trail"
        title="My Operational Activity History"
        description="Backend-verified actions attributed to your account. Audit logs cannot be modified or deleted."
      />
      <Card>
        {rows.length === 0 ? <EmptyState title="No operational events recorded yet" /> : (
          <ul className="divide-y divide-[var(--subtle-border)] text-xs">
            {rows.map((a) => (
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
    </div>
  );
}

export function StaffReportsPage() {
  const auth = useAuth();
  const reportsQ = useQuery({ queryKey: ["staff-reports"], queryFn: () => fetchStaffReports({}) });

  if (reportsQ.isLoading) return <p className="text-sm text-[var(--muted-text)]">Loading operational reports...</p>;
  if (reportsQ.isError) return <ErrorState message={reportsQ.error.message} onRetry={reportsQ.refetch} />;

  const { rows = [], attendance_hr_metrics } = reportsQ.data || {};

  return (
    <div className="space-y-6">
      <PageHeader
        breadcrumb="Operational Analytics"
        title="Staff Performance Summary"
        description="Calculated directly from verified DB task, order, inventory, and ticket records (Asia/Kolkata)."
        actions={
          auth.can("reports:export") ? (
            <Button variant="secondary" onClick={() => exportStaffPerformanceCsv(rows)}>Export Safe CSV</Button>
          ) : null
        }
      />

      <p className="text-xs text-[var(--muted-text)]">Payroll / HR attendance: <strong>{attendance_hr_metrics}</strong></p>

      <Card>
        {rows.length === 0 ? <EmptyState title="No performance rows available" /> : (
          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="border-b border-[var(--subtle-border)] text-[var(--muted-text)]">
                <tr><th className="py-2">Staff</th><th className="py-2">Tasks (Done / Assigned)</th><th className="py-2">Overdue</th><th className="py-2">Avg Completion (hrs)</th><th className="py-2">Order Ops</th><th className="py-2">Inventory Ops</th><th className="py-2">Tickets Resolved</th></tr>
              </thead>
              <tbody className="divide-y divide-[var(--subtle-border)]">
                {rows.map((r) => (
                  <tr key={r.user_id}>
                    <td className="py-2 font-semibold">{r.staff_name} ({r.staff_code})</td>
                    <td className="py-2 tabular-nums">{r.tasks_completed} / {r.tasks_assigned}</td>
                    <td className="py-2 tabular-nums">{r.tasks_overdue}</td>
                    <td className="py-2 tabular-nums">{r.avg_task_hours ?? "Not collected"}</td>
                    <td className="py-2 tabular-nums">{r.order_actions}</td>
                    <td className="py-2 tabular-nums">{r.inventory_ops}</td>
                    <td className="py-2 tabular-nums">{r.tickets_resolved}</td>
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

export function StaffProfileSecurityPage() {
  const auth = useAuth();
  const [fullName, setFullName] = useState(auth.profile?.full_name || "");
  const [mobile, setMobile] = useState(auth.staffProfile?.mobile || "");
  const [theme, setTheme] = useState(auth.profile?.preferred_theme || "light");
  const [newPassword, setNewPassword] = useState("");
  const [msg, setMsg] = useState("");
  const [err, setErr] = useState("");

  const mut = useMutation({
    mutationFn: () => updateMyStaffProfile({ full_name: fullName, mobile, preferred_theme: theme }),
    onSuccess: async () => {
      setErr("");
      setMsg("Approved profile fields updated.");
      await auth.refreshAccess();
    },
    onError: (e) => setErr(e.message),
  });

  async function handleChangePassword(e) {
    e.preventDefault();
    setErr("");
    if (newPassword.length < 8) return setErr("Password must be at least 8 characters.");
    const { error } = await supabase.auth.updateUser({ password: newPassword });
    if (error) setErr(error.message);
    else {
      setNewPassword("");
      setMsg("Password updated securely.");
    }
  }

  return (
    <div className="space-y-6">
      <PageHeader
        breadcrumb="Account & Security"
        title="My Staff Profile & Effective Permissions"
        description="You may update approved personal contact/theme fields and password. Role, status, and permissions are controlled strictly by the Store Owner."
      />
      {err ? <ErrorState message={err} /> : null}
      {msg ? <p className="rounded-lg border border-emerald-500/30 bg-emerald-500/10 p-3 text-xs text-[var(--success)]">{msg}</p> : null}

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <Card title="Staff Identity (Owner-Controlled)">
          <dl className="grid grid-cols-2 gap-2 text-xs mb-4">
            <dt className="text-[var(--muted-text)]">Staff Code</dt><dd className="font-mono font-semibold">{auth.staffProfile?.staff_code || "OWNER"}</dd>
            <dt className="text-[var(--muted-text)]">Designation / Dept</dt><dd className="capitalize">{auth.staffProfile?.designation || "Owner"} • {auth.staffProfile?.department || "all"}</dd>
            <dt className="text-[var(--muted-text)]">Account Status</dt><dd><Badge tone="success">{auth.staffStatus}</Badge></dd>
            <dt className="text-[var(--muted-text)]">Assigned Roles</dt><dd>{auth.roles.join(", ")}</dd>
            <dt className="text-[var(--muted-text)]">TOTP MFA</dt><dd className="flex items-center gap-1"><ShieldCheck className="h-3.5 w-3.5 text-[var(--success)]" /> Verified ({auth.aal})</dd>
          </dl>

          <form
            onSubmit={(e) => {
              e.preventDefault();
              mut.mutate();
            }}
            className="space-y-3 border-t border-[var(--subtle-border)] pt-3"
          >
            <Input id="sp-fn" label="Full Name" value={fullName} onChange={(e) => setFullName(e.target.value)} />
            <Input id="sp-mob" label="Mobile Number" value={mobile} onChange={(e) => setMobile(e.target.value)} />
            <Select id="sp-thm" label="Theme Preference" value={theme} onChange={(e) => setTheme(e.target.value)}>
              <option value="light">Light</option><option value="dark">Dark</option>
            </Select>
            <Button type="submit" disabled={mut.isPending}>Save Approved Profile</Button>
          </form>
        </Card>

        <div className="space-y-6">
          <Card title="Change Password">
            <form onSubmit={handleChangePassword} className="space-y-3">
              <Input id="sp-npw" label="New Password (min 8 chars)" type="password" value={newPassword} onChange={(e) => setNewPassword(e.target.value)} />
              <Button type="submit" variant="secondary">Update Password</Button>
            </form>
          </Card>

          <Card title={`Effective Permissions (${auth.permissions.length})`}>
            <div className="flex flex-wrap gap-1.5">
              {auth.permissions.map((p) => (
                <Badge key={p} tone="neutral">{p}</Badge>
              ))}
            </div>
          </Card>
        </div>
      </div>
    </div>
  );
}
