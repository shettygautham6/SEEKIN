import { useState } from "react";
import { Link, useParams } from "react-router-dom";
import { useQuery } from "@tanstack/react-query";
import { Badge, Card, EmptyState, ErrorState, Input, PageHeader } from "../../../components/ui/Primitives.jsx";
import { fetchStaffCustomerDetail, fetchStaffCustomers } from "../../../services/staffApi.js";
import { formatInrFromPaise as formatInr } from "../../../lib/money.js";
import { mapStaffStatusTone } from "../../../lib/staffHelpers.js";

export function StaffCustomersListPage() {
  const [q, setQ] = useState("");
  const custQ = useQuery({ queryKey: ["staff-customers", q], queryFn: () => fetchStaffCustomers({ q }) });

  if (custQ.isLoading) return <p className="text-sm text-[var(--muted-text)]">Loading restricted customer directory...</p>;
  if (custQ.isError) return <ErrorState message={custQ.error.message} onRetry={custQ.refetch} />;

  const { rows = [], can_view_contact = false } = custQ.data || {};

  return (
    <div className="space-y-6">
      <PageHeader
        breadcrumb="Staff Customer Directory"
        title="Customer Lookup (Privacy Protected)"
        description={
          can_view_contact
            ? "Contact lookup authorized (customers:contact_read). Accesses are audited."
            : "Masked contact view active. Passwords, tokens, and private payment proofs are never exposed."
        }
      />

      <div className="max-w-md">
        <Input id="sc-search" label="Search Customer" value={q} onChange={(e) => setQ(e.target.value)} placeholder="Customer name..." />
      </div>

      <Card>
        {rows.length === 0 ? <EmptyState title="No customers found" /> : (
          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="border-b border-[var(--subtle-border)] text-[var(--muted-text)]">
                <tr><th className="py-2">Name</th><th className="py-2">Type</th><th className="py-2">Email</th><th className="py-2">Phone</th><th className="py-2">Orders / Tickets</th><th className="py-2 text-right">Details</th></tr>
              </thead>
              <tbody className="divide-y divide-[var(--subtle-border)]">
                {rows.map((c) => (
                  <tr key={c.id}>
                    <td className="py-2.5 font-semibold">{c.full_name}</td>
                    <td className="py-2.5 uppercase"><Badge tone="neutral">{c.customer_type}</Badge></td>
                    <td className="py-2.5 font-mono text-[var(--muted-text)]">{c.email_masked || "—"}</td>
                    <td className="py-2.5 font-mono text-[var(--muted-text)]">{c.phone_masked || "—"}</td>
                    <td className="py-2.5 tabular-nums">{c.orders_count} order(s) • {c.open_tickets_count} open ticket(s)</td>
                    <td className="py-2.5 text-right"><Link to={`/staff/customers/${c.id}`} className="underline text-[var(--focus-ring)] font-semibold">Open</Link></td>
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

export function StaffCustomerDetailPage() {
  const { id } = useParams();
  const detailQ = useQuery({ queryKey: ["staff-customer-detail", id], queryFn: () => fetchStaffCustomerDetail(id) });

  if (detailQ.isLoading) return <p className="text-sm text-[var(--muted-text)]">Loading customer record...</p>;
  if (detailQ.isError) return <ErrorState message={detailQ.error.message} onRetry={detailQ.refetch} />;

  const { customer, orders = [], tickets = [] } = detailQ.data || {};

  return (
    <div className="space-y-6">
      <PageHeader
        breadcrumb="Customer Summary"
        title={customer.full_name}
        description={`Account Type: ${customer.customer_type} • Email: ${customer.email || "—"} • Phone: ${customer.phone || "—"}`}
        actions={<Link to="/staff/customers" className="text-xs font-semibold underline">← Directory</Link>}
      />

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <Card title={`Order History (${orders.length})`}>
          {orders.length === 0 ? <EmptyState title="No orders placed yet" /> : (
            <ul className="divide-y divide-[var(--subtle-border)] text-xs">
              {orders.map((o) => (
                <li key={o.id} className="py-2.5 flex items-center justify-between gap-2">
                  <div>
                    <p className="font-mono font-semibold">{o.order_number}</p>
                    <p className="text-[var(--muted-text)]">{new Date(o.created_at).toLocaleDateString()} • {formatInr(o.total_paise)}</p>
                  </div>
                  <Badge tone={mapStaffStatusTone(o.order_status)}>{o.order_status}</Badge>
                </li>
              ))}
            </ul>
          )}
        </Card>

        <Card title={`Support Tickets (${tickets.length})`}>
          {tickets.length === 0 ? <EmptyState title="No support tickets" /> : (
            <ul className="divide-y divide-[var(--subtle-border)] text-xs">
              {tickets.map((t) => (
                <li key={t.id} className="py-2.5 flex items-center justify-between gap-2">
                  <Link to={`/staff/support/${t.id}`} className="underline font-semibold">{t.ticket_ref}: {t.subject}</Link>
                  <Badge tone={mapStaffStatusTone(t.status)}>{t.status}</Badge>
                </li>
              ))}
            </ul>
          )}
        </Card>
      </div>
    </div>
  );
}
