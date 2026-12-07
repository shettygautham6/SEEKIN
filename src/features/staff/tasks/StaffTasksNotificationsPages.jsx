import { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Badge, Button, Card, EmptyState, ErrorState, Input, PageHeader, Select } from "../../../components/ui/Primitives.jsx";
import {
  fetchStaffNotifications,
  fetchStaffTasks,
  markStaffNotificationRead,
  transitionStaffTask,
  upsertStaffTask,
} from "../../../services/staffApi.js";
import { TASK_CATEGORIES, TASK_STATUSES, mapStaffStatusTone } from "../../../lib/staffHelpers.js";

export function StaffTasksPage() {
  const qc = useQueryClient();
  const [viewMode, setViewMode] = useState("list");
  const [notes, setNotes] = useState("");
  const [newTitle, setNewTitle] = useState("");
  const [newCategory, setNewCategory] = useState("general");
  const [err, setErr] = useState("");

  const tasksQ = useQuery({ queryKey: ["staff-tasks"], queryFn: () => fetchStaffTasks({}) });
  const transMut = useMutation({
    mutationFn: transitionStaffTask,
    onSuccess: () => {
      setErr("");
      setNotes("");
      qc.invalidateQueries({ queryKey: ["staff-tasks"] });
      qc.invalidateQueries({ queryKey: ["staff-dashboard"] });
    },
    onError: (e) => setErr(e.message),
  });
  const createMut = useMutation({
    mutationFn: () => upsertStaffTask({ title: newTitle, category: newCategory }),
    onSuccess: () => {
      setErr("");
      setNewTitle("");
      qc.invalidateQueries({ queryKey: ["staff-tasks"] });
    },
    onError: (e) => setErr(e.message),
  });

  if (tasksQ.isLoading) return <p className="text-sm text-[var(--muted-text)]">Loading tasks...</p>;
  if (tasksQ.isError) return <ErrorState message={tasksQ.error.message} onRetry={tasksQ.refetch} />;

  const { rows = [], can_assign = false } = tasksQ.data || {};

  return (
    <div className="space-y-6">
      <PageHeader
        breadcrumb="Staff Task Workspace"
        title="Assigned Operational Tasks"
        description="Track assigned operational checklists, mark progress or blockers, and record completion notes."
        actions={
          <div className="flex gap-2">
            <Button variant={viewMode === "list" ? "primary" : "secondary"} onClick={() => setViewMode("list")}>List View</Button>
            <Button variant={viewMode === "kanban" ? "primary" : "secondary"} onClick={() => setViewMode("kanban")}>Kanban Board</Button>
          </div>
        }
      />

      {err ? <ErrorState message={err} /> : null}

      {can_assign ? (
        <Card title="Quick Assign Task">
          <form
            onSubmit={(e) => {
              e.preventDefault();
              createMut.mutate();
            }}
            className="grid grid-cols-1 md:grid-cols-3 gap-3 items-end"
          >
            <Input id="st-newt" label="Task Title" required value={newTitle} onChange={(e) => setNewTitle(e.target.value)} />
            <Select id="st-newc" label="Category" value={newCategory} onChange={(e) => setNewCategory(e.target.value)}>
              {TASK_CATEGORIES.map((c) => <option key={c.value} value={c.value}>{c.label}</option>)}
            </Select>
            <Button type="submit" disabled={createMut.isPending}>Add Task</Button>
          </form>
        </Card>
      ) : null}

      <div className="max-w-md">
        <Input id="st-note" label="Completion / Blocker Note" value={notes} onChange={(e) => setNotes(e.target.value)} placeholder="Optional note saved when updating task status" />
      </div>

      {rows.length === 0 ? <EmptyState title="No tasks assigned" /> : viewMode === "list" ? (
        <Card>
          <div className="space-y-3 text-xs">
            {rows.map((t) => {
              const isOverdue = t.due_at && !["completed", "cancelled"].includes(t.status) && new Date(t.due_at) < new Date();
              return (
                <div key={t.id} className="rounded-xl border border-[var(--subtle-border)] p-4 flex flex-wrap items-center justify-between gap-3">
                  <div>
                    <p className="font-semibold text-sm">{t.title} <span className="font-mono text-xs text-[var(--muted-text)]">({t.task_ref})</span></p>
                    <p className="text-[var(--muted-text)]">
                      {t.category} • Priority: <strong>{t.priority}</strong> {isOverdue ? <Badge tone="danger">OVERDUE</Badge> : null}
                    </p>
                  </div>
                  <div className="flex flex-wrap items-center gap-2">
                    <Badge tone={mapStaffStatusTone(t.status)}>{t.status}</Badge>
                    {t.status !== "in_progress" && t.status !== "completed" ? (
                      <Button variant="secondary" onClick={() => transMut.mutate({ taskId: t.id, status: "in_progress", completionNotes: notes })}>Start</Button>
                    ) : null}
                    {t.status !== "blocked" && t.status !== "completed" ? (
                      <Button variant="ghost" onClick={() => transMut.mutate({ taskId: t.id, status: "blocked", completionNotes: notes })}>Block</Button>
                    ) : null}
                    {t.status !== "completed" ? (
                      <Button onClick={() => transMut.mutate({ taskId: t.id, status: "completed", completionNotes: notes })}>Complete</Button>
                    ) : null}
                  </div>
                </div>
              );
            })}
          </div>
        </Card>
      ) : (
        <div className="grid grid-cols-1 md:grid-cols-4 gap-4">
          {TASK_STATUSES.slice(0, 5).map((col) => {
            const colRows = rows.filter((r) => r.status === col);
            return (
              <Card key={col} title={`${col.replace(/_/g, " ").toUpperCase()} (${colRows.length})`}>
                <div className="space-y-2 text-xs">
                  {colRows.map((t) => (
                    <div key={t.id} className="rounded-lg border border-[var(--subtle-border)] p-2.5">
                      <p className="font-semibold">{t.title}</p>
                      <p className="text-[var(--muted-text)] font-mono">{t.task_ref}</p>
                    </div>
                  ))}
                </div>
              </Card>
            );
          })}
        </div>
      )}
    </div>
  );
}

