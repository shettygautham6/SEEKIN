import { useState } from "react";
import { Link, useNavigate, useParams } from "react-router-dom";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Download, FileText, Printer, RotateCcw, ShoppingBag, XCircle } from "lucide-react";
import { Badge, Button, Card, EmptyState, ErrorState, Input, Modal } from "../../../components/ui/Primitives.jsx";
import { formatInrFromPaise } from "../../../lib/money.js";
import { buildReturnItemRequests, formatStatusLabel, mapOrderStatusTone, RETAIL_MAX_LINE_QTY } from "../../../lib/storefrontHelpers.js";
import { downloadOrderReceiptPdf } from "../../../lib/receiptPdf.js";
import {
  cancelCustomerOrder,
  fetchMyOrderDetail,
  fetchMyOrders,
  resolveVariants,
  requestCustomerReturn,
} from "../../../services/storefrontApi.js";
import { ManualUpiPanel } from "../checkout/ManualUpiPanel.jsx";
import { useAuth } from "../../../app/AuthContext.jsx";
import { useCustomer } from "../../../app/CustomerContext.jsx";

export function CustomerOrdersListPage() {
  const auth = useAuth();
  const navigate = useNavigate();

  const ordersQuery = useQuery({
    queryKey: ["customer-orders", auth.session?.user?.id],
    queryFn: fetchMyOrders,
    enabled: Boolean(auth.session?.user?.id),
  });

  if (ordersQuery.isLoading) return <p className="text-sm text-[var(--muted-text)]">Loading your orders...</p>;
  if (ordersQuery.isError) return <ErrorState message={ordersQuery.error.message} onRetry={ordersQuery.refetch} />;

  const orders = ordersQuery.data || [];

  return (
    <Card title="My Orders" subtitle="Verified history, payment status, tracking & DEMO invoices.">
      {orders.length === 0 ? (
        <EmptyState
          title="No orders yet"
          description="Your completed or pending SNEAKIN orders will appear here."
          action={<Button onClick={() => navigate("/shop")}>Start Shopping</Button>}
        />
      ) : (
        <div className="space-y-3">
          {orders.map((o) => (
            <div
              key={o.id}
              className="rounded-xl border border-[var(--subtle-border)] p-4 flex flex-wrap items-center justify-between gap-3"
            >
              <div className="space-y-1">
                <div className="flex flex-wrap items-center gap-2">
                  <span className="font-mono text-sm font-bold">{o.order_number}</span>
                  <Badge tone={mapOrderStatusTone(o.order_status)}>{formatStatusLabel(o.order_status)}</Badge>
                  <Badge tone={mapOrderStatusTone(o.payment_status)}>{formatStatusLabel(o.payment_status)}</Badge>
                </div>
                <p className="text-xs text-[var(--muted-text)]">
                  Placed {new Date(o.created_at).toLocaleString()}
                </p>
              </div>
              <div className="flex items-center gap-3">
                <span className="text-base font-bold tabular-nums">{formatInrFromPaise(o.total_paise)}</span>
                <Link
                  to={`/account/orders/${o.id}`}
                  className="inline-flex min-h-[40px] items-center rounded-lg border border-[var(--control-border)] px-3 text-xs font-semibold hover:bg-[var(--soft-surface)]"
                >
                  View Details
                </Link>
              </div>
            </div>
          ))}
        </div>
      )}
    </Card>
  );
}

