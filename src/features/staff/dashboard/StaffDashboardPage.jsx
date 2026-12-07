import { Link } from "react-router-dom";
import { useQuery } from "@tanstack/react-query";
import { AlertTriangle, CheckSquare, Headphones, PackageCheck, ShoppingBag, Truck } from "lucide-react";
import { Badge, Card, EmptyState, ErrorState, PageHeader } from "../../../components/ui/Primitives.jsx";
import { fetchStaffDashboard } from "../../../services/staffApi.js";
import { useAuth } from "../../../app/AuthContext.jsx";
import { mapStaffStatusTone } from "../../../lib/staffHelpers.js";

export function StaffDashboardPage() {
  const auth = useAuth();
  const dashQ = useQuery({ queryKey: ["staff-dashboard"], queryFn: fetchStaffDashboard });

  if (dashQ.isLoading) return <p className="text-sm text-[var(--muted-text)]">Loading operational dashboard...</p>;
  if (dashQ.isError) return <ErrorState message={dashQ.error.message} onRetry={dashQ.refetch} />;

  const { metrics = {}, tasks = [], recent_activity = [], notifications = [], is_manager } = dashQ.data || {};
  const staffName = auth.staffProfile
    ? `${auth.staffProfile.first_name} ${auth.staffProfile.last_name}`.trim()
    : auth.profile?.full_name || "Team Member";

  return (
    <div className="space-y-6">
      <PageHeader
        breadcrumb={is_manager ? "Staff Operations • Team Manager View" : "Staff Operations • Personal Workspace"}
        title={`Welcome back, ${staffName}`}
        description={`Role: ${auth.roles.join(", ")} • Department: ${auth.staffProfile?.department || "operations"}`}
      />

      {/* Authorised Operational Metric Cards (only showing permitted queues) */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <Card className="p-4">
          <div className="flex items-center justify-between text-xs text-[var(--muted-text)]">
            <span>Tasks Due Today</span>
            <CheckSquare className="h-4 w-4 text-[var(--strong-accent)]" aria-hidden="true" />
          </div>
          <p className="font-display text-3xl font-bold mt-2 tabular-nums">{metrics.tasks_due_today ?? 0}</p>
          <p className="text-[11px] text-[var(--danger)] mt-1 tabular-nums">{metrics.tasks_overdue ?? 0} overdue • {metrics.tasks_completed_7d ?? 0} done (7d)</p>
        </Card>

        {metrics.orders_confirmed !== null && metrics.orders_confirmed !== undefined ? (
          <Card className="p-4">
            <div className="flex items-center justify-between text-xs text-[var(--muted-text)]">
              <span>Order Fulfilment Queue</span>
              <ShoppingBag className="h-4 w-4 text-[var(--focus-ring)]" aria-hidden="true" />
            </div>
            <p className="font-display text-3xl font-bold mt-2 tabular-nums">{(metrics.orders_confirmed || 0) + (metrics.orders_processing || 0)}</p>
            <p className="text-[11px] text-[var(--muted-text)] mt-1 tabular-nums">
              {metrics.orders_confirmed} confirmed • {metrics.orders_awaiting_dispatch ?? 0} packed & awaiting dispatch
            </p>
          </Card>
        ) : null}

        {metrics.low_stock_count !== null && metrics.low_stock_count !== undefined ? (
          <Card className="p-4">
            <div className="flex items-center justify-between text-xs text-[var(--muted-text)]">
              <span>Warehouse Stock Alerts</span>
              <AlertTriangle className="h-4 w-4 text-[var(--warning)]" aria-hidden="true" />
            </div>
            <p className="font-display text-3xl font-bold mt-2 tabular-nums">{metrics.low_stock_count}</p>
            <p className="text-[11px] text-[var(--muted-text)] mt-1 tabular-nums">
              {metrics.pending_po_receipts ?? 0} pending PO receipt(s)
            </p>
          </Card>
        ) : null}

        {metrics.open_tickets !== null && metrics.open_tickets !== undefined ? (
          <Card className="p-4">
            <div className="flex items-center justify-between text-xs text-[var(--muted-text)]">
              <span>Open Support Tickets</span>
              <Headphones className="h-4 w-4 text-[var(--strong-accent)]" aria-hidden="true" />
            </div>
            <p className="font-display text-3xl font-bold mt-2 tabular-nums">{metrics.open_tickets}</p>
            <p className="text-[11px] text-[var(--muted-text)] mt-1 tabular-nums">{metrics.unread_notifications ?? 0} unread alerts</p>
          </Card>
        ) : null}
      </div>

      {/* Quick Actions */}
      <div className="flex flex-wrap gap-3">
        {auth.can("orders:read") ? (
          <Link to="/staff/orders" className="inline-flex min-h-[44px] items-center gap-2 rounded-lg bg-[var(--ink)] px-4 text-xs font-semibold text-[var(--ink-inverse)]">
            <PackageCheck className="h-4 w-4" /> Process Orders
          </Link>
        ) : null}
        {auth.can("shipments:read") ? (
          <Link to="/staff/shipments" className="inline-flex min-h-[44px] items-center gap-2 rounded-lg border border-[var(--subtle-border)] bg-[var(--surface)] px-4 text-xs font-semibold">
            <Truck className="h-4 w-4" /> Dispatch Queue
          </Link>
        ) : null}
        {auth.can("inventory:read") ? (
          <Link to="/staff/inventory" className="inline-flex min-h-[44px] items-center gap-2 rounded-lg border border-[var(--subtle-border)] bg-[var(--surface)] px-4 text-xs font-semibold">
            Stock & Receiving
          </Link>
        ) : null}
        {auth.can("support:read") ? (
          <Link to="/staff/support" className="inline-flex min-h-[44px] items-center gap-2 rounded-lg border border-[var(--subtle-border)] bg-[var(--surface)] px-4 text-xs font-semibold">
            Support Inbox
          </Link>
        ) : null}
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <Card title="Priority Assigned Tasks" actions={<Link to="/staff/tasks" className="text-xs underline">View All</Link>}>
          {tasks.length === 0 ? (
            <EmptyState title="No pending assigned tasks" />
          ) : (
            <ul className="divide-y divide-[var(--subtle-border)] text-xs">
              {tasks.map((t) => (
                <li key={t.id} className="py-2.5 flex items-center justify-between gap-2">
                  <div>
                    <p className="font-semibold">{t.title} <span className="font-mono text-[var(--muted-text)]">({t.task_ref})</span></p>
                    <p className="text-[var(--muted-text)] capitalize">{t.category.replace(/_/g, " ")} • {t.due_at ? `Due ${new Date(t.due_at).toLocaleDateString()}` : "No deadline"}</p>
                  </div>
                  <Badge tone={mapStaffStatusTone(t.status)}>{t.status}</Badge>
                </li>
              ))}
            </ul>
          )}
        </Card>

        <Card title="Recent Notifications & Activity" actions={<Link to="/staff/activity" className="text-xs underline">Full Activity Log</Link>}>
          {notifications.length === 0 && recent_activity.length === 0 ? (
            <EmptyState title="No recent notifications or activity" />
          ) : (
            <ul className="divide-y divide-[var(--subtle-border)] text-xs">
              {notifications.slice(0, 4).map((n) => (
                <li key={n.id} className="py-2 flex items-start justify-between gap-2">
                  <div>
                    <p className="font-semibold">{n.title}</p>
                    <p className="text-[var(--muted-text)]">{n.message}</p>
                  </div>
                  {!n.is_read ? <Badge tone="accent">Unread</Badge> : null}
                </li>
              ))}
              {recent_activity.slice(0, 4).map((a) => (
                <li key={a.id} className="py-2 flex items-center justify-between gap-2 text-[var(--muted-text)]">
                  <span><strong className="text-[var(--ink)]">{a.action}</strong> ({a.entity_type})</span>
                  <span className="tabular-nums">{new Date(a.created_at).toLocaleDateString()}</span>
                </li>
              ))}
            </ul>
          )}
        </Card>
      </div>
    </div>
  );
}