export function StaffNotificationsPage() {
  const qc = useQueryClient();
  const [unreadOnly, setUnreadOnly] = useState(false);

  const notifQ = useQuery({ queryKey: ["staff-notifications"], queryFn: fetchStaffNotifications });
  const readMut = useMutation({
    mutationFn: markStaffNotificationRead,
    onSuccess: () => qc.invalidateQueries({ queryKey: ["staff-notifications"] }),
  });

  if (notifQ.isLoading) return <p className="text-sm text-[var(--muted-text)]">Loading notifications...</p>;
  if (notifQ.isError) return <ErrorState message={notifQ.error.message} onRetry={notifQ.refetch} />;

  const rows = (notifQ.data || []).filter((n) => (unreadOnly ? !n.is_read : true));

  return (
    <div className="space-y-6">
      <PageHeader
        breadcrumb="Staff Inbox"
        title="Notifications"
        description="Task assignments, order alerts, low-stock warnings, and owner announcements."
        actions={
          <div className="flex gap-2">
            <Button variant="secondary" onClick={() => setUnreadOnly((v) => !v)}>
              {unreadOnly ? "Show All" : "Unread Only"}
            </Button>
            <Button onClick={() => readMut.mutate({ markAll: true })} disabled={readMut.isPending}>
              Mark All Read
            </Button>
          </div>
        }
      />

      <Card>
        {rows.length === 0 ? <EmptyState title="No notifications" /> : (
          <ul className="divide-y divide-[var(--subtle-border)] text-xs">
            {rows.map((n) => (
              <li key={n.id} className="py-3 flex flex-wrap items-center justify-between gap-2">
                <div>
                  <p className="font-semibold text-[var(--ink)]">{n.title} {!n.is_read ? <Badge tone="accent">New</Badge> : null}</p>
                  <p className="text-[var(--muted-text)]">{n.message}</p>
                  <p className="text-[11px] text-[var(--muted-text)]">{new Date(n.created_at).toLocaleString()}</p>
                </div>
                {!n.is_read ? (
                  <Button variant="ghost" onClick={() => readMut.mutate({ notificationId: n.id })}>Mark Read</Button>
                ) : null}
              </li>
            ))}
          </ul>
        )}
      </Card>
    </div>
  );
}
