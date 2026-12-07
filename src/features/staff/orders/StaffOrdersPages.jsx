import { useState } from "react";
import { Link, useParams } from "react-router-dom";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { CheckSquare, PackageCheck, ShieldAlert } from "lucide-react";
import { Badge, Button, Card, EmptyState, ErrorState, Input, PageHeader, Select } from "../../../components/ui/Primitives.jsx";
import { assignStaffOrder, fetchAdminStaffOverview, fetchStaffOrderDetail, fetchStaffOrders, processStaffOrder } from "../../../services/staffApi.js";
import { formatInrFromPaise as formatInr } from "../../../lib/money.js";
import { mapStaffStatusTone } from "../../../lib/staffHelpers.js";
import { useAuth } from "../../../app/AuthContext.jsx";

export function StaffOrdersListPage() {
  const auth = useAuth();
  const qc = useQueryClient();
  const [q, setQ] = useState("");
  const [status, setStatus] = useState("");
  const [assignedOnly, setAssignedOnly] = useState(false);
  const [err, setErr] = useState("");

  const ordersQ = useQuery({
    queryKey: ["staff-orders", q, status, assignedOnly],
    queryFn: () => fetchStaffOrders({ q, status, assigned_only: assignedOnly }),
  });

  const claimMut = useMutation({
    mutationFn: ({ orderId }) => assignStaffOrder({ orderId, assignedTo: auth.session?.user?.id, stage: "processing" }),
    onSuccess: () => {
      setErr("");
      qc.invalidateQueries({ queryKey: ["staff-orders"] });
    },
    onError: (e) => setErr(e.message),
  });

  if (ordersQ.isLoading) return <p className="text-sm text-[var(--muted-text)]">Loading orders...</p>;
  if (ordersQ.isError) return <ErrorState message={ordersQ.error.message} onRetry={ordersQ.refetch} />;

  const { rows = [], total = 0 } = ordersQ.data || {};

  return (
    <div className="space-y-6">
      <PageHeader
        breadcrumb="Staff Operations"
        title="Orders & Fulfilment Queue"
        description="Process verified/COD orders, complete packing checklists, and hand off packed parcels for dispatch. Payment verification remains Owner-only."
      />

      {err ? <ErrorState message={err} /> : null}

      <Card>
        <div className="mb-4 grid grid-cols-1 md:grid-cols-4 gap-3 items-end">
          <Input id="so-q" label="Search Order # / Customer" value={q} onChange={(e) => setQ(e.target.value)} placeholder="e.g. SKN-..." />
          <Select id="so-st" label="Order Status" value={status} onChange={(e) => setStatus(e.target.value)}>
            <option value="">All statuses</option>
            <option value="pending_payment">Pending Payment (Locked)</option>
            <option value="confirmed">Confirmed</option>
            <option value="processing">Processing</option>
            <option value="shipped">Shipped</option>
            <option value="delivered">Delivered</option>
            <option value="return_requested">Return Requested</option>
          </Select>
          <label className="inline-flex min-h-[44px] items-center gap-2 text-xs font-medium cursor-pointer">
            <input type="checkbox" checked={assignedOnly} onChange={(e) => setAssignedOnly(e.target.checked)} />
            Show only orders assigned to me
          </label>
          <p className="text-xs text-[var(--muted-text)] md:text-right tabular-nums">{total} total order(s)</p>
        </div>

        {rows.length === 0 ? (
          <EmptyState title="No orders match filters" />
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="border-b border-[var(--subtle-border)] text-[var(--muted-text)]">
                <tr>
                  <th className="py-2 pr-3">Order Ref</th>
                  <th className="py-2 pr-3">Customer / Units</th>
                  <th className="py-2 pr-3">Order & Fulfilment</th>
                  <th className="py-2 pr-3">Payment (Read-Only)</th>
                  <th className="py-2 pr-3">Assigned Staff</th>
                  <th className="py-2 pr-3 text-right">Actions</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[var(--subtle-border)]">
                {rows.map((o) => (
                  <tr key={o.id}>
                    <td className="py-3 pr-3">
                      <p className="font-mono font-semibold">{o.order_number}</p>
                      <p className="text-[var(--muted-text)]">{new Date(o.created_at).toLocaleDateString()} • {formatInr(o.total_paise)}</p>
                    </td>
                    <td className="py-3 pr-3">
                      <p className="font-medium">{o.customer_name}</p>
                      <p className="text-[var(--muted-text)]">{o.total_units} unit(s) {o.customer_phone ? `• ${o.customer_phone}` : ""}</p>
                    </td>
                    <td className="py-3 pr-3 space-x-1">
                      <Badge tone={mapStaffStatusTone(o.order_status)}>{o.order_status}</Badge>
                      <Badge tone="neutral">{o.fulfilment_status}</Badge>
                    </td>
                    <td className="py-3 pr-3"><Badge tone={o.payment_status === "pending" ? "warning" : "success"}>{o.payment_status}</Badge></td>
                    <td className="py-3 pr-3">{o.assigned_staff_name || "Unassigned"}</td>
                    <td className="py-3 pr-3 text-right space-x-2">
                      {!o.assigned_to && auth.can("orders:process") ? (
                        <button type="button" onClick={() => claimMut.mutate({ orderId: o.id })} className="underline text-[var(--strong-accent)] font-semibold">
                          Accept
                        </button>
                      ) : null}
                      <Link to={`/staff/orders/${o.id}`} className="underline font-semibold text-[var(--focus-ring)]">Open</Link>
                    </td>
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

export function StaffOrderDetailPage() {
  const { id } = useParams();
  const auth = useAuth();
  const qc = useQueryClient();
  const [note, setNote] = useState("");
  const [assignee, setAssignee] = useState("");
  const [err, setErr] = useState("");
  const [msg, setMsg] = useState("");
  const [checklist, setChecklist] = useState([
    { label: "SKU & size verified against order slip", done: false },
    { label: "Quality & packaging inspected (no defects)", done: false },
    { label: "Parcel sealed & shipping label attached", done: false },
  ]);

  const detailQ = useQuery({
    queryKey: ["staff-order-detail", id],
    queryFn: () => fetchStaffOrderDetail(id),
  });
  const staffOverviewQ = useQuery({
    queryKey: ["staff-assign-list"],
    queryFn: fetchAdminStaffOverview,
    enabled: auth.can("orders:assign"),
  });

  const procMut = useMutation({
    mutationFn: processStaffOrder,
    onSuccess: (res) => {
      setErr("");
      setMsg(`Order operation '${res.action}' completed.`);
      qc.invalidateQueries({ queryKey: ["staff-order-detail", id] });
      qc.invalidateQueries({ queryKey: ["staff-orders"] });
    },
    onError: (e) => setErr(e.message),
  });

  const assignMut = useMutation({
    mutationFn: assignStaffOrder,
    onSuccess: () => {
      setErr("");
      setMsg("Order assignment updated.");
      qc.invalidateQueries({ queryKey: ["staff-order-detail", id] });
    },
    onError: (e) => setErr(e.message),
  });

  if (detailQ.isLoading) return <p className="text-sm text-[var(--muted-text)]">Loading order detail...</p>;
  if (detailQ.isError) return <ErrorState message={detailQ.error.message} onRetry={detailQ.refetch} />;

  const { order, items = [], shipping_address, timeline = [], shipments = [], assignment } = detailQ.data || {};
  const activeChecklist = Array.isArray(assignment?.packing_checklist) && assignment.packing_checklist.length > 0
    ? assignment.packing_checklist
    : checklist;
  const isUnpaidBlocked = order.order_status === "pending_payment";

  return (
    <div className="space-y-6">
      <PageHeader
        breadcrumb="Staff Order Operations"
        title={`Order ${order.order_number}`}
        description={`Status: ${order.order_status} • Fulfilment: ${order.fulfilment_status} • Payment (Read-Only): ${order.payment_status}`}
        actions={<Link to="/staff/orders" className="text-xs font-semibold underline">← All Orders</Link>}
      />

      {isUnpaidBlocked ? (
        <div className="rounded-xl border border-amber-500/40 bg-amber-500/10 p-4 text-xs flex items-center gap-2">
          <ShieldAlert className="h-4 w-4 text-[var(--warning)] shrink-0" />
          <span><strong>Payment Verification Pending:</strong> Prepaid order fulfilment and dispatch are blocked until Owner verifies payment in <code>/admin/orders</code>.</span>
        </div>
      ) : null}

      {err ? <ErrorState message={err} /> : null}
      {msg ? <p className="rounded-lg border border-emerald-500/30 bg-emerald-500/10 p-3 text-xs text-[var(--success)]">{msg}</p> : null}

      <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <div className="lg:col-span-2 space-y-6">
          <Card title={`Ordered Items (${items.length})`}>
            <ul className="divide-y divide-[var(--subtle-border)] text-xs">
              {items.map((it) => (
                <li key={it.id} className="py-3 flex items-center justify-between gap-3">
                  <div>
                    <p className="font-semibold text-[var(--ink)]">{it.title} — {it.variant_label}</p>
                    <p className="font-mono text-[var(--muted-text)]">SKU: {it.sku} • Qty: {it.qty}</p>
                  </div>
                  <p className="font-semibold tabular-nums">{formatInr(it.line_total_paise)}</p>
                </li>
              ))}
            </ul>
          </Card>

          <Card title="Packing Checklist & Processing Actions">
            <div className="space-y-2 mb-4">
              {activeChecklist.map((chk, idx) => (
                <label key={chk.label} className="flex items-center gap-2 text-xs cursor-pointer">
                  <input
                    type="checkbox"
                    checked={Boolean(chk.done)}
                    onChange={(e) => {
                      const next = activeChecklist.map((c, i) => (i === idx ? { ...c, done: e.target.checked } : c));
                      setChecklist(next);
                    }}
                  />
                  <span>{chk.label}</span>
                </label>
              ))}
            </div>

            <Input id="so-note" label="Operational / Packing Note" value={note} onChange={(e) => setNote(e.target.value)} placeholder="Pick notes, box dimensions, or escalation reason" />

            <div className="mt-4 flex flex-wrap gap-2">
              {auth.can("orders:process") && order.order_status === "confirmed" ? (
                <Button disabled={isUnpaidBlocked || procMut.isPending} onClick={() => procMut.mutate({ order_id: id, action: "begin_processing", note })}>
                  Begin Processing
                </Button>
              ) : null}
              {auth.can("orders:pack") && ["confirmed", "processing"].includes(order.order_status) ? (
                <Button variant="secondary" disabled={isUnpaidBlocked || procMut.isPending} onClick={() => procMut.mutate({ order_id: id, action: "mark_packed", packing_checklist: activeChecklist, note })}>
                  <CheckSquare className="h-4 w-4 mr-1" /> Mark Packing Complete
                </Button>
              ) : null}
              {auth.can("shipments:create") && order.fulfilment_status === "packed" ? (
                <Link to="/staff/shipments" className="inline-flex min-h-[44px] items-center rounded-lg bg-[var(--ink)] px-4 text-xs font-semibold text-[var(--ink-inverse)]">
                  <PackageCheck className="h-4 w-4 mr-1" /> Prepare Dispatch
                </Link>
              ) : null}
              {auth.can("orders:cancel") && !["shipped", "delivered", "cancelled", "returned"].includes(order.order_status) ? (
                <Button variant="danger" disabled={procMut.isPending} onClick={() => procMut.mutate({ order_id: id, action: "cancel_order", note })}>
                  Cancel Order
                </Button>
              ) : null}
            </div>
          </Card>
        </div>

        <div className="space-y-6">
          <Card title="Delivery Information">
            {shipping_address ? (
              <div className="text-xs space-y-1">
                <p className="font-semibold">{shipping_address.recipient_name}</p>
                <p>{shipping_address.line1}</p>
                {shipping_address.line2 ? <p>{shipping_address.line2}</p> : null}
                <p>{shipping_address.city}, {shipping_address.state} — {shipping_address.pincode}</p>
                <p className="text-[var(--muted-text)]">Phone: {shipping_address.phone}</p>
              </div>
            ) : <p className="text-xs text-[var(--muted-text)]">No shipping address recorded.</p>}
          </Card>

          <Card title="Staff Assignment">
            <p className="text-xs mb-2">Current Assignee: <strong>{assignment?.staff_name || "Unassigned"}</strong> ({assignment?.stage || "none"})</p>
            {auth.can("orders:assign") ? (
              <div className="space-y-2">
                <Select id="so-assignee" label="Assign / Reassign Staff" value={assignee} onChange={(e) => setAssignee(e.target.value)}>
                  <option value="">Select staff member...</option>
                  {(staffOverviewQ.data?.staffProfiles || []).filter((s) => s.status === "active").map((s) => (
                    <option key={s.user_id} value={s.user_id}>{s.first_name} {s.last_name} ({s.staff_code})</option>
                  ))}
                </Select>
                <Button variant="secondary" disabled={!assignee || assignMut.isPending} onClick={() => assignMut.mutate({ orderId: id, assignedTo: assignee, note })}>
                  Assign Order
                </Button>
              </div>
            ) : (
              <Button variant="secondary" onClick={() => assignMut.mutate({ orderId: id, assignedTo: auth.session?.user?.id, note })}>
                Accept Assignment
              </Button>
            )}
          </Card>

          <Card title={`Order Timeline & Shipments (${shipments.length})`}>
            <ul className="space-y-2 text-xs">
              {timeline.map((t) => (
                <li key={t.id} className="border-l-2 border-[var(--subtle-border)] pl-3">
                  <p className="font-semibold">{t.to_status}</p>
                  <p className="text-[var(--muted-text)]">{t.note || "Transition"} • {new Date(t.created_at).toLocaleString()}</p>
                </li>
              ))}
            </ul>
          </Card>
        </div>
      </div>
    </div>
  );
}
