import { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Badge, Button, Card, EmptyState, ErrorState, Input, PageHeader } from "../../../components/ui/Primitives.jsx";
import { fetchStaffProducts, saveStaffProductOperation } from "../../../services/staffApi.js";
import { formatInrFromPaise as formatInr } from "../../../lib/money.js";
import { useAuth } from "../../../app/AuthContext.jsx";

export function StaffProductsPage() {
  const auth = useAuth();
  const qc = useQueryClient();
  const [q, setQ] = useState("");
  const [editing, setEditing] = useState(null);
  const [correctionReason, setCorrectionReason] = useState("");
  const [err, setErr] = useState("");
  const [msg, setMsg] = useState("");

  const prodQ = useQuery({ queryKey: ["staff-products", q], queryFn: () => fetchStaffProducts({ q }) });
  const mut = useMutation({
    mutationFn: saveStaffProductOperation,
    onSuccess: () => {
      setErr("");
      setMsg("Catalogue operation recorded.");
      setEditing(null);
      setCorrectionReason("");
      qc.invalidateQueries({ queryKey: ["staff-products"] });
    },
    onError: (e) => setErr(e.message),
  });

  if (prodQ.isLoading) return <p className="text-sm text-[var(--muted-text)]">Loading catalogue...</p>;
  if (prodQ.isError) return <ErrorState message={prodQ.error.message} onRetry={prodQ.refetch} />;

  const { rows = [], can_view_cost = false } = prodQ.data || {};

  return (
    <div className="space-y-6">
      <PageHeader
        breadcrumb="Staff Catalogue Operations"
        title="Products & Variants Lookup"
        description="Search SKUs/barcodes, edit permitted product details, or submit correction requests. Price/cost edits and hard deletions are restricted."
      />

      {err ? <ErrorState message={err} /> : null}
      {msg ? <p className="rounded-lg border border-emerald-500/30 bg-emerald-500/10 p-3 text-xs text-[var(--success)]">{msg}</p> : null}

      <div className="max-w-md">
        <Input id="sp-search" label="Search Title, Slug, SKU or Barcode" value={q} onChange={(e) => setQ(e.target.value)} placeholder="Type product name or SKU..." />
      </div>

      {editing ? (
        <Card title={`Edit Product Details: ${editing.title}`}>
          <div className="space-y-3 text-xs">
            <Input id="sp-title" label="Product Title" value={editing.title} onChange={(e) => setEditing({ ...editing, title: e.target.value })} />
            <Input id="sp-desc" label="Description" value={editing.description || ""} onChange={(e) => setEditing({ ...editing, description: e.target.value })} />
            <div className="flex flex-wrap gap-2">
              {auth.can("catalogue:edit") ? (
                <Button disabled={mut.isPending} onClick={() => mut.mutate({ action: "update_details", product_id: editing.id, title: editing.title, description: editing.description })}>
                  Save Permitted Changes
                </Button>
              ) : null}
              {auth.can("catalogue:publish") && editing.listing_status !== "published" ? (
                <Button variant="secondary" onClick={() => mut.mutate({ action: "set_status", product_id: editing.id, listing_status: "published" })}>Publish</Button>
              ) : null}
              {auth.can("catalogue:archive") && editing.listing_status !== "archived" ? (
                <Button variant="danger" onClick={() => mut.mutate({ action: "set_status", product_id: editing.id, listing_status: "archived" })}>Archive</Button>
              ) : null}
              <Button variant="ghost" onClick={() => setEditing(null)}>Close</Button>
            </div>
            <div className="border-t border-[var(--subtle-border)] pt-3 flex flex-wrap gap-2 items-end">
              <div className="flex-1 min-w-[220px]">
                <Input id="sp-corr" label="Correction Request Note" value={correctionReason} onChange={(e) => setCorrectionReason(e.target.value)} placeholder="Describe price/tax/content issue for Manager/Owner" />
              </div>
              <Button variant="secondary" onClick={() => mut.mutate({ action: "request_correction", product_id: editing.id, title: editing.title, reason: correctionReason })}>
                Submit Correction Request
              </Button>
            </div>
          </div>
        </Card>
      ) : null}

      {rows.length === 0 ? (
        <EmptyState title="No products found" />
      ) : (
        <div className="grid grid-cols-1 gap-4">
          {rows.map((p) => (
            <Card key={p.id}>
              <div className="flex flex-wrap items-start justify-between gap-3">
                <div>
                  <p className="font-semibold text-sm">{p.title} <Badge tone="neutral">{p.listing_status}</Badge></p>
                  <p className="text-xs text-[var(--muted-text)]">{p.brand_name} • {p.department} • {p.product_type_name}</p>
                </div>
                <Button variant="secondary" onClick={() => setEditing(p)}>Inspect / Edit</Button>
              </div>
              <div className="mt-3 overflow-x-auto">
                <table className="w-full text-left text-xs">
                  <thead className="border-b border-[var(--subtle-border)] text-[var(--muted-text)]">
                    <tr><th className="py-1.5">SKU</th><th className="py-1.5">Variant</th><th className="py-1.5">MRP / Selling</th>{can_view_cost ? <th className="py-1.5">Supplier Cost</th> : null}</tr>
                  </thead>
                  <tbody className="divide-y divide-[var(--subtle-border)]">
                    {(p.variants || []).map((v) => (
                      <tr key={v.id}>
                        <td className="py-1.5 font-mono">{v.sku}</td>
                        <td className="py-1.5">{v.color_name} {v.size_label ? `• ${v.size_label}` : ""}</td>
                        <td className="py-1.5 tabular-nums">{formatInr(v.mrp_paise)} / <strong>{formatInr(v.selling_price_paise)}</strong></td>
                        {can_view_cost ? <td className="py-1.5 tabular-nums">{v.cost_paise ? formatInr(v.cost_paise) : "—"}</td> : null}
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </Card>
          ))}
        </div>
      )}
    </div>
  );
}
