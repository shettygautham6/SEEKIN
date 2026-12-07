import { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Download, FileText, Plus, RotateCcw } from "lucide-react";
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
import { callRpc, getPrivateSignedUrl, requireClient, runQuery } from "../../../services/adminApi.js";
import { formatInrFromPaise, inrToPaise } from "../../../lib/money.js";
import { triggerRazorpayRefundViaEdge } from "../../../lib/razorpayTest.js";
import { downloadOrderReceiptPdf } from "../../../lib/receiptPdf.js";
import { inspectSettingsReadiness } from "../../../lib/settingsConfig.js";
import { isValidStateTransition } from "../../../lib/validators.js";
import { useAuth } from "../../../app/AuthContext.jsx";

export function OrdersPage() {
  const auth = useAuth();
  const qc = useQueryClient();
  const [tab, setTab] = useState("orders");
  const [opError, setOpError] = useState("");
  const [selectedOrder, setSelectedOrder] = useState(null);
  const [demoModal, setDemoModal] = useState(false);
  const [invoicePreview, setInvoicePreview] = useState(null);

  const [demoForm, setDemoForm] = useState({
    customer_id: "",
    location_id: "",
    variant_id: "",
    qty: 1,
    channel: "manual_admin",
    payment_method: "cod",
    tax_rate_bps: 1200,
    is_intra_state: true,
    recipient_name: "Demo Walk-in Buyer",
    phone: "9000000003",
    line1: "12 Church Street (Demo)",
    city: "Bengaluru",
    state: "Karnataka",
    pincode: "560001",
  });

  const [refundAmountInr, setRefundAmountInr] = useState("");
  const [refundReason, setRefundReason] = useState("");
  const [upiFilter, setUpiFilter] = useState("pending_verification");
  const [upiInputs, setUpiInputs] = useState({});

  const ordersQuery = useQuery({
    queryKey: ["admin-orders"],
    queryFn: async () => {
      const sb = requireClient();
      const [orders, orderItems, payments, refunds, returns, invoices, customers, locations, variants, settings, manualSubmissions, reconciliations] =
        await Promise.all([
          runQuery(sb.from("orders").select("*, customers(full_name, email)").order("created_at", { ascending: false })),
          runQuery(sb.from("order_items").select("*")),
          runQuery(sb.from("payment_records").select("*").order("recorded_at", { ascending: false })),
          runQuery(sb.from("refunds").select("*").order("created_at", { ascending: false })),
          runQuery(sb.from("returns").select("*, orders(order_number), return_items(*, order_items(sku_snapshot))").order("created_at", { ascending: false })),
          runQuery(sb.from("invoices").select("*, invoice_items(*)").order("issued_at", { ascending: false })),
          runQuery(sb.from("customers").select("id, full_name, email").order("full_name")),
          runQuery(sb.from("stock_locations").select("id, code, name").order("code")),
          runQuery(sb.from("variants").select("id, sku, selling_price_paise, products(title)").eq("is_active", true).order("sku")),
          runQuery(sb.from("settings").select("key, is_configured")),
          runQuery(sb.from("manual_payment_submissions").select("*, orders(order_number, total_paise), customers(full_name, email)").order("submitted_at", { ascending: false })),
          runQuery(sb.from("reconciliation_records").select("*").order("reconciled_at", { ascending: false })),
        ]);
      return { orders, orderItems, payments, refunds, returns, invoices, customers, locations, variants, settings, manualSubmissions, reconciliations };
    },
  });

  const createOrderMutation = useMutation({
    mutationFn: (payload) => callRpc("admin_create_demo_order", { p_payload: payload }),
    onSuccess: () => {
      setOpError("");
      setDemoModal(false);
      qc.invalidateQueries({ queryKey: ["admin-orders"] });
    },
    onError: (err) => setOpError(err.message),
  });

  const transitionMutation = useMutation({
    mutationFn: ({ orderId, toStatus, note }) =>
      callRpc("admin_transition_order", { p_order_id: orderId, p_new_order_status: toStatus, p_note: note }),
    onSuccess: () => {
      setOpError("");
      setSelectedOrder(null);
      qc.invalidateQueries({ queryKey: ["admin-orders"] });
    },
    onError: (err) => setOpError(err.message),
  });

  const refundMutation = useMutation({
    mutationFn: (payload) => callRpc("admin_record_refund", payload),
    onSuccess: () => {
      setOpError("");
      setRefundAmountInr("");
      setRefundReason("");
      qc.invalidateQueries({ queryKey: ["admin-orders"] });
    },
    onError: (err) => setOpError(err.message),
  });

  const processReturnMutation = useMutation({
    mutationFn: (payload) => callRpc("admin_process_return", payload),
    onSuccess: () => {
      setOpError("");
      qc.invalidateQueries({ queryKey: ["admin-orders"] });
    },
    onError: (err) => setOpError(err.message),
  });

  const verifyManualUpiMutation = useMutation({
    mutationFn: (payload) => callRpc("admin_verify_manual_payment", payload),
    onSuccess: () => {
      setOpError("");
      qc.invalidateQueries({ queryKey: ["admin-orders"] });
      qc.invalidateQueries({ queryKey: ["admin-dashboard"] });
    },
    onError: (err) => setOpError(err.message),
  });

  const razorpayRefundMutation = useMutation({
    mutationFn: (payload) => triggerRazorpayRefundViaEdge(payload),
    onSuccess: () => {
      setOpError("");
      setRefundAmountInr("");
      setRefundReason("");
      qc.invalidateQueries({ queryKey: ["admin-orders"] });
      qc.invalidateQueries({ queryKey: ["admin-dashboard"] });
    },
    onError: (err) => setOpError(err.message),
  });

  if (ordersQuery.isLoading) return <p className="text-sm text-[var(--muted-text)]">Loading orders & returns...</p>;
  if (ordersQuery.isError) return <ErrorState message={ordersQuery.error.message} onRetry={ordersQuery.refetch} />;

  const { orders, orderItems, payments, refunds, returns, invoices, customers, locations, variants, settings, manualSubmissions = [], reconciliations = [] } = ordersQuery.data;
  const pendingUpiCount = manualSubmissions.filter((s) => s.status === "pending_verification").length;
  const visibleManualSubs = upiFilter === "all" ? manualSubmissions : manualSubmissions.filter((s) => s.status === upiFilter);
  const settingsDiagnostics = inspectSettingsReadiness(settings);
  const settingsReady = settingsDiagnostics.ready;

  function submitDemoOrder(e) {
    e.preventDefault();
    setOpError("");
    createOrderMutation.mutate({
      idempotency_key: `adm-ord-${Date.now()}`,
      customer_id: demoForm.customer_id || null,
      location_id: demoForm.location_id,
      channel: demoForm.channel,
      pricing_mode: "retail",
      payment_method: demoForm.payment_method,
      payment_status: demoForm.payment_method === "cod" ? "cod_pending" : "captured",
      place_of_supply_state: demoForm.state,
      is_intra_state: demoForm.is_intra_state,
      tax_rate_bps: Number(demoForm.tax_rate_bps),
      shipping_paise: 0,
      discount_paise: 0,
      shipping_address: {
        recipient_name: demoForm.recipient_name,
        phone: demoForm.phone,
        line1: demoForm.line1,
        city: demoForm.city,
        state: demoForm.state,
        pincode: demoForm.pincode,
      },
      items: [{ variant_id: demoForm.variant_id, qty: Number(demoForm.qty) }],
    });
  }

  return (
    <div className="space-y-6">
      <PageHeader
        breadcrumb="Module F • Orders, Returns & Invoices"
        title="Orders, 7-Day Returns & DEMO Invoices"
        description="Controlled manual/demo order execution against real stock RPCs, manual refund caps, inspection restocks, and immutable DEMO invoices."
        actions={
          <Button
            onClick={() => setDemoModal(true)}
            disabled={!auth.can("orders:write") || !settingsReady}
            title={!settingsReady ? "Configure gst_config and shipping_config in Settings first" : undefined}
          >
            <Plus className="h-4 w-4" aria-hidden="true" /> Create Demo Order
          </Button>
        }
      />

      {!settingsReady ? (
        <div className="rounded-xl border border-amber-500/30 bg-amber-500/10 p-3 text-xs font-medium text-[var(--warning)] space-y-1">
          <p className="font-bold">Manual Demo Order creation is paused until required settings are confirmed:</p>
          <ul className="list-disc pl-5">
            {settingsDiagnostics.missingDetails.map((msg) => (
              <li key={msg}>{msg}</li>
            ))}
          </ul>
        </div>
      ) : null}

      {opError ? <ErrorState message={opError} /> : null}

      <div className="flex flex-wrap gap-2 border-b border-[var(--subtle-border)] pb-3">
        {[
          { id: "orders", label: `Orders (${orders.length})` },
          { id: "payments", label: `Payments & Razorpay (${payments.length})` },
          { id: "manual_upi", label: `Manual UPI Queue (${pendingUpiCount} pending)` },
          { id: "reconciliation", label: `Reconciliation (${reconciliations.length})` },
          { id: "returns", label: `Returns & Exchanges (${returns.length})` },
          { id: "invoices", label: `Invoices (${invoices.length})` },
        ].map((t) => (
          <Button key={t.id} size="sm" variant={tab === t.id ? "primary" : "secondary"} onClick={() => setTab(t.id)}>
            {t.label}
          </Button>
        ))}
      </div>

      {tab === "orders" ? (
        <Card>
          {orders.length === 0 ? (
            <EmptyState title="No orders recorded yet" />
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full text-left text-sm">
                <thead>
                  <tr className="border-b border-[var(--subtle-border)] text-xs uppercase text-[var(--muted-text)]">
                    <th className="py-3 pr-4">Order #</th>
                    <th className="py-3 pr-4">Customer / Channel</th>
                    <th className="py-3 pr-4">Order Status</th>
                    <th className="py-3 pr-4">Payment</th>
                    <th className="py-3 pr-4">Total</th>
                    <th className="py-3 text-right">Manage</th>
                  </tr>
                </thead>
                <tbody>
                  {orders.map((o) => (
                    <tr key={o.id} className="border-b border-[var(--subtle-border)]">
                      <td className="py-3 pr-4 font-mono text-xs font-semibold">
                        {o.order_number}
                        {o.is_demo_order ? <span className="ml-2"><Badge tone="accent">DEMO</Badge></span> : null}
                      </td>
                      <td className="py-3 pr-4 text-xs">
                        <p className="font-medium">{o.customers?.full_name || "Guest"}</p>
                        <p className="text-[var(--muted-text)]">{o.channel} • {o.place_of_supply_state}</p>
                      </td>
                      <td className="py-3 pr-4"><Badge>{o.order_status}</Badge></td>
                      <td className="py-3 pr-4"><Badge tone={o.payment_status === "captured" ? "success" : "warning"}>{o.payment_status}</Badge></td>
                      <td className="py-3 pr-4 font-semibold tabular-nums">{formatInrFromPaise(o.total_paise)}</td>
                      <td className="py-3 text-right">
                        <Button size="sm" variant="secondary" onClick={() => setSelectedOrder(o)}>
                          Inspect
                        </Button>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </Card>
      ) : null}

      {tab === "payments" ? (
        <Card
          title="Payments & Razorpay Transactions"
          subtitle="Tracks Razorpay Order IDs, verified payment IDs, webhook/signature verification, method details, currency, and refunded totals."
        >
          {payments.length === 0 ? (
            <EmptyState title="No payment transactions recorded yet" />
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full text-left text-sm">
                <thead>
                  <tr className="border-b border-[var(--subtle-border)] text-xs uppercase text-[var(--muted-text)]">
                    <th className="py-3 pr-4">Order / Customer</th>
                    <th className="py-3 pr-4">Gateway / Method</th>
                    <th className="py-3 pr-4">Razorpay IDs</th>
                    <th className="py-3 pr-4">Amount</th>
                    <th className="py-3 pr-4">Status / Signature</th>
                    <th className="py-3">Actions</th>
                  </tr>
                </thead>
                <tbody>
                  {payments.map((pay) => {
                    const parentOrder = orders.find((o) => o.id === pay.order_id);
                    const refundedSum = refunds
                      .filter((r) => r.payment_id === pay.id && r.status === "recorded")
                      .reduce((acc, r) => acc + r.amount_paise, 0);
                    return (
                      <tr key={pay.id} className="border-b border-[var(--subtle-border)] align-top">
                        <td className="py-3 pr-4">
                          <p className="font-mono text-xs font-bold">{parentOrder?.order_number || pay.order_id}</p>
                          <p className="text-xs text-[var(--muted-text)]">
                            {parentOrder?.customers?.full_name || "Guest"} {parentOrder?.customers?.email ? `(${parentOrder.customers.email})` : ""}
                          </p>
                          <p className="text-[11px] text-[var(--muted-text)]">{new Date(pay.recorded_at || pay.created_at).toLocaleString("en-IN")}</p>
                        </td>
                        <td className="py-3 pr-4 text-xs">
                          <p className="font-semibold uppercase">{pay.method}</p>
                          {pay.method_detail ? <p className="text-[var(--muted-text)]">{pay.method_detail}</p> : null}
                        </td>
                        <td className="py-3 pr-4 font-mono text-[11px] space-y-0.5">
                          <p>Ord: {pay.razorpay_order_id || "—"}</p>
                          <p>Pay: {pay.razorpay_payment_id || pay.provider_tx_id || "—"}</p>
                        </td>
                        <td className="py-3 pr-4 tabular-nums">
                          <p className="font-semibold">{formatInrFromPaise(pay.amount_paise)}</p>
                          <p className="text-[11px] text-[var(--muted-text)]">
                            {pay.currency || "INR"} {refundedSum > 0 ? `• Refunded ${formatInrFromPaise(refundedSum)}` : ""}
                          </p>
                        </td>
                        <td className="py-3 pr-4 space-y-1">
                          <div>
                            <Badge tone={pay.status === "captured" ? "success" : pay.status === "failed" ? "danger" : "warning"}>
                              {pay.status}
                            </Badge>
                          </div>
                          <div>
                            <Badge tone={pay.signature_verified ? "success" : "neutral"}>
                              {pay.signature_verified ? "HMAC Verified" : pay.method === "cod" ? "COD" : "Unverified/Demo"}
                            </Badge>
                          </div>
                        </td>
                        <td className="py-3">
                          {parentOrder ? (
                            <Button size="sm" variant="secondary" onClick={() => setSelectedOrder(parentOrder)}>
                              Manage / Refund
                            </Button>
                          ) : null}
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

      {tab === "manual_upi" ? (
        <Card
          title="Manual Razorpay UPI Verification Queue (§6A)"
          subtitle="Independent verification checklist: confirm recipient, captured INR amount, unused Razorpay Tx ID & timestamp before approving. Simulated demo entries are marked DEMO."
          actions={
            <Select id="upi-filter" value={upiFilter} onChange={(e) => setUpiFilter(e.target.value)}>
              <option value="pending_verification">Pending Verification ({pendingUpiCount})</option>
              <option value="verified">Verified</option>
              <option value="rejected">Rejected</option>
              <option value="expired">Expired</option>
              <option value="all">All ({manualSubmissions.length})</option>
            </Select>
          }
        >
          {visibleManualSubs.length === 0 ? (
            <EmptyState title="No manual UPI submissions in this queue" />
          ) : (
            <div className="space-y-4">
              {visibleManualSubs.map((sub) => {
                const draft = upiInputs[sub.id] || { txId: "", reason: "" };
                return (
                  <div key={sub.id} className="rounded-xl border border-[var(--subtle-border)] p-4 space-y-3 text-sm">
                    <div className="flex flex-wrap justify-between gap-3">
                      <div>
                        <p className="font-mono text-xs font-bold">
                          {sub.orders?.order_number} • Attempt #{sub.attempt_number}{" "}
                          <Badge tone={sub.is_demo ? "warning" : "accent"}>{sub.is_demo ? "DEMO SIMULATED" : "LIVE"}</Badge>{" "}
                          <Badge tone={sub.status === "verified" ? "success" : sub.status === "rejected" ? "danger" : "warning"}>
                            {sub.status}
                          </Badge>
                        </p>
                        <p className="text-xs text-[var(--muted-text)] mt-1">
                          Customer: {sub.customers?.full_name || "Guest"} ({sub.customers?.email || "—"}) • Submitted UTR:{" "}
                          <strong className="font-mono text-[var(--ink)]">{sub.submitted_utr}</strong>
                        </p>
                      </div>
                      <div className="text-right tabular-nums">
                        <p className="text-xs text-[var(--muted-text)]">Expected INR</p>
                        <p className="text-lg font-bold">{formatInrFromPaise(sub.expected_amount_paise)}</p>
                      </div>
                    </div>

                    {sub.evidence_storage_path ? (
                      <div>
                        <Button
                          size="sm"
                          variant="secondary"
                          onClick={async () => {
                            try {
                              const url = await getPrivateSignedUrl(sub.evidence_storage_path);
                              window.open(url, "_blank", "noopener,noreferrer");
                            } catch (e) {
                              setOpError(e.message);
                            }
                          }}
                        >
                          Open Signed Private Proof
                        </Button>
                      </div>
                    ) : null}

                    {sub.status === "pending_verification" ? (
                      <div className="grid grid-cols-1 md:grid-cols-4 gap-2 items-end pt-2 border-t border-[var(--subtle-border)]">
                        <Input
                          label="Verified Razorpay Tx / UTR ID"
                          placeholder="Required to approve"
                          value={draft.txId}
                          onChange={(e) =>
                            setUpiInputs((prev) => ({ ...prev, [sub.id]: { ...draft, txId: e.target.value } }))
                          }
                        />
                        <Input
                          label="Verification / Rejection Reason"
                          placeholder="Matched statement or mismatch note"
                          value={draft.reason}
                          onChange={(e) =>
                            setUpiInputs((prev) => ({ ...prev, [sub.id]: { ...draft, reason: e.target.value } }))
                          }
                        />
                        <Button
                          size="sm"
                          disabled={!auth.can("orders:write") || !draft.txId.trim() || verifyManualUpiMutation.isPending}
                          onClick={() =>
                            verifyManualUpiMutation.mutate({
                              p_submission_id: sub.id,
                              p_decision: "approve",
                              p_provider_tx_id: draft.txId.trim(),
                              p_reason: draft.reason.trim() || "Verified against Razorpay record",
                            })
                          }
                        >
                          Approve & Confirm
                        </Button>
                        <Button
                          size="sm"
                          variant="danger"
                          disabled={!auth.can("orders:write") || !draft.reason.trim() || verifyManualUpiMutation.isPending}
                          onClick={() =>
                            verifyManualUpiMutation.mutate({
                              p_submission_id: sub.id,
                              p_decision: "reject",
                              p_provider_tx_id: null,
                              p_reason: draft.reason.trim(),
                            })
                          }
                        >
                          Reject
                        </Button>
                      </div>
                    ) : (
                      <p className="text-xs text-[var(--muted-text)]">
                        Provider Tx: <span className="font-mono">{sub.provider_tx_id || "—"}</span> • Note: {sub.review_reason || "—"}
                      </p>
                    )}
                  </div>
                );
              })}
            </div>
          )}
        </Card>
      ) : null}

      {tab === "reconciliation" ? (
        <Card title="Payment & Settlement Reconciliation" subtitle="Audit ledger of expected vs settled INR amounts across demo/COD/manual UPI flows.">
          {reconciliations.length === 0 ? (
            <EmptyState title="No reconciliation entries recorded yet" />
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full text-left text-sm">
                <thead>
                  <tr className="border-b border-[var(--subtle-border)] text-xs uppercase text-[var(--muted-text)]">
                    <th className="py-3 pr-4">Source</th>
                    <th className="py-3 pr-4">Reference</th>
                    <th className="py-3 pr-4">Expected</th>
                    <th className="py-3 pr-4">Settled</th>
                    <th className="py-3 pr-4">Status</th>
                    <th className="py-3">Notes</th>
                  </tr>
                </thead>
                <tbody>
                  {reconciliations.map((rec) => (
                    <tr key={rec.id} className="border-b border-[var(--subtle-border)]">
                      <td className="py-3 pr-4 font-mono text-xs">{rec.source_type}</td>
                      <td className="py-3 pr-4 font-mono text-xs">{rec.reference_id}</td>
                      <td className="py-3 pr-4 tabular-nums">{formatInrFromPaise(rec.expected_paise)}</td>
                      <td className="py-3 pr-4 tabular-nums font-semibold">{formatInrFromPaise(rec.settled_paise)}</td>
                      <td className="py-3 pr-4">
                        <Badge tone={rec.status === "matched" ? "success" : rec.status === "discrepancy" ? "danger" : "warning"}>
                          {rec.status}
                        </Badge>
                      </td>
                      <td className="py-3 text-xs text-[var(--muted-text)]">{rec.notes || "—"}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </Card>
      ) : null}

      {tab === "returns" ? (
        <Card title="7-Day Return & Exchange Requests">
          {returns.length === 0 ? (
            <EmptyState title="No return requests yet" description="7-day inspection-based returns and size exchanges appear here." />
          ) : (
            <div className="space-y-3">
              {returns.map((ret) => (
                <div key={ret.id} className="rounded-xl border border-[var(--subtle-border)] p-4 flex flex-wrap items-center justify-between gap-3">
                  <div>
                    <p className="font-semibold">{ret.orders?.order_number} • {ret.return_type}</p>
                    <p className="text-xs text-[var(--muted-text)]">Reason: {ret.reason} • Status: {ret.status}</p>
                  </div>
                  <div className="flex gap-2">
                    {ret.status === "received" || ret.status === "approved" ? (
                      <Button
                        size="sm"
                        disabled={!auth.can("orders:write") || !locations[0]}
                        onClick={() =>
                          processReturnMutation.mutate({
                            p_return_id: ret.id,
                            p_new_status: "inspected_pass",
                            p_restock_location_id: locations[0]?.id,
                            p_decision_reason: "Passed physical QC inspection; restocked",
                          })
                        }
                      >
                        <RotateCcw className="h-3.5 w-3.5" /> Inspect & Restock
                      </Button>
                    ) : null}
                  </div>
                </div>
              ))}
            </div>
          )}
        </Card>
      ) : null}

      {tab === "invoices" ? (
        <Card title="Issued DEMO Invoices" subtitle="Visibly watermarked DEMO; immutable historical tax/price snapshots.">
          {invoices.length === 0 ? (
            <EmptyState title="No invoices issued yet" />
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full text-left text-sm">
                <thead>
                  <tr className="border-b border-[var(--subtle-border)] text-xs uppercase text-[var(--muted-text)]">
                    <th className="py-3 pr-4">Invoice #</th>
                    <th className="py-3 pr-4">Place of Supply</th>
                    <th className="py-3 pr-4">Tax</th>
                    <th className="py-3 pr-4">Total</th>
                    <th className="py-3 text-right">Preview</th>
                  </tr>
                </thead>
                <tbody>
                  {invoices.map((inv) => (
                    <tr key={inv.id} className="border-b border-[var(--subtle-border)]">
                      <td className="py-3 pr-4 font-mono text-xs font-semibold">
                        {inv.invoice_number} {inv.is_demo_invoice ? <Badge tone="accent">DEMO</Badge> : null}
                      </td>
                      <td className="py-3 pr-4 text-xs">{inv.place_of_supply_state}</td>
                      <td className="py-3 pr-4 tabular-nums">{formatInrFromPaise(inv.tax_paise)}</td>
                      <td className="py-3 pr-4 font-semibold tabular-nums">{formatInrFromPaise(inv.total_paise)}</td>
                      <td className="py-3 text-right">
                        <Button size="sm" variant="secondary" onClick={() => setInvoicePreview(inv)}>
                          <FileText className="h-3.5 w-3.5" /> View
                        </Button>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </Card>
      ) : null}

      <Modal open={Boolean(selectedOrder)} onClose={() => setSelectedOrder(null)} title={`Order ${selectedOrder?.order_number}`} maxWidth="max-w-3xl">
        {selectedOrder ? (
          <div className="space-y-5 text-sm">
            <div>
              <h3 className="text-xs font-semibold uppercase text-[var(--muted-text)] mb-2">Immutable Line Snapshots</h3>
              <ul className="divide-y divide-[var(--subtle-border)] rounded-xl border border-[var(--subtle-border)] p-3">
                {orderItems.filter((oi) => oi.order_id === selectedOrder.id).map((oi) => (
                  <li key={oi.id} className="py-2 flex justify-between gap-2 text-xs">
                    <span>
                      <strong>{oi.sku_snapshot}</strong> — {oi.product_title_snapshot} ({oi.variant_label_snapshot}) × {oi.qty}
                      <span className="block text-[var(--muted-text)]">HSN {oi.hsn_snapshot} • GST {(oi.tax_rate_bps / 100).toFixed(2)}%</span>
                    </span>
                    <span className="font-semibold tabular-nums">{formatInrFromPaise(oi.line_total_paise)}</span>
                  </li>
                ))}
              </ul>
            </div>

            <div>
              <h3 className="text-xs font-semibold uppercase text-[var(--muted-text)] mb-2">Transition Order Status</h3>
              <div className="flex flex-wrap gap-2">
                {["confirmed", "processing", "shipped", "delivered", "cancelled"].map((st) => (
                  <Button
                    key={st}
                    size="sm"
                    variant="secondary"
                    disabled={!auth.can("orders:write") || !isValidStateTransition(selectedOrder.order_status, st)}
                    onClick={() =>
                      transitionMutation.mutate({
                        orderId: selectedOrder.id,
                        toStatus: st,
                        note: `Admin transition to ${st}`,
                      })
                    }
                  >
                    Mark {st}
                  </Button>
                ))}
              </div>
            </div>

            {payments.filter((p) => p.order_id === selectedOrder.id).map((pay) => {
              const existingRefunded = refunds
                .filter((r) => r.payment_id === pay.id && r.status === "recorded")
                .reduce((acc, r) => acc + r.amount_paise, 0);
              return (
                <div key={pay.id} className="rounded-xl border border-[var(--subtle-border)] p-4 space-y-3">
                  <div className="flex flex-wrap items-center justify-between gap-2">
                    <p className="text-xs font-semibold uppercase text-[var(--muted-text)]">
                      Payment ({pay.method} {pay.method_detail ? `• ${pay.method_detail}` : ""} • {pay.status}) — Captured:{" "}
                      {formatInrFromPaise(pay.amount_paise)} • Refunded: {formatInrFromPaise(existingRefunded)}
                    </p>
                    <Badge tone={pay.signature_verified ? "success" : "neutral"}>
                      {pay.signature_verified ? "Signature Verified" : pay.method === "cod" ? "COD" : "Manual / Unverified"}
                    </Badge>
                  </div>
                  {(pay.razorpay_order_id || pay.razorpay_payment_id) ? (
                    <p className="font-mono text-[11px] text-[var(--muted-text)]">
                      Razorpay Order: {pay.razorpay_order_id || "—"} • Payment ID: {pay.razorpay_payment_id || "—"}
                    </p>
                  ) : null}
                  <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-2 items-end">
                    <Input label="Refund Amount (INR)" type="number" value={refundAmountInr} onChange={(e) => setRefundAmountInr(e.target.value)} />
                    <Input label="Reason" value={refundReason} onChange={(e) => setRefundReason(e.target.value)} />
                    {pay.razorpay_payment_id ? (
                      <Button
                        variant="danger"
                        disabled={!auth.can("orders:write") || !refundAmountInr || !refundReason || razorpayRefundMutation.isPending}
                        onClick={() =>
                          razorpayRefundMutation.mutate({
                            paymentId: pay.id,
                            orderId: selectedOrder.id,
                            amountPaise: inrToPaise(refundAmountInr),
                            reason: refundReason,
                          })
                        }
                      >
                        Refund via Razorpay API
                      </Button>
                    ) : null}
                    <Button
                      variant="secondary"
                      disabled={!auth.can("orders:write") || !refundAmountInr || !refundReason || refundMutation.isPending}
                      onClick={() =>
                        refundMutation.mutate({
                          p_payment_id: pay.id,
                          p_amount_paise: inrToPaise(refundAmountInr),
                          p_reason: refundReason,
                          p_idempotency_key: `ref-${pay.id}-${Date.now()}`,
                        })
                      }
                    >
                      Record Manual Refund
                    </Button>
                  </div>
                </div>
              );
            })}
          </div>
        ) : null}
      </Modal>

      <Modal open={demoModal} onClose={() => setDemoModal(false)} title="Create Controlled Demo Order" maxWidth="max-w-2xl">
        <form onSubmit={submitDemoOrder} className="space-y-3">
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <Select label="Customer" value={demoForm.customer_id} onChange={(e) => setDemoForm({ ...demoForm, customer_id: e.target.value })}>
              <option value="">Walk-in / Guest</option>
              {customers.map((c) => <option key={c.id} value={c.id}>{c.full_name} ({c.email})</option>)}
            </Select>
            <Select label="Stock Location" required value={demoForm.location_id} onChange={(e) => setDemoForm({ ...demoForm, location_id: e.target.value })}>
              <option value="">Select location...</option>
              {locations.map((l) => <option key={l.id} value={l.id}>{l.code}</option>)}
            </Select>
            <Select label="Variant SKU" required value={demoForm.variant_id} onChange={(e) => setDemoForm({ ...demoForm, variant_id: e.target.value })}>
              <option value="">Select SKU...</option>
              {variants.map((v) => <option key={v.id} value={v.id}>{v.sku} ({formatInrFromPaise(v.selling_price_paise)})</option>)}
            </Select>
            <Input label="Qty" type="number" min={1} value={demoForm.qty} onChange={(e) => setDemoForm({ ...demoForm, qty: e.target.value })} />
            <Select label="Channel" value={demoForm.channel} onChange={(e) => setDemoForm({ ...demoForm, channel: e.target.value })}>
              <option value="manual_admin">Manual Admin</option>
              <option value="whatsapp">WhatsApp</option>
              <option value="instagram">Instagram</option>
            </Select>
            <Select label="Payment Method" value={demoForm.payment_method} onChange={(e) => setDemoForm({ ...demoForm, payment_method: e.target.value })}>
              <option value="cod">Cash on Delivery (Pending)</option>
              <option value="demo_manual">Demo Manual (Captured)</option>
              <option value="bank_transfer">Bank Transfer</option>
            </Select>
            <Input label="State" value={demoForm.state} onChange={(e) => setDemoForm({ ...demoForm, state: e.target.value })} />
            <Input label="PIN Code" value={demoForm.pincode} onChange={(e) => setDemoForm({ ...demoForm, pincode: e.target.value })} />
          </div>
          <div className="flex justify-end gap-2 pt-2">
            <Button variant="secondary" onClick={() => setDemoModal(false)}>Cancel</Button>
            <Button type="submit" disabled={createOrderMutation.isPending}>Create Order & Reserve Stock</Button>
          </div>
        </form>
      </Modal>

      <Modal open={Boolean(invoicePreview)} onClose={() => setInvoicePreview(null)} title={`Invoice ${invoicePreview?.invoice_number}`}>
        {invoicePreview ? (
          <div className="space-y-4 text-sm">
            <div className="rounded-lg border-2 border-dashed border-[var(--strong-accent)] p-3 text-center text-xs font-bold uppercase tracking-[0.1em] text-[var(--strong-accent)]">
              ACADEMIC DEMO INVOICE — NOT A VALID TAX DOCUMENT
            </div>
            <div className="flex justify-between text-xs">
              <div>
                <p className="font-bold">{invoicePreview.issuer_name}</p>
                <p>Place of Supply: {invoicePreview.place_of_supply_state}</p>
              </div>
              <div className="text-right">
                <p className="font-mono font-semibold">{invoicePreview.invoice_number}</p>
                <p>{new Date(invoicePreview.issued_at).toLocaleDateString("en-IN")}</p>
              </div>
            </div>
            <table className="w-full text-xs border-t border-b border-[var(--subtle-border)]">
              <thead>
                <tr className="text-left text-[var(--muted-text)]">
                  <th className="py-2">Item / HSN</th>
                  <th className="py-2">Qty</th>
                  <th className="py-2 text-right">Taxable</th>
                  <th className="py-2 text-right">Total</th>
                </tr>
              </thead>
              <tbody>
                {(invoicePreview.invoice_items || []).map((it) => (
                  <tr key={it.id} className="border-t border-[var(--subtle-border)]">
                    <td className="py-2">{it.description_snapshot} (HSN {it.hsn_snapshot})</td>
                    <td className="py-2">{it.qty}</td>
                    <td className="py-2 text-right tabular-nums">{formatInrFromPaise(it.taxable_paise)}</td>
                    <td className="py-2 text-right tabular-nums font-semibold">{formatInrFromPaise(it.line_total_paise)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
            <div className="text-right space-y-1">
              <p className="text-xs">Tax: {formatInrFromPaise(invoicePreview.tax_paise)}</p>
              <p className="text-base font-bold">Total: {formatInrFromPaise(invoicePreview.total_paise)}</p>
            </div>
            <div className="flex flex-wrap justify-end gap-2">
              <Button variant="secondary" onClick={() => window.print()}>Print / Save PDF</Button>
              <Button onClick={() => downloadOrderReceiptPdf({ invoice: invoicePreview })}>
                <Download className="h-4 w-4" aria-hidden="true" /> Download PDF Invoice
              </Button>
            </div>
          </div>
        ) : null}
      </Modal>
    </div>
  );
}
