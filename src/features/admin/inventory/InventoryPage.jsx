import { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { ArrowLeftRight, PackageCheck, SlidersHorizontal } from "lucide-react";
import {
  Badge,
  Button,
  Card,
  EmptyState,
  ErrorState,
  Input,
  Modal,
  PageHeader,
  Select,
} from "../../../components/ui/Primitives.jsx";
import { callRpc, requireClient, runQuery } from "../../../services/adminApi.js";
import { formatInrFromPaise, inrToPaise } from "../../../lib/money.js";
import { stockAdjustmentSchema, stockTransferSchema } from "../../../lib/validators.js";
import { useAuth } from "../../../app/AuthContext.jsx";

export function InventoryPage() {
  const auth = useAuth();
  const qc = useQueryClient();
  const [tab, setTab] = useState("balances");
  const [opError, setOpError] = useState("");

  const [adjustModal, setAdjustModal] = useState(false);
  const [adjustForm, setAdjustForm] = useState({ variant_id: "", location_id: "", qty_delta: 0, reason: "" });

  const [transferModal, setTransferModal] = useState(false);
  const [transferForm, setTransferForm] = useState({
    variant_id: "",
    from_location_id: "",
    to_location_id: "",
    qty: 1,
    reason: "",
  });

  const [supplierForm, setSupplierForm] = useState({ name: "", contact_name: "", phone: "", city: "" });
  const [poForm, setPoForm] = useState({ po_number: "", supplier_id: "", location_id: "", variant_id: "", qty: 10, unit_cost_inr: 2000 });

  const invQuery = useQuery({
    queryKey: ["admin-inventory"],
    queryFn: async () => {
      const sb = requireClient();
      const [balances, movements, locations, variants, suppliers, purchases, purchaseItems] = await Promise.all([
        runQuery(sb.from("inventory_balances").select("*, variants(sku, color_name, size_label, products(title)), stock_locations(code, name)").order("updated_at", { ascending: false })),
        runQuery(sb.from("inventory_movements").select("*, variants(sku), stock_locations(code)").order("created_at", { ascending: false }).limit(100)),
        runQuery(sb.from("stock_locations").select("*").order("code")),
        runQuery(sb.from("variants").select("id, sku, color_name, size_label, products(title)").order("sku")),
        runQuery(sb.from("suppliers").select("*").order("name")),
        runQuery(sb.from("purchases").select("*, suppliers(name), stock_locations(code)").order("created_at", { ascending: false })),
        runQuery(sb.from("purchase_items").select("*, variants(sku)")),
      ]);
      return { balances, movements, locations, variants, suppliers, purchases, purchaseItems };
    },
  });

  const adjustMutation = useMutation({
    mutationFn: (payload) => callRpc("admin_adjust_stock", payload),
    onSuccess: () => {
      setOpError("");
      setAdjustModal(false);
      qc.invalidateQueries({ queryKey: ["admin-inventory"] });
    },
    onError: (err) => setOpError(err.message),
  });

  const transferMutation = useMutation({
    mutationFn: (payload) => callRpc("admin_transfer_stock", payload),
    onSuccess: () => {
      setOpError("");
      setTransferModal(false);
      qc.invalidateQueries({ queryKey: ["admin-inventory"] });
    },
    onError: (err) => setOpError(err.message),
  });

  const receivePoMutation = useMutation({
    mutationFn: (payload) => callRpc("admin_receive_purchase", payload),
    onSuccess: () => {
      setOpError("");
      qc.invalidateQueries({ queryKey: ["admin-inventory"] });
    },
    onError: (err) => setOpError(err.message),
  });

  const addSupplierMutation = useMutation({
    mutationFn: async (values) => {
      const sb = requireClient();
      return runQuery(sb.from("suppliers").insert(values));
    },
    onSuccess: () => {
      setSupplierForm({ name: "", contact_name: "", phone: "", city: "" });
      qc.invalidateQueries({ queryKey: ["admin-inventory"] });
    },
    onError: (err) => setOpError(err.message),
  });

  const createPoMutation = useMutation({
    mutationFn: async (values) => {
      const sb = requireClient();
      const unitCost = inrToPaise(values.unit_cost_inr);
      const qty = Number(values.qty);
      const po = await runQuery(
        sb
          .from("purchases")
          .insert({
            po_number: values.po_number,
            supplier_id: values.supplier_id,
            location_id: values.location_id,
            status: "ordered",
            total_cost_paise: unitCost * qty,
            created_by: auth.profile?.id,
          })
          .select()
          .single()
      );
      await runQuery(
        sb.from("purchase_items").insert({
          purchase_id: po.id,
          variant_id: values.variant_id,
          ordered_qty: qty,
          unit_cost_paise: unitCost,
        })
      );
    },
    onSuccess: () => {
      setPoForm({ ...poForm, po_number: "" });
      qc.invalidateQueries({ queryKey: ["admin-inventory"] });
    },
    onError: (err) => setOpError(err.message),
  });

  if (invQuery.isLoading) return <p className="text-sm text-[var(--muted-text)]">Loading inventory & suppliers...</p>;
  if (invQuery.isError) return <ErrorState message={invQuery.error.message} onRetry={invQuery.refetch} />;

  const { balances, movements, locations, variants, suppliers, purchases, purchaseItems } = invQuery.data;

  function submitAdjust(e) {
    e.preventDefault();
    setOpError("");
    const parsed = stockAdjustmentSchema.safeParse(adjustForm);
    if (!parsed.success) {
      setOpError(parsed.error.issues[0].message);
      return;
    }
    adjustMutation.mutate({
      p_variant_id: parsed.data.variant_id,
      p_location_id: parsed.data.location_id,
      p_qty_delta: parsed.data.qty_delta,
      p_reason: parsed.data.reason,
      p_idempotency_key: `adj-${Date.now()}-${Math.random().toString(36).slice(2, 8)}`,
    });
  }

  function submitTransfer(e) {
    e.preventDefault();
    setOpError("");
    const parsed = stockTransferSchema.safeParse(transferForm);
    if (!parsed.success) {
      setOpError(parsed.error.issues[0].message);
      return;
    }
    transferMutation.mutate({
      p_variant_id: parsed.data.variant_id,
      p_from_location_id: parsed.data.from_location_id,
      p_to_location_id: parsed.data.to_location_id,
      p_qty: parsed.data.qty,
      p_reason: parsed.data.reason,
      p_idempotency_key: `trf-${Date.now()}-${Math.random().toString(36).slice(2, 8)}`,
    });
  }

  return (
    <div className="space-y-6">
      <PageHeader
        breadcrumb="Module D • Suppliers & Inventory"
        title="Inventory Ledger, Suppliers & POs"
        description="No direct stock counter edits: every balance update executes via row-locked PostgreSQL RPCs and writes to the immutable movement ledger."
        actions={
          <>
            <Button variant="secondary" onClick={() => setTransferModal(true)} disabled={!auth.can("inventory:write")}>
              <ArrowLeftRight className="h-4 w-4" aria-hidden="true" /> Transfer Stock
            </Button>
            <Button onClick={() => setAdjustModal(true)} disabled={!auth.can("inventory:write")}>
              <SlidersHorizontal className="h-4 w-4" aria-hidden="true" /> Adjust Stock
            </Button>
          </>
        }
      />

      {opError ? <ErrorState message={opError} /> : null}

      <div className="flex flex-wrap gap-2 border-b border-[var(--subtle-border)] pb-3">
        {[
          { id: "balances", label: `Balances (${balances.length})` },
          { id: "movements", label: `Movement Ledger (${movements.length})` },
          { id: "purchases", label: `Purchase Orders (${purchases.length})` },
          { id: "suppliers", label: `Suppliers (${suppliers.length})` },
        ].map((t) => (
          <Button key={t.id} size="sm" variant={tab === t.id ? "primary" : "secondary"} onClick={() => setTab(t.id)}>
            {t.label}
          </Button>
        ))}
      </div>

      {tab === "balances" ? (
        <Card>
          {balances.length === 0 ? (
            <EmptyState title="No inventory balances yet" />
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full text-left text-sm">
                <thead>
                  <tr className="border-b border-[var(--subtle-border)] text-xs uppercase text-[var(--muted-text)]">
                    <th className="py-3 pr-4">SKU / Product</th>
                    <th className="py-3 pr-4">Location</th>
                    <th className="py-3 pr-4">On Hand</th>
                    <th className="py-3 pr-4">Reserved</th>
                    <th className="py-3 pr-4">Available</th>
                    <th className="py-3">Status</th>
                  </tr>
                </thead>
                <tbody>
                  {balances.map((b) => {
                    const avail = b.on_hand_qty - b.reserved_qty;
                    const isLow = avail <= b.low_stock_threshold;
                    return (
                      <tr key={b.id} className="border-b border-[var(--subtle-border)]">
                        <td className="py-3 pr-4">
                          <p className="font-mono text-xs font-semibold">{b.variants?.sku}</p>
                          <p className="text-xs text-[var(--muted-text)]">{b.variants?.products?.title}</p>
                        </td>
                        <td className="py-3 pr-4 text-xs">{b.stock_locations?.code}</td>
                        <td className="py-3 pr-4 tabular-nums">{b.on_hand_qty}</td>
                        <td className="py-3 pr-4 tabular-nums">{b.reserved_qty}</td>
                        <td className="py-3 pr-4 font-semibold tabular-nums">{avail}</td>
                        <td className="py-3">
                          <Badge tone={avail <= 0 ? "error" : isLow ? "warning" : "success"}>
                            {avail <= 0 ? "Out of stock" : isLow ? `Low (≤${b.low_stock_threshold})` : "Healthy"}
                          </Badge>
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
            </div>
          )}
        </Card>
      ) : null}

      {tab === "movements" ? (
        <Card title="Append-Only Inventory Movements">
          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead>
                <tr className="border-b border-[var(--subtle-border)] uppercase text-[var(--muted-text)]">
                  <th className="py-2 pr-3">When</th>
                  <th className="py-2 pr-3">SKU</th>
                  <th className="py-2 pr-3">Location</th>
                  <th className="py-2 pr-3">Type</th>
                  <th className="py-2 pr-3">Delta</th>
                  <th className="py-2">Reason</th>
                </tr>
              </thead>
              <tbody>
                {movements.map((m) => (
                  <tr key={m.id} className="border-b border-[var(--subtle-border)]">
                    <td className="py-2 pr-3">{new Date(m.created_at).toLocaleString("en-IN")}</td>
                    <td className="py-2 pr-3 font-mono">{m.variants?.sku}</td>
                    <td className="py-2 pr-3">{m.stock_locations?.code}</td>
                    <td className="py-2 pr-3"><Badge>{m.movement_type}</Badge></td>
                    <td className="py-2 pr-3 font-semibold tabular-nums">{m.qty_delta > 0 ? `+${m.qty_delta}` : m.qty_delta}</td>
                    <td className="py-2">{m.reason}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </Card>
      ) : null}

      {tab === "purchases" ? (
        <div className="space-y-6">
          <Card title="Create Purchase Order">
            <form
              onSubmit={(e) => {
                e.preventDefault();
                createPoMutation.mutate(poForm);
              }}
              className="grid grid-cols-1 sm:grid-cols-3 lg:grid-cols-6 gap-3 items-end"
            >
              <Input label="PO Number" required value={poForm.po_number} onChange={(e) => setPoForm({ ...poForm, po_number: e.target.value })} />
              <Select label="Supplier" required value={poForm.supplier_id} onChange={(e) => setPoForm({ ...poForm, supplier_id: e.target.value })}>
                <option value="">Select...</option>
                {suppliers.map((s) => <option key={s.id} value={s.id}>{s.name}</option>)}
              </Select>
              <Select label="Location" required value={poForm.location_id} onChange={(e) => setPoForm({ ...poForm, location_id: e.target.value })}>
                <option value="">Select...</option>
                {locations.map((l) => <option key={l.id} value={l.id}>{l.code}</option>)}
              </Select>
              <Select label="Variant SKU" required value={poForm.variant_id} onChange={(e) => setPoForm({ ...poForm, variant_id: e.target.value })}>
                <option value="">Select...</option>
                {variants.map((v) => <option key={v.id} value={v.id}>{v.sku}</option>)}
              </Select>
              <Input label="Qty & Cost (INR)" type="number" value={poForm.qty} onChange={(e) => setPoForm({ ...poForm, qty: e.target.value })} />
              <Button type="submit" disabled={!auth.can("inventory:write") || createPoMutation.isPending}>
                Create PO
              </Button>
            </form>
          </Card>

          <Card title="Purchase Orders & Partial Receipts">
            {purchases.length === 0 ? (
              <EmptyState title="No purchase orders recorded" />
            ) : (
              <div className="space-y-3">
                {purchases.map((po) => {
                  const items = purchaseItems.filter((pi) => pi.purchase_id === po.id);
                  const pendingItems = items.filter((pi) => pi.received_qty < pi.ordered_qty);
                  return (
                    <div key={po.id} className="rounded-xl border border-[var(--subtle-border)] p-4 flex flex-wrap items-center justify-between gap-3">
                      <div>
                        <p className="font-semibold">{po.po_number} • {po.suppliers?.name}</p>
                        <p className="text-xs text-[var(--muted-text)]">
                          Location: {po.stock_locations?.code} • Total: {formatInrFromPaise(po.total_cost_paise)} • Status: {po.status}
                        </p>
                        <p className="text-xs font-mono mt-1">
                          {items.map((i) => `${i.variants?.sku}: ${i.received_qty}/${i.ordered_qty} received`).join(" | ")}
                        </p>
                      </div>
                      {pendingItems.length > 0 ? (
                        <Button
                          size="sm"
                          disabled={!auth.can("inventory:write") || receivePoMutation.isPending}
                          onClick={() =>
                            receivePoMutation.mutate({
                              p_purchase_id: po.id,
                              p_items: pendingItems.map((i) => ({ variant_id: i.variant_id, qty: i.ordered_qty - i.received_qty })),
                              p_notes: "Full/remaining receipt via Admin",
                              p_idempotency_key: `rcpt-${po.id}-${Date.now()}`,
                            })
                          }
                        >
                          <PackageCheck className="h-4 w-4" aria-hidden="true" /> Receive Remaining
                        </Button>
                      ) : null}
                    </div>
                  );
                })}
              </div>
            )}
          </Card>
        </div>
      ) : null}

      {tab === "suppliers" ? (
        <Card title="Suppliers / Dealers">
          <form
            onSubmit={(e) => {
              e.preventDefault();
              addSupplierMutation.mutate(supplierForm);
            }}
            className="mb-4 grid grid-cols-1 sm:grid-cols-5 gap-2 items-end"
          >
            <Input label="Supplier Name" required value={supplierForm.name} onChange={(e) => setSupplierForm({ ...supplierForm, name: e.target.value })} />
            <Input label="Contact" value={supplierForm.contact_name} onChange={(e) => setSupplierForm({ ...supplierForm, contact_name: e.target.value })} />
            <Input label="Phone" value={supplierForm.phone} onChange={(e) => setSupplierForm({ ...supplierForm, phone: e.target.value })} />
            <Input label="City" value={supplierForm.city} onChange={(e) => setSupplierForm({ ...supplierForm, city: e.target.value })} />
            <Button type="submit" disabled={!auth.can("inventory:write")}>Add Supplier</Button>
          </form>
          <ul className="divide-y divide-[var(--subtle-border)] text-sm">
            {suppliers.map((s) => (
              <li key={s.id} className="py-2 flex justify-between">
                <span>{s.name} ({s.city || "—"})</span>
                <span className="text-xs text-[var(--muted-text)]">{s.contact_name} • {s.phone}</span>
              </li>
            ))}
          </ul>
        </Card>
      ) : null}

      <Modal open={adjustModal} onClose={() => setAdjustModal(false)} title="Atomic Stock Adjustment">
        <form onSubmit={submitAdjust} className="space-y-4">
          <Select label="Variant" value={adjustForm.variant_id} onChange={(e) => setAdjustForm({ ...adjustForm, variant_id: e.target.value })}>
            <option value="">Select SKU...</option>
            {variants.map((v) => <option key={v.id} value={v.id}>{v.sku} — {v.products?.title}</option>)}
          </Select>
          <Select label="Location" value={adjustForm.location_id} onChange={(e) => setAdjustForm({ ...adjustForm, location_id: e.target.value })}>
            <option value="">Select location...</option>
            {locations.map((l) => <option key={l.id} value={l.id}>{l.code} — {l.name}</option>)}
          </Select>
          <Input label="Quantity Delta (+/-)" type="number" value={adjustForm.qty_delta} onChange={(e) => setAdjustForm({ ...adjustForm, qty_delta: e.target.value })} />
          <Input label="Audit Reason (Required)" value={adjustForm.reason} onChange={(e) => setAdjustForm({ ...adjustForm, reason: e.target.value })} />
          <div className="flex justify-end gap-2">
            <Button variant="secondary" onClick={() => setAdjustModal(false)}>Cancel</Button>
            <Button type="submit" disabled={adjustMutation.isPending}>Commit Adjustment</Button>
          </div>
        </form>
      </Modal>

      <Modal open={transferModal} onClose={() => setTransferModal(false)} title="Atomic Stock Transfer">
        <form onSubmit={submitTransfer} className="space-y-4">
          <Select label="Variant" value={transferForm.variant_id} onChange={(e) => setTransferForm({ ...transferForm, variant_id: e.target.value })}>
            <option value="">Select SKU...</option>
            {variants.map((v) => <option key={v.id} value={v.id}>{v.sku}</option>)}
          </Select>
          <Select label="From Location" value={transferForm.from_location_id} onChange={(e) => setTransferForm({ ...transferForm, from_location_id: e.target.value })}>
            <option value="">Select source...</option>
            {locations.map((l) => <option key={l.id} value={l.id}>{l.code}</option>)}
          </Select>
          <Select label="To Location" value={transferForm.to_location_id} onChange={(e) => setTransferForm({ ...transferForm, to_location_id: e.target.value })}>
            <option value="">Select destination...</option>
            {locations.map((l) => <option key={l.id} value={l.id}>{l.code}</option>)}
          </Select>
          <Input label="Quantity" type="number" min={1} value={transferForm.qty} onChange={(e) => setTransferForm({ ...transferForm, qty: e.target.value })} />
          <Input label="Transfer Reason" value={transferForm.reason} onChange={(e) => setTransferForm({ ...transferForm, reason: e.target.value })} />
          <div className="flex justify-end gap-2">
            <Button variant="secondary" onClick={() => setTransferModal(false)}>Cancel</Button>
            <Button type="submit" disabled={transferMutation.isPending}>Transfer Stock</Button>
          </div>
        </form>
      </Modal>
    </div>
  );
}
