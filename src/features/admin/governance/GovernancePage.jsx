import { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { ShieldAlert, UserCheck } from "lucide-react";
import { Badge, Button, Card, ConfirmDialog, EmptyState, ErrorState, Input, PageHeader, Select } from "../../../components/ui/Primitives.jsx";
import { callRpc, requireClient, runQuery } from "../../../services/adminApi.js";
import { useAuth } from "../../../app/AuthContext.jsx";

export function GovernancePage() {
  const auth = useAuth();
  const qc = useQueryClient();
  const [selectedUserId, setSelectedUserId] = useState("");
  const [roleCode, setRoleCode] = useState("staff_manager");
  const [reason, setReason] = useState("");
  const [pendingToggle, setPendingToggle] = useState(null);
  const [opError, setOpError] = useState("");

  const usersQuery = useQuery({
    queryKey: ["governance-users"],
    queryFn: async () => {
      const sb = requireClient();
      const [profiles, roles, assignments, perms, rolePerms] = await Promise.all([
        runQuery(sb.from("profiles").select("id, email, full_name, is_active, created_at").order("created_at")),
        runQuery(sb.from("roles").select("id, code, name, description").order("code")),
        runQuery(sb.from("user_roles").select("id, user_id, role_id, is_active, created_at")),
        runQuery(sb.from("permissions").select("id, code, description").order("code")),
        runQuery(sb.from("role_permissions").select("role_id, permission_id")),
      ]);
      return { profiles, roles, assignments, perms, rolePerms };
    },
  });

  const assignMutation = useMutation({
    mutationFn: async ({ userId, code, active, note }) => {
      return callRpc("admin_assign_user_role", {
        p_target_user_id: userId,
        p_role_code: code,
        p_active: active,
        p_reason: note,
      });
    },
    onSuccess: () => {
      setOpError("");
      setReason("");
      setPendingToggle(null);
      qc.invalidateQueries({ queryKey: ["governance-users"] });
    },
    onError: (err) => {
      setOpError(err.message);
      setPendingToggle(null);
    },
  });

  if (usersQuery.isLoading) return <p className="text-sm text-[var(--muted-text)]">Loading governance matrix...</p>;
  if (usersQuery.isError) return <ErrorState message={usersQuery.error.message} onRetry={usersQuery.refetch} />;

  const { profiles, roles, assignments, perms, rolePerms } = usersQuery.data;

  function handleAssignSubmit(e) {
    e.preventDefault();
    setOpError("");
    if (!selectedUserId) {
      setOpError("Select an existing provisioned profile first.");
      return;
    }
    if (reason.trim().length < 3) {
      setOpError("Audit reason is required (min 3 characters).");
      return;
    }
    assignMutation.mutate({ userId: selectedUserId, code: roleCode, active: true, note: reason.trim() });
  }

  return (
    <div className="space-y-6">
      <PageHeader
        breadcrumb="Module A • Identity & Governance"
        title="Staff Roles & RBAC Matrix"
        description="Least-privilege role assignments enforced by PostgreSQL RLS and MFA (aal2). Removing the last active owner is blocked at the database boundary."
      />

      {opError ? <ErrorState message={opError} /> : null}

      <div className="rounded-xl border border-[var(--subtle-border)] bg-[var(--surface)] p-4 flex items-start gap-3 text-xs text-[var(--muted-text)]">
        <ShieldAlert className="h-4 w-4 text-[var(--strong-accent)] shrink-0 mt-0.5" aria-hidden="true" />
        <p>
          <strong>Manual Staff Provisioning Policy:</strong> No client-side <code>service_role</code> key is used. To add a new staff member, create their Auth account in Supabase Dashboard → Authentication → Users, add their <code>public.profiles</code> row per <code>DATABASE_SETUP_GUIDE.md</code>, then assign or toggle roles below.
        </p>
      </div>

      <Card title="Assign Role to Provisioned Profile">
        <form onSubmit={handleAssignSubmit} className="grid grid-cols-1 md:grid-cols-4 gap-4 items-end">
          <Select
            id="gov-user"
            label="User Profile"
            value={selectedUserId}
            onChange={(e) => setSelectedUserId(e.target.value)}
          >
            <option value="">Select profile...</option>
            {profiles.map((p) => (
              <option key={p.id} value={p.id}>
                {p.full_name} ({p.email})
              </option>
            ))}
          </Select>

          <Select
            id="gov-role"
            label="Role"
            value={roleCode}
            onChange={(e) => setRoleCode(e.target.value)}
          >
            {roles.map((r) => (
              <option key={r.id} value={r.code}>
                {r.name} ({r.code})
              </option>
            ))}
          </Select>

          <Input
            id="gov-reason"
            label="Audit Reason"
            placeholder="e.g. Store operations onboarding"
            value={reason}
            onChange={(e) => setReason(e.target.value)}
          />

          <Button type="submit" disabled={!auth.can("governance:manage") || assignMutation.isPending}>
            <UserCheck className="h-4 w-4" aria-hidden="true" />
            {assignMutation.isPending ? "Saving..." : "Assign Active Role"}
          </Button>
        </form>
      </Card>

      <Card title="Active Role Assignments">
        {assignments.length === 0 ? (
          <EmptyState title="No role assignments found" />
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-left text-sm">
              <thead>
                <tr className="border-b border-[var(--subtle-border)] text-xs uppercase text-[var(--muted-text)]">
                  <th className="py-3 pr-4">User</th>
                  <th className="py-3 pr-4">Role</th>
                  <th className="py-3 pr-4">Status</th>
                  <th className="py-3 text-right">Action</th>
                </tr>
              </thead>
              <tbody>
                {assignments.map((a) => {
                  const prof = profiles.find((p) => p.id === a.user_id);
                  const role = roles.find((r) => r.id === a.role_id);
                  return (
                    <tr key={a.id} className="border-b border-[var(--subtle-border)]">
                      <td className="py-3 pr-4">
                        <p className="font-medium">{prof?.full_name || a.user_id}</p>
                        <p className="text-xs text-[var(--muted-text)]">{prof?.email}</p>
                      </td>
                      <td className="py-3 pr-4 font-mono text-xs">{role?.code}</td>
                      <td className="py-3 pr-4">
                        <Badge tone={a.is_active ? "success" : "neutral"}>
                          {a.is_active ? "Active" : "Revoked"}
                        </Badge>
                      </td>
                      <td className="py-3 text-right">
                        <Button
                          size="sm"
                          variant="secondary"
                          disabled={!auth.can("governance:manage")}
                          onClick={() =>
                            setPendingToggle({
                              userId: a.user_id,
                              code: role?.code,
                              active: !a.is_active,
                              email: prof?.email,
                            })
                          }
                        >
                          {a.is_active ? "Deactivate" : "Reactivate"}
                        </Button>
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        )}
      </Card>

      <Card title="Permission Matrix (Read-Only Reference)">
        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead>
              <tr className="border-b border-[var(--subtle-border)] text-[var(--muted-text)] uppercase">
                <th className="py-2 pr-4">Permission</th>
                {roles.filter((r) => r.code === "owner" || r.code.startsWith("staff_")).map((r) => (
                  <th key={r.id} className="py-2 px-2 text-center">{r.code}</th>
                ))}
              </tr>
            </thead>
            <tbody>
              {perms.map((p) => (
                <tr key={p.id} className="border-b border-[var(--subtle-border)]">
                  <td className="py-2 pr-4 font-mono">{p.code}</td>
                  {roles.filter((r) => r.code === "owner" || r.code.startsWith("staff_")).map((r) => {
                    const has =
                      r.code === "owner" ||
                      rolePerms.some((rp) => rp.role_id === r.id && rp.permission_id === p.id);
                    return (
                      <td key={r.id} className="py-2 px-2 text-center font-semibold">
                        {has ? "✓" : "—"}
                      </td>
                    );
                  })}
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </Card>

      <ConfirmDialog
        open={Boolean(pendingToggle)}
        title={pendingToggle?.active ? "Reactivate Role" : "Deactivate Role"}
        message={`Confirm changing role '${pendingToggle?.code}' for ${pendingToggle?.email} to ${pendingToggle?.active ? "active" : "inactive"}? Last-owner protection is enforced by PostgreSQL.`}
        confirmLabel="Confirm Change"
        tone={pendingToggle?.active ? "primary" : "danger"}
        busy={assignMutation.isPending}
        onCancel={() => setPendingToggle(null)}
        onConfirm={() =>
          assignMutation.mutate({
            userId: pendingToggle.userId,
            code: pendingToggle.code,
            active: pendingToggle.active,
            note: `Admin toggled role status via Governance`,
          })
        }
      />
    </div>
  );
}
