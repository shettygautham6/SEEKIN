import { useState } from "react";
import { Link } from "react-router-dom";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Badge, Button, Card, EmptyState, ErrorState, Input, PageHeader, Select } from "../../../components/ui/Primitives.jsx";
import { executeStaffInventoryOp, fetchStaffInventory } from "../../../services/staffApi.js";
import { callRpc } from "../../../services/adminApi.js";
import { useAuth } from "../../../app/AuthContext.jsx";

export function StaffInventoryPage({ initialTab = "stock" }) {
  const auth = useAuth();
  const qc = useQueryClient();
  const [tab, setTab] = useState(initialTab);
  const [opType, setOpType] = useState("adjust");
  const [variantId, setVariantId] = useState("");
  const [locationId, setLocationId] = useState("");
  const [toLocationId, setToLocationId] = useState("");
  const [qtyDelta, setQtyDelta] = useState("1");
  const [reason, setReason] = useState("");
  const [receivingLocations, setReceivingLocations] = useState({});
  const [err, setErr] = useState("");
  const [msg, setMsg] = useState("");

  const invQ = useQuery({ queryKey: ["staff-inventory"], queryFn: () => fetchStaffInventory({}) });

  const opMut = useMutation({
    mutationFn: () =>
      executeStaffInventoryOp({
        operation: opType,
        variant_id: variantId,
        location_id: locationId,
        to_location_id: opType === "transfer" ? toLocationId : null,
        qty_delta: opType === "damage" ? -Math.abs(Number(qtyDelta)) : Number(qtyDelta),
        reason,
        idempotency_key: `stf-inv-${Date.now()}`,
      }),
    onSuccess: () => {
      setErr("");
      setMsg("Inventory ledger updated atomically.");
      setReason("");
      qc.invalidateQueries({ queryKey: ["staff-inventory"] });
    },
    onError: (e) => setErr(e.message),
  });

  const receiveMut = useMutation({
    mutationFn: ({ poId, locId, items }) =>
      callRpc("admin_receive_purchase", {
        p_purchase_id: poId,
        p_location_id: locId,
        p_items: items,
        p_notes: "Received via Staff Inventory Receiving",
        p_idempotency_key: `stf-po-${poId}-${Date.now()}`,
      }),
    onSuccess: () => {
      setErr("");
      setMsg("Purchase order receipt posted to stock balances.");
      qc.invalidateQueries({ queryKey: ["staff-inventory"] });
    },
    onError: (e) => setErr(e.message),
  });

  if (invQ.isLoading) return <p className="text-sm text-[var(--muted-text)]">Loading inventory balances...</p>;
  if (invQ.isError) return <ErrorState message={invQ.error.message} onRetry={invQ.refetch} />;

  const { balances = [], movements = [], purchases = [], locations = [], location_scoped } = invQ.data || {};
  const lowCount = balances.filter((b) => b.available_qty <= b.low_stock_threshold).length;
  const canReceive = auth.can("inventory:receive") && auth.can("inventory:write") && !location_scoped;

  return (
    <div className="space-y-6">
      <PageHeader
        breadcrumb="Staff Warehouse Operations"
        title="Inventory Balances, Movements & Receiving"
        description={location_scoped ? "Restricted to your assigned warehouse stock locations." : "All stock mutations execute inside locked PostgreSQL RPCs preventing negative stock."}
      />

      {err ? <ErrorState message={err} /> : null}
      {msg ? <p className="rounded-lg border border-emerald-500/30 bg-emerald-500/10 p-3 text-xs text-[var(--success)]">{msg}</p> : null}

      <div className="flex flex-wrap gap-2 border-b border-[var(--subtle-border)] pb-3">
        {[
          { key: "stock", label: `Stock Overview (${balances.length} / ${lowCount} Low)`, to: "/staff/inventory" },
          { key: "movements", label: `Movement History (${movements.length})`, to: "/staff/inventory/movements" },
          { key: "receiving", label: `PO Receiving (${purchases.filter((p) => p.status !== "received").length})`, to: "/staff/inventory/receiving" },
        ].map((t) => (
          <Link
            key={t.key}
            to={t.to}
            onClick={() => setTab(t.key)}
            className={`inline-flex min-h-[40px] items-center rounded-lg px-3 text-xs font-semibold ${
              tab === t.key ? "bg-[var(--ink)] text-[var(--ink-inverse)]" : "border border-[var(--subtle-border)] text-[var(--muted-text)]"
            }`}
          >
            {t.label}
          </Link>
        ))}
      </div>

      {tab === "stock" ? (
        <div className="space-y-6">
          {(auth.can("inventory:adjust") || auth.can("inventory:transfer")) ? (
            <Card title="Record Atomic Stock Operation">
              <form
                onSubmit={(e) => {
                  e.preventDefault();
                  opMut.mutate();
                }}
                className="grid grid-cols-1 md:grid-cols-3 gap-3 items-end"
              >
                <Select id="inv-op" label="Operation" value={opType} onChange={(e) => setOpType(e.target.value)}>
                  {auth.can("inventory:adjust") ? (
                    <>
                      <option value="adjust">Stock Adjustment (+/-)</option>
                      <option value="physical_count">Physical Count Discrepancy</option>
                      <option value="damage">Report Damaged Stock (-)</option>
                    </>
                  ) : null}
                  {auth.can("inventory:transfer") ? <option value="transfer">Location Transfer</option> : null}
                </Select>

                <Select id="inv-var" label="SKU / Variant" required value={variantId} onChange={(e) => setVariantId(e.target.value)}>
                  <option value="">Select variant...</option>
                  {balances.map((b) => (
                    <option key={`${b.variant_id}-${b.location_id}`} value={b.variant_id}>
                      {b.sku} — {b.product_title} ({b.location_code}: {b.available_qty})
                    </option>
                  ))}
                </Select>

                <Select id="inv-loc" label={opType === "transfer" ? "Source Location" : "Location"} required value={locationId} onChange={(e) => setLocationId(e.target.value)}>
                  <option value="">Select location...</option>
                  {locations.map((l) => <option key={l.id} value={l.id}>{l.name} ({l.code})</option>)}
                </Select>

                {opType === "transfer" ? (
                  <Select id="inv-toloc" label="Destination Location" required value={toLocationId} onChange={(e) => setToLocationId(e.target.value)}>
                    <option value="">Select destination...</option>
                    {locations.map((l) => <option key={l.id} value={l.id}>{l.name} ({l.code})</option>)}
                  </Select>
                ) : null}

                <Input id="inv-qty" label="Quantity" type="number" required value={qtyDelta} onChange={(e) => setQtyDelta(e.target.value)} />
                <Input id="inv-reason" label="Audit Reason (min 3 chars)" required value={reason} onChange={(e) => setReason(e.target.value)} placeholder="e.g. Cycle count verified" />
                <Button type="submit" disabled={opMut.isPending}>{opMut.isPending ? "Posting..." : "Post Stock Movement"}</Button>
              </form>
            </Card>
          ) : null}

          <Card title="Current Stock Balances">
            <div className="overflow-x-auto">
              <table className="w-full text-left text-xs">
                <thead className="border-b border-[var(--subtle-border)] text-[var(--muted-text)]">
                  <tr><th className="py-2">SKU</th><th className="py-2">Product</th><th className="py-2">Location</th><th className="py-2">On Hand / Reserved</th><th className="py-2">Available</th></tr>
                </thead>
                <tbody className="divide-y divide-[var(--subtle-border)]">
                  {balances.map((b) => (
                    <tr key={b.id}>
                      <td className="py-2 font-mono">{b.sku}</td>
                      <td className="py-2">{b.product_title} ({b.color_name} {b.size_label || ""})</td>
                      <td className="py-2">{b.location_name}</td>
                      <td className="py-2 tabular-nums">{b.on_hand_qty} / {b.reserved_qty}</td>
                      <td className="py-2 tabular-nums">
                        <Badge tone={b.available_qty <= 0 ? "danger" : b.available_qty <= b.low_stock_threshold ? "warning" : "success"}>
                          {b.available_qty}
                        </Badge>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </Card>
        </div>
      ) : null}

      {tab === "movements" ? (
        <Card title="Immutable Stock Movement Ledger">
          {movements.length === 0 ? <EmptyState title="No movements recorded" /> : (
            <div className="overflow-x-auto">
              <table className="w-full text-left text-xs">
                <thead className="border-b border-[var(--subtle-border)] text-[var(--muted-text)]">
                  <tr><th className="py-2">Date</th><th className="py-2">SKU</th><th className="py-2">Type</th><th className="py-2">Delta</th><th className="py-2">Location</th><th className="py-2">Reason</th></tr>
                </thead>
                <tbody className="divide-y divide-[var(--subtle-border)]">
                  {movements.map((m) => (
                    <tr key={m.id}>
                      <td className="py-2 tabular-nums">{new Date(m.created_at).toLocaleString()}</td>
                      <td className="py-2 font-mono">{m.sku}</td>
                      <td className="py-2">{m.movement_type}</td>
                      <td className={`py-2 font-bold tabular-nums ${m.qty_delta > 0 ? "text-[var(--success)]" : "text-[var(--danger)]"}`}>
                        {m.qty_delta > 0 ? `+${m.qty_delta}` : m.qty_delta}
                      </td>
                      <td className="py-2">{m.location_name}</td>
                      <td className="py-2 text-[var(--muted-text)]">{m.reason}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </Card>
      ) : null}

      {tab === "receiving" ? (
        <Card title="Incoming Purchase Orders (Stock Receiving)">
          {location_scoped && auth.can("inventory:receive") && (
            <p className="mb-4 text-sm text-[var(--muted-text)]">An authorized unscoped operator must post these receipts. Staff location checks for receiving are pending.</p>
          )}
          {purchases.length === 0 ? <EmptyState title="No open purchase orders" /> : (
            <div className="space-y-3 text-xs">
              {purchases.map((po) => {
                const pendingItems = (po.items || [])
                  .filter((i) => i.ordered_qty > i.received_qty)
                  .map((i) => ({ variant_id: i.variant_id, qty_received: i.ordered_qty - i.received_qty }));
                return (
                  <div key={po.id} className="rounded-xl border border-[var(--subtle-border)] p-4 flex flex-wrap items-center justify-between gap-3">
                    <div>
                      <p className="font-mono font-semibold">{po.po_number} <Badge tone={po.status === "received" ? "success" : "warning"}>{po.status}</Badge></p>
                      <p className="text-[var(--muted-text)]">Supplier: {po.supplier_name || "—"} • {po.items?.length || 0} line(s)</p>
                    </div>
                    {canReceive && pendingItems.length > 0 && locations.length > 0 ? (
                      <form className="flex flex-wrap items-end gap-2" onSubmit={(event) => {
                        event.preventDefault();
                        const location = locations.find((item) => item.id === receivingLocations[po.id]);
                        if (location && !receiveMut.isPending) receiveMut.mutate({ poId: po.id, locId: location.id, items: pendingItems });
                      }}>
                        <Select label={`Receiving location for ${po.po_number}`} value={receivingLocations[po.id] || ""}
                          required onChange={(event) => setReceivingLocations({ ...receivingLocations, [po.id]: event.target.value })}>
                          <option value="">Select location</option>
                          {locations.map((location) => <option value={location.id} key={location.id}>{location.code} · {location.name}</option>)}
                        </Select>
                        <Button type="submit" variant="secondary" disabled={receiveMut.isPending || !receivingLocations[po.id]}>
                          Receive remaining
                        </Button>
                      </form>
                    ) : null}
                  </div>
                );
              })}
            </div>
          )}
        </Card>
      ) : null}
    </div>
  );
}
