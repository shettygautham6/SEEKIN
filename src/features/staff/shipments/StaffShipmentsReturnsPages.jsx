import { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Badge, Button, Card, EmptyState, ErrorState, Input, PageHeader, Select } from "../../../components/ui/Primitives.jsx";
import { fetchStaffReturns, fetchStaffShipments, inspectStaffReturn, manageStaffShipment } from "../../../services/staffApi.js";
import { mapStaffStatusTone } from "../../../lib/staffHelpers.js";
import { useAuth } from "../../../app/AuthContext.jsx";

export function StaffShipmentsReturnsPage() {
  const auth = useAuth();
  const qc = useQueryClient();
  const [selectedOrderId, setSelectedOrderId] = useState("");
  const [carrier, setCarrier] = useState("SEEKIN Local Express");
  const [awb, setAwb] = useState("");
  const [eta, setEta] = useState("");
  const [inspectNote, setInspectNote] = useState("");
  const [err, setErr] = useState("");
  const [msg, setMsg] = useState("");

  const shipQ = useQuery({
    queryKey: ["staff-shipments"],
    queryFn: fetchStaffShipments,
    enabled: auth.can("shipments:read"),
  });
  const retQ = useQuery({
    queryKey: ["staff-returns"],
    queryFn: fetchStaffReturns,
    enabled: auth.can("returns:read"),
  });

  const shipMut = useMutation({
    mutationFn: manageStaffShipment,
    onSuccess: () => {
      setErr("");
      setMsg("Shipment & tracking event updated.");
      setSelectedOrderId("");
      setAwb("");
      qc.invalidateQueries({ queryKey: ["staff-shipments"] });
      qc.invalidateQueries({ queryKey: ["staff-orders"] });
    },
    onError: (e) => setErr(e.message),
  });

  const retMut = useMutation({
    mutationFn: inspectStaffReturn,
    onSuccess: () => {
      setErr("");
      setMsg("Return inspection outcome recorded (refund authorization remains Owner-only).");
      setInspectNote("");
      qc.invalidateQueries({ queryKey: ["staff-returns"] });
    },
    onError: (e) => setErr(e.message),
  });

  const { awaiting_dispatch = [], shipments = [] } = shipQ.data || {};
  const returns = retQ.data?.rows || [];

  return (
    <div className="space-y-6">
      <PageHeader
        breadcrumb="Staff Logistics & Quality"
        title="Shipments & Return Inspections"
        description="Manual shipment creation/tracking and physical return inspection. Refunds remain strictly Owner-only."
      />

      {err ? <ErrorState message={err} /> : null}
      {msg ? <p className="rounded-lg border border-emerald-500/30 bg-emerald-500/10 p-3 text-xs text-[var(--success)]">{msg}</p> : null}

      {auth.can("shipments:read") ? (
        <div className="space-y-6">
          {auth.can("shipments:create") ? (
            <Card title={`Create Manual Shipment (${awaiting_dispatch.length} Eligible Orders)`}>
              {awaiting_dispatch.length === 0 ? <EmptyState title="No verified orders awaiting dispatch" /> : (
                <form
                  onSubmit={(e) => {
                    e.preventDefault();
                    shipMut.mutate({ action: "create", order_id: selectedOrderId, carrier, awb_number: awb, estimated_delivery_date: eta || null });
                  }}
                  className="grid grid-cols-1 md:grid-cols-4 gap-3 items-end"
                >
                  <Select id="sh-ord" label="Verified Order" required value={selectedOrderId} onChange={(e) => setSelectedOrderId(e.target.value)}>
                    <option value="">Select order...</option>
                    {awaiting_dispatch.map((o) => <option key={o.id} value={o.id}>{o.order_number} ({o.city}, {o.pincode})</option>)}
                  </Select>
                  <Input id="sh-car" label="Courier / Carrier" required value={carrier} onChange={(e) => setCarrier(e.target.value)} />
                  <Input id="sh-awb" label="AWB / Tracking Reference" value={awb} onChange={(e) => setAwb(e.target.value)} />
                  <Input id="sh-eta" label="Est. Delivery Date" type="date" value={eta} onChange={(e) => setEta(e.target.value)} />
                  <div className="md:col-span-4 flex justify-end"><Button type="submit" disabled={shipMut.isPending}>Dispatch & Create Shipment</Button></div>
                </form>
              )}
            </Card>
          ) : null}

          <Card title={`Active & Historical Shipments (${shipments.length})`}>
            {shipments.length === 0 ? <EmptyState title="No shipments recorded" /> : (
              <div className="space-y-3 text-xs">
                {shipments.map((s) => (
                  <div key={s.id} className="rounded-xl border border-[var(--subtle-border)] p-4 flex flex-wrap items-center justify-between gap-3">
                    <div>
                      <p className="font-mono font-semibold">{s.order_number} • {s.carrier} {s.awb_number ? `(${s.awb_number})` : ""}</p>
                      <p className="text-[var(--muted-text)]">Status: <Badge tone={mapStaffStatusTone(s.status)}>{s.status}</Badge> • {s.events?.length || 0} tracking event(s)</p>
                    </div>
                    {auth.can("shipments:update") && !["delivered", "cancelled"].includes(s.status) ? (
                      <div className="flex flex-wrap gap-2">
                        <Button variant="secondary" onClick={() => shipMut.mutate({ action: "update_status", shipment_id: s.id, status: "in_transit" })}>In Transit</Button>
                        <Button onClick={() => shipMut.mutate({ action: "update_status", shipment_id: s.id, status: "delivered" })}>Mark Delivered</Button>
                        <Button variant="danger" onClick={() => shipMut.mutate({ action: "update_status", shipment_id: s.id, status: "rto" })}>Mark RTO</Button>
                      </div>
                    ) : null}
                  </div>
                ))}
              </div>
            )}
          </Card>
        </div>
      ) : null}

      {auth.can("returns:read") ? (
        <Card title={`Return Inspection Queue (${returns.length})`}>
          {returns.length === 0 ? <EmptyState title="No return requests" /> : (
            <div className="space-y-3 text-xs">
              <div className="max-w-md">
                <Input id="ret-note" label="Inspection Condition Note" value={inspectNote} onChange={(e) => setInspectNote(e.target.value)} placeholder="Condition / tag / packaging inspection summary" />
              </div>
              {returns.map((r) => (
                <div key={r.id} className="rounded-xl border border-[var(--subtle-border)] p-4 flex flex-wrap items-center justify-between gap-3">
                  <div>
                    <p className="font-mono font-semibold">{r.order_number} • {r.customer_name} <Badge tone={mapStaffStatusTone(r.status)}>{r.status}</Badge></p>
                    <p className="text-[var(--muted-text)]">Type: {r.return_type} • Reason: {r.reason}</p>
                  </div>
                  {auth.can("returns:inspect") && !["inspected_pass", "inspected_fail", "refunded", "closed"].includes(r.status) ? (
                    <div className="flex flex-wrap gap-2">
                      <Button variant="secondary" onClick={() => retMut.mutate({ return_id: r.id, status: "received", decision_reason: inspectNote || "Parcel received" })}>Mark Received</Button>
                      <Button onClick={() => retMut.mutate({ return_id: r.id, status: "inspected_pass", decision_reason: inspectNote || "Unused item inspection passed" })}>Pass Inspection</Button>
                      <Button variant="danger" onClick={() => retMut.mutate({ return_id: r.id, status: "inspected_fail", decision_reason: inspectNote || "Damaged / failed inspection" })}>Fail / Damaged</Button>
                    </div>
                  ) : null}
                </div>
              ))}
            </div>
          )}
        </Card>
      ) : null}
    </div>
  );
}