export function CustomerOrderDetailPage() {
  const { id } = useParams();
  const qc = useQueryClient();
  const { addToBag } = useCustomer();
  const [cancelReason, setCancelReason] = useState("");
  const [returnReason, setReturnReason] = useState("");
  const [returnType, setReturnType] = useState("size_exchange");
  const [returnSelections, setReturnSelections] = useState({});
  const [selectedInvoice, setSelectedInvoice] = useState(null);
  const [opError, setOpError] = useState("");
  const [reorderNotice, setReorderNotice] = useState("");

  const detailQuery = useQuery({
    queryKey: ["customer-order-detail", id],
    queryFn: () => fetchMyOrderDetail(id),
    enabled: Boolean(id),
  });

  const orderVariantIds = (detailQuery.data?.items || []).map((item) => item.variant_id).filter(Boolean);
  const currentVariantsQuery = useQuery({
    queryKey: ["order-reorder-variants", orderVariantIds],
    queryFn: () => resolveVariants(orderVariantIds),
    enabled: orderVariantIds.length > 0,
  });

  const cancelMutation = useMutation({
    mutationFn: () => cancelCustomerOrder(id, cancelReason || "Customer requested cancellation"),
    onSuccess: () => {
      setOpError("");
      setCancelReason("");
      qc.invalidateQueries({ queryKey: ["customer-order-detail", id] });
      qc.invalidateQueries({ queryKey: ["customer-orders"] });
    },
    onError: (err) => setOpError(err.message),
  });

  const returnMutation = useMutation({
    mutationFn: () =>
      requestCustomerReturn({
        orderId: id,
        returnType,
        reason: returnReason,
        items: buildReturnItemRequests(detailQuery.data?.items || [], returnSelections),
      }),
    onSuccess: () => {
      setOpError("");
      setReturnReason("");
      qc.invalidateQueries({ queryKey: ["customer-order-detail", id] });
    },
    onError: (err) => setOpError(err.message),
  });

  if (detailQuery.isLoading) return <p className="text-sm text-[var(--muted-text)]">Loading order details...</p>;
  if (detailQuery.isError) return <ErrorState message={detailQuery.error.message} onRetry={detailQuery.refetch} />;

  const { order, items, addresses, submissions, history, shipments, invoices, returns } = detailQuery.data;
  const shipAddr = addresses.find((a) => a.address_type === "shipping");
  const canCancel = ["pending_payment", "confirmed"].includes(order.order_status);
  const canReturn = order.order_status === "delivered" && returns.length === 0;

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <Link to="/account/orders" className="text-xs underline text-[var(--muted-text)]">← Back to My Orders</Link>
          <h1 className="font-display text-3xl font-bold uppercase mt-1">{order.order_number}</h1>
          <div className="mt-1 flex flex-wrap gap-2">
            <Badge tone={mapOrderStatusTone(order.order_status)}>{formatStatusLabel(order.order_status)}</Badge>
            <Badge tone={mapOrderStatusTone(order.payment_status)}>{formatStatusLabel(order.payment_status)}</Badge>
            <Badge tone="neutral">{formatStatusLabel(order.fulfilment_status)}</Badge>
          </div>
        </div>

        <div className="flex flex-wrap items-center gap-2">
          <Link to="/help" state={{ orderReference: order.order_number }} className="inline-flex min-h-11 items-center px-2 text-xs font-semibold underline">Get help with this order</Link>
          <Button
            type="button"
            variant="secondary"
            size="sm"
            disabled={currentVariantsQuery.isLoading}
            onClick={async () => {
              const currentById = new Map((currentVariantsQuery.data || []).map((variant) => [variant.variant_id, variant]));
              let count = 0;
              let unavailable = 0;
              for (const oi of items) {
                if (oi.variant_id) {
                  const current = currentById.get(oi.variant_id);
                  const availableQty = Number(current?.available_qty || 0);
                  if (!current?.is_available || availableQty <= 0) {
                    unavailable += 1;
                    continue;
                  }
                  const ok = await addToBag(oi.variant_id, Math.min(oi.qty || 1, availableQty, RETAIL_MAX_LINE_QTY), availableQty, false);
                  if (ok) count += 1;
                  else unavailable += 1;
                }
              }
              if (count > 0) {
                setReorderNotice(`Added ${count} available item(s) from ${order.order_number} to bag.${unavailable ? ` ${unavailable} item(s) were skipped because stock or listing availability changed.` : ""}`);
              } else {
                setReorderNotice(currentVariantsQuery.isError ? "Could not verify current stock. Please try again." : "No ordered items are currently available to reorder.");
              }
            }}
          >
            <ShoppingBag className="h-4 w-4 mr-1" aria-hidden="true" /> {currentVariantsQuery.isLoading ? "Checking Stock…" : "Reorder"}
          </Button>
          <Button
            type="button"
            variant="secondary"
            size="sm"
            onClick={() => downloadOrderReceiptPdf({ order, items, shipAddr, shipments, invoice: invoices[0] || null })}
          >
            <Download className="h-4 w-4 mr-1" aria-hidden="true" /> {invoices[0]?.is_gst_invoice ? "Download Tax Invoice PDF" : "Download PDF Receipt"}
          </Button>
          {invoices[0] ? (
            <Button variant="secondary" size="sm" onClick={() => setSelectedInvoice(invoices[0])}>
              <FileText className="h-4 w-4 mr-1" aria-hidden="true" /> {invoices[0].is_gst_invoice ? "View Tax Invoice" : "Printable DEMO Receipt"}
            </Button>
          ) : (
            <Button variant="secondary" size="sm" onClick={() => window.print()}>
              <Printer className="h-4 w-4 mr-1" aria-hidden="true" /> Print Receipt
            </Button>
          )}
        </div>
      </div>

      {reorderNotice ? <p role="status" className="text-xs font-semibold text-[var(--success)]">{reorderNotice}</p> : null}

      {/* Visual Order Lifecycle Indicator */}
      <Card title="Order Progress (Demonstration Lifecycle)">
        {(() => {
          const steps = ["Pending", "Confirmed", "Processing", "Shipped", "Out for delivery", "Delivered"];
          const shipStatus = shipments[0]?.status;
          const idxMap = {
            pending_payment: 0,
            confirmed: 1,
            processing: 2,
            partially_shipped: 3,
            shipped: shipStatus === "in_transit" ? 4 : 3,
            delivered: 5,
          };
          const activeIdx = idxMap[order.order_status] ?? -1;
          return (
            <div className="grid grid-cols-2 sm:grid-cols-6 gap-2 text-[11px]">
              {steps.map((lbl, idx) => {
                const done = activeIdx >= idx;
                return (
                  <div
                    key={lbl}
                    className={`rounded-lg border px-2.5 py-2 text-center font-semibold ${
                      done ? "border-[var(--ink)] bg-[var(--ink)] text-[var(--ink-inverse)]" : "border-[var(--subtle-border)] text-[var(--muted-text)]"
                    }`}
                  >
                    {lbl}
                  </div>
                );
              })}
            </div>
          );
        })()}
      </Card>

      {opError ? <ErrorState message={opError} /> : null}

      {order.order_status === "pending_payment" ? (
        <ManualUpiPanel
          orderId={order.id}
          orderNumber={order.order_number}
          totalPaise={order.total_paise}
          reservationExpiresAt={order.reservation_expires_at}
          submissions={submissions}
          onSubmitted={() => qc.invalidateQueries({ queryKey: ["customer-order-detail", id] })}
        />
      ) : null}

      <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
        <Card title="Items & Totals">
          <ul className="divide-y divide-[var(--subtle-border)] text-xs">
            {items.map((oi) => (
              <li key={oi.id} className="py-2 flex justify-between gap-2">
                <span>
                  <strong>{oi.product_title_snapshot}</strong> ({oi.variant_label_snapshot}) × {oi.qty}
                </span>
                <span className="font-semibold tabular-nums">{formatInrFromPaise(oi.line_total_paise)}</span>
              </li>
            ))}
          </ul>
          <dl className="mt-3 pt-3 border-t border-[var(--subtle-border)] space-y-1 text-xs tabular-nums">
            <div className="flex justify-between"><dt>Subtotal</dt><dd>{formatInrFromPaise(order.subtotal_paise)}</dd></div>
            <div className="flex justify-between"><dt>Discount</dt><dd>-{formatInrFromPaise(order.discount_paise)}</dd></div>
            <div className="flex justify-between"><dt>Shipping</dt><dd>{formatInrFromPaise(order.shipping_paise)}</dd></div>
            <div className="flex justify-between"><dt>GST</dt><dd>{formatInrFromPaise(order.tax_paise)}</dd></div>
            <div className="flex justify-between text-sm font-bold pt-1"><dt>Total</dt><dd>{formatInrFromPaise(order.total_paise)}</dd></div>
          </dl>
        </Card>

        <Card title="Delivery Address & Tracking">
          {shipAddr ? (
            <div className="text-xs space-y-1 mb-4">
              <p className="font-bold text-sm">{shipAddr.recipient_name} • {shipAddr.phone}</p>
              <p>{shipAddr.line1}{shipAddr.line2 ? `, ${shipAddr.line2}` : ""}</p>
              <p>{shipAddr.city}, {shipAddr.state} — {shipAddr.pincode}</p>
            </div>
          ) : null}

          <h4 className="text-xs font-semibold uppercase text-[var(--muted-text)] mb-2">Shipments & Events</h4>
          {shipments.length === 0 ? (
            <p className="text-xs text-[var(--muted-text)]">No shipment dispatched yet.</p>
          ) : (
            <ul className="space-y-2 text-xs">
              {shipments.map((s) => (
                <li key={s.id} className="rounded-lg border border-[var(--subtle-border)] p-2.5">
                  <p className="font-semibold">{s.carrier} • {s.status} {s.awb_number ? `• AWB ${s.awb_number}` : ""}</p>
                  {(s.tracking_events || []).map((ev) => (
                    <p key={ev.id} className="text-[var(--muted-text)] mt-1">
                      {new Date(ev.occurred_at).toLocaleString()} — {ev.status} ({ev.location || "Hub"})
                    </p>
                  ))}
                </li>
              ))}
            </ul>
          )}

          <h4 className="text-xs font-semibold uppercase text-[var(--muted-text)] mt-4 mb-2">Status Timeline</h4>
          <ul className="space-y-1 text-xs">
            {history.map((h) => (
              <li key={h.id} className="text-[var(--muted-text)]">
                <strong className="text-[var(--ink)]">{formatStatusLabel(h.to_status)}</strong> — {h.note || "Updated"} ({new Date(h.created_at).toLocaleString()})
              </li>
            ))}
          </ul>
        </Card>
      </div>

      {canCancel ? (
        <Card title="Cancel Order">
          <div className="flex flex-col sm:flex-row gap-2 items-end">
            <div className="flex-1 w-full">
              <Input label="Cancellation Reason" value={cancelReason} onChange={(e) => setCancelReason(e.target.value)} placeholder="Changed mind / ordered wrong size" />
            </div>
            <Button variant="danger" disabled={cancelMutation.isPending} onClick={() => cancelMutation.mutate()}>
              <XCircle className="h-4 w-4" aria-hidden="true" /> Cancel Order
            </Button>
          </div>
        </Card>
      ) : null}

      {canReturn ? (
        <Card title="Request 7-Day Return or Size Exchange">
          <form
            onSubmit={(e) => {
              e.preventDefault();
              returnMutation.mutate();
            }}
            className="grid grid-cols-1 sm:grid-cols-3 gap-3 items-end"
          >
            <fieldset className="sm:col-span-3 space-y-2">
              <legend className="text-xs font-semibold uppercase text-[var(--muted-text)] mb-2">Choose item quantities for this request</legend>
              {items.map((oi) => (
                <div key={oi.id} className="flex flex-wrap items-center justify-between gap-3 rounded-lg border border-[var(--subtle-border)] p-3 text-xs">
                  <span className="flex items-center gap-2 min-w-0">
                    <input
                      id={`return-item-${oi.id}`}
                      type="checkbox"
                      aria-label={`Include ${oi.product_title_snapshot} (${oi.variant_label_snapshot})`}
                      checked={Number(returnSelections[oi.id]) > 0}
                      onChange={(event) => setReturnSelections((current) => ({
                        ...current,
                        [oi.id]: event.target.checked ? 1 : 0,
                      }))}
                    />
                    <label htmlFor={`return-item-${oi.id}`} className="truncate cursor-pointer"><strong>{oi.product_title_snapshot}</strong> ({oi.variant_label_snapshot}) · ordered {oi.qty}</label>
                  </span>
                  <div className="inline-flex items-center gap-2">
                    <label htmlFor={`return-qty-${oi.id}`}>Qty</label>
                    <input
                      id={`return-qty-${oi.id}`}
                      aria-label={`Return quantity for ${oi.product_title_snapshot}`}
                      type="number"
                      min="1"
                      max={oi.qty}
                      disabled={Number(returnSelections[oi.id]) <= 0}
                      value={returnSelections[oi.id] || 1}
                      onChange={(event) => {
                        const qty = Math.max(1, Math.min(Number(oi.qty) || 1, Number(event.target.value) || 1));
                        setReturnSelections((current) => ({ ...current, [oi.id]: qty }));
                      }}
                      className="w-20 min-h-9 rounded-md border border-[var(--control-border)] bg-[var(--surface)] px-2"
                    />
                  </div>
                </div>
              ))}
            </fieldset>
            <div>
              <label htmlFor="ret-type" className="block text-xs font-semibold uppercase text-[var(--muted-text)] mb-1">Request Type</label>
              <select
                id="ret-type"
                value={returnType}
                onChange={(e) => setReturnType(e.target.value)}
                className="min-h-[44px] w-full rounded-lg border border-[var(--control-border)] bg-[var(--surface)] px-3 text-sm"
              >
                <option value="size_exchange">Size Exchange</option>
                <option value="return_refund">Return for Refund</option>
                <option value="exchange">Product Exchange</option>
              </select>
            </div>
            <Input label="Reason (unused with original tags)" required value={returnReason} onChange={(e) => setReturnReason(e.target.value)} />
            <Button type="submit" disabled={returnMutation.isPending || !items.some((oi) => Number(returnSelections[oi.id]) > 0)}>
              <RotateCcw className="h-4 w-4" aria-hidden="true" /> Submit Return Request
            </Button>
          </form>
        </Card>
      ) : null}

      <Modal
        open={Boolean(selectedInvoice)}
        onClose={() => setSelectedInvoice(null)}
        title={`${selectedInvoice?.is_gst_invoice ? "Tax Invoice" : "DEMO Invoice"} ${selectedInvoice?.invoice_number || ""}`}
        maxWidth="max-w-2xl"
      >
        {selectedInvoice ? (
          <div className="space-y-4 text-xs">
            {selectedInvoice.is_gst_invoice ? (
              <div className="rounded-xl border border-emerald-500/40 bg-emerald-500/10 p-3 font-bold text-[var(--success)]">
                GST TAX INVOICE {selectedInvoice.issuer_gstin ? `• SELLER GSTIN: ${selectedInvoice.issuer_gstin}` : ""}
              </div>
            ) : (
              <div className="rounded-xl border border-amber-500/40 bg-amber-500/10 p-3 font-bold text-[var(--warning)]">
                ACADEMIC DEMO INVOICE — NOT A REGISTERED GST TAX INVOICE
              </div>
            )}
            <div className="flex justify-between">
              <div>
                <p className="font-bold text-sm">{selectedInvoice.issuer_name}</p>
                <p>Place of Supply: {selectedInvoice.place_of_supply_state}</p>
                {selectedInvoice.customer_gstin || selectedInvoice.buyer_gstin ? (
                  <p>Buyer GSTIN: {selectedInvoice.customer_gstin || selectedInvoice.buyer_gstin}</p>
                ) : null}
              </div>
              <p>Issued: {new Date(selectedInvoice.issued_at).toLocaleDateString("en-IN")}</p>
            </div>
            <table className="w-full text-left border-t border-b border-[var(--subtle-border)]">
              <thead>
                <tr className="text-[var(--muted-text)] border-b border-[var(--subtle-border)]">
                  <th className="py-2">SKU / Description</th>
                  <th className="py-2">HSN</th>
                  <th className="py-2">Qty</th>
                  <th className="py-2 text-right">Taxable</th>
                  <th className="py-2 text-right">GST</th>
                  <th className="py-2 text-right">Total</th>
                </tr>
              </thead>
              <tbody>
                {(selectedInvoice.invoice_items || []).map((ii) => (
                  <tr key={ii.id} className="border-b border-[var(--subtle-border)]">
                    <td className="py-2">{ii.description_snapshot}</td>
                    <td className="py-2 font-mono">{ii.hsn_snapshot}</td>
                    <td className="py-2">{ii.qty}</td>
                    <td className="py-2 text-right tabular-nums">{formatInrFromPaise(ii.taxable_paise)}</td>
                    <td className="py-2 text-right tabular-nums">
                      {formatInrFromPaise((ii.cgst_paise || 0) + (ii.sgst_paise || 0) + (ii.igst_paise || 0))}
                    </td>
                    <td className="py-2 text-right font-semibold tabular-nums">{formatInrFromPaise(ii.line_total_paise)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
            <div className="flex flex-wrap justify-between items-center gap-2 pt-2">
              <div className="flex gap-2">
                <Button variant="secondary" size="sm" onClick={() => window.print()}>
                  <Printer className="h-3.5 w-3.5" aria-hidden="true" /> Print
                </Button>
                <Button
                  size="sm"
                  onClick={() => downloadOrderReceiptPdf({ order, items, shipAddr, shipments, invoice: selectedInvoice })}
                >
                  <Download className="h-3.5 w-3.5" aria-hidden="true" /> Download PDF
                </Button>
              </div>
              <span className="text-base font-bold tabular-nums">
                Total: {formatInrFromPaise(selectedInvoice.total_paise)}
              </span>
            </div>
          </div>
        ) : null}
      </Modal>
    </div>
  );
}
