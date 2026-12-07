import { useState } from "react";
import { Link, useParams } from "react-router-dom";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Badge, Button, Card, EmptyState, ErrorState, Input, PageHeader, Select } from "../../../components/ui/Primitives.jsx";
import { fetchStaffTicketDetail, fetchStaffTickets, manageStaffTicket } from "../../../services/staffApi.js";
import { TICKET_CATEGORIES, TICKET_STATUSES, mapStaffStatusTone } from "../../../lib/staffHelpers.js";
import { useAuth } from "../../../app/AuthContext.jsx";

export function StaffSupportListPage() {
  const auth = useAuth();
  const qc = useQueryClient();
  const [statusFilter, setStatusFilter] = useState("");
  const [subject, setSubject] = useState("");
  const [category, setCategory] = useState("general_enquiry");
  const [priority, setPriority] = useState("normal");
  const [description, setDescription] = useState("");
  const [err, setErr] = useState("");

  const ticketsQ = useQuery({ queryKey: ["staff-tickets", statusFilter], queryFn: () => fetchStaffTickets({ status: statusFilter }) });
  const createMut = useMutation({
    mutationFn: () => manageStaffTicket({ action: "create", subject, category, priority, description }),
    onSuccess: () => {
      setErr("");
      setSubject("");
      setDescription("");
      qc.invalidateQueries({ queryKey: ["staff-tickets"] });
    },
    onError: (e) => setErr(e.message),
  });

  if (ticketsQ.isLoading) return <p className="text-sm text-[var(--muted-text)]">Loading support tickets...</p>;
  if (ticketsQ.isError) return <ErrorState message={ticketsQ.error.message} onRetry={ticketsQ.refetch} />;

  const rows = ticketsQ.data?.rows || [];

  return (
    <div className="space-y-6">
      <PageHeader
        breadcrumb="Staff Support Desk"
        title="Customer Support Tickets"
        description="Manage enquiries, customer-visible replies, and private internal staff notes separated at the database layer."
      />

      {err ? <ErrorState message={err} /> : null}

      {auth.can("support:create") ? (
        <Card title="Log New Support Ticket">
          <form
            onSubmit={(e) => {
              e.preventDefault();
              createMut.mutate();
            }}
            className="grid grid-cols-1 md:grid-cols-3 gap-3 items-end"
          >
            <Input id="tkt-sub" label="Subject" required value={subject} onChange={(e) => setSubject(e.target.value)} />
            <Select id="tkt-cat" label="Category" value={category} onChange={(e) => setCategory(e.target.value)}>
              {TICKET_CATEGORIES.map((c) => <option key={c.value} value={c.value}>{c.label}</option>)}
            </Select>
            <Select id="tkt-prio" label="Priority" value={priority} onChange={(e) => setPriority(e.target.value)}>
              <option value="low">Low</option><option value="normal">Normal</option><option value="high">High</option><option value="urgent">Urgent</option>
            </Select>
            <div className="md:col-span-2">
              <Input id="tkt-desc" label="Enquiry Summary" required value={description} onChange={(e) => setDescription(e.target.value)} />
            </div>
            <Button type="submit" disabled={createMut.isPending}>{createMut.isPending ? "Creating..." : "Create Ticket"}</Button>
          </form>
        </Card>
      ) : null}

      <Card title={`Ticket Queue (${rows.length})`}>
        <div className="mb-4 max-w-xs">
          <Select id="tkt-f" label="Filter Status" value={statusFilter} onChange={(e) => setStatusFilter(e.target.value)}>
            <option value="">All tickets</option>
            {TICKET_STATUSES.map((s) => <option key={s} value={s}>{s.replace(/_/g, " ")}</option>)}
          </Select>
        </div>

        {rows.length === 0 ? <EmptyState title="No support tickets found" /> : (
          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="border-b border-[var(--subtle-border)] text-[var(--muted-text)]">
                <tr><th className="py-2">Ref</th><th className="py-2">Subject & Category</th><th className="py-2">Customer</th><th className="py-2">Priority</th><th className="py-2">Status</th><th className="py-2 text-right">Open</th></tr>
              </thead>
              <tbody className="divide-y divide-[var(--subtle-border)]">
                {rows.map((t) => (
                  <tr key={t.id}>
                    <td className="py-2.5 font-mono">{t.ticket_ref}</td>
                    <td className="py-2.5"><p className="font-semibold">{t.subject}</p><p className="text-[var(--muted-text)]">{t.category}</p></td>
                    <td className="py-2.5">{t.customer_name}</td>
                    <td className="py-2.5 uppercase font-semibold">{t.priority}</td>
                    <td className="py-2.5"><Badge tone={mapStaffStatusTone(t.status)}>{t.status}</Badge></td>
                    <td className="py-2.5 text-right"><Link to={`/staff/support/${t.id}`} className="underline text-[var(--focus-ring)] font-semibold">Manage</Link></td>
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

export function StaffSupportDetailPage() {
  const { id } = useParams();
  const auth = useAuth();
  const qc = useQueryClient();
  const [body, setBody] = useState("");
  const [isInternal, setIsInternal] = useState(false);
  const [nextStatus, setNextStatus] = useState("");
  const [resolution, setResolution] = useState("");
  const [err, setErr] = useState("");

  const detailQ = useQuery({ queryKey: ["staff-ticket-detail", id], queryFn: () => fetchStaffTicketDetail(id) });
  const mut = useMutation({
    mutationFn: manageStaffTicket,
    onSuccess: () => {
      setErr("");
      setBody("");
      qc.invalidateQueries({ queryKey: ["staff-ticket-detail", id] });
      qc.invalidateQueries({ queryKey: ["staff-tickets"] });
    },
    onError: (e) => setErr(e.message),
  });

  if (detailQ.isLoading) return <p className="text-sm text-[var(--muted-text)]">Loading ticket...</p>;
  if (detailQ.isError) return <ErrorState message={detailQ.error.message} onRetry={detailQ.refetch} />;

  const { ticket, messages = [] } = detailQ.data || {};

  return (
    <div className="space-y-6">
      <PageHeader
        breadcrumb={`Ticket • ${ticket.ticket_ref}`}
        title={ticket.subject}
        description={`Category: ${ticket.category} • Priority: ${ticket.priority} • Status: ${ticket.status}`}
        actions={<Link to="/staff/support" className="text-xs font-semibold underline">← All Tickets</Link>}
      />
      {err ? <ErrorState message={err} /> : null}

      <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <div className="lg:col-span-2 space-y-6">
          <Card title="Original Enquiry">
            <p className="text-sm">{ticket.description}</p>
          </Card>

          <Card title={`Conversation & Internal Notes (${messages.length})`}>
            <div className="space-y-3 mb-4">
              {messages.map((m) => (
                <div key={m.id} className={`rounded-xl p-3 text-xs border ${m.is_internal_note ? "border-amber-500/40 bg-amber-500/10" : "border-[var(--subtle-border)] bg-[var(--soft-surface)]"}`}>
                  <div className="flex justify-between mb-1">
                    <strong>{m.sender_name} {m.is_internal_note ? <Badge tone="warning">Internal Note (Staff Only)</Badge> : <Badge tone="neutral">Customer Visible</Badge>}</strong>
                    <span className="text-[var(--muted-text)]">{new Date(m.created_at).toLocaleString()}</span>
                  </div>
                  <p>{m.body}</p>
                </div>
              ))}
            </div>

            {auth.can("support:respond") ? (
              <form
                onSubmit={(e) => {
                  e.preventDefault();
                  mut.mutate({ action: isInternal ? "internal_note" : "reply", ticket_id: id, body });
                }}
                className="space-y-3 border-t border-[var(--subtle-border)] pt-3"
              >
                <Input id="tkt-msg" label={isInternal ? "Private Internal Note" : "Customer-Visible Reply"} required value={body} onChange={(e) => setBody(e.target.value)} />
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <label className="inline-flex items-center gap-2 text-xs cursor-pointer">
                    <input type="checkbox" checked={isInternal} onChange={(e) => setIsInternal(e.target.checked)} />
                    Post as Private Internal Note (never visible to customer)
                  </label>
                  <Button type="submit" disabled={mut.isPending}>{isInternal ? "Save Internal Note" : "Send Reply"}</Button>
                </div>
              </form>
            ) : null}
          </Card>
        </div>

        <Card title="Status & Resolution">
          {auth.can("support:resolve") ? (
            <form
              onSubmit={(e) => {
                e.preventDefault();
                mut.mutate({ action: "update_status", ticket_id: id, status: nextStatus || ticket.status, resolution_summary: resolution });
              }}
              className="space-y-3"
            >
              <Select id="tkt-nextst" label="Ticket Status" value={nextStatus || ticket.status} onChange={(e) => setNextStatus(e.target.value)}>
                {TICKET_STATUSES.map((s) => <option key={s} value={s}>{s.replace(/_/g, " ")}</option>)}
              </Select>
              <Input id="tkt-res" label="Resolution Summary" value={resolution} onChange={(e) => setResolution(e.target.value)} placeholder={ticket.resolution_summary || "Final summary"} />
              <Button type="submit" className="w-full" disabled={mut.isPending}>Update Ticket Status</Button>
            </form>
          ) : (
            <p className="text-xs text-[var(--muted-text)]">Read-only status view ({ticket.status}).</p>
          )}
        </Card>
      </div>
    </div>
  );
}
