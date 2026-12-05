import { useEffect, useState } from "react";
import { useSearchParams } from "react-router-dom";
import { useMutation } from "@tanstack/react-query";
import { Badge, Button, Card, ErrorState, Input } from "../../../components/ui/Primitives.jsx";
import { formatInrFromPaise } from "../../../lib/money.js";
import { formatStatusLabel, mapOrderStatusTone } from "../../../lib/storefrontHelpers.js";
import { lookupGuestOrder } from "../../../services/storefrontApi.js";
import { ManualUpiPanel } from "../checkout/ManualUpiPanel.jsx";

export function TrackOrderPage() {
  const [searchParams] = useSearchParams();
  const [orderNumber, setOrderNumber] = useState(searchParams.get("order") || "");
  const [token, setToken] = useState(searchParams.get("token") || "");
  const [result, setResult] = useState(null);
  const [err, setErr] = useState("");

  const lookupMutation = useMutation({
    mutationFn: ({ ord, tok }) => lookupGuestOrder(ord, tok),
    onSuccess: (data) => {
      if (!data) {
        setErr("No matching guest order found for that Order Number and Access Token.");
        setResult(null);
      } else {
        setErr("");
        setResult(data);
      }
    },
    onError: (e) => setErr(e.message),
  });

  useEffect(() => {
    const o = searchParams.get("order");
    const t = searchParams.get("token");
    if (o && t) {
      lookupMutation.mutate({ ord: o, tok: t });
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  return (
    <div className="mx-auto max-w-3xl px-4 py-10 space-y-6">
      <Card
        title="Track Guest Order"
        subtitle="For customer privacy, guest lookup requires both your Order Number and the secret Access Token issued at checkout."
      >
        <form
          onSubmit={(e) => {
            e.preventDefault();
            lookupMutation.mutate({ ord: orderNumber.trim(), tok: token.trim() });
          }}
          className="grid grid-cols-1 sm:grid-cols-3 gap-3 items-end"
        >
          <Input
            id="trk-ord"
            label="Order Number"
            required
            placeholder="SKN-20261204-..."
            value={orderNumber}
            onChange={(e) => setOrderNumber(e.target.value)}
          />
          <Input
            id="trk-tok"
            label="Guest Access Token"
            required
            placeholder="48-char token"
            value={token}
            onChange={(e) => setToken(e.target.value)}
          />
          <Button type="submit" disabled={lookupMutation.isPending}>
            {lookupMutation.isPending ? "Checking..." : "Track Order"}
          </Button>
        </form>
      </Card>

      {err ? <ErrorState message={err} /> : null}

      {result?.order ? (
        <div className="space-y-5">
          <Card title={`Order ${result.order.order_number}`}>
            <div className="flex flex-wrap justify-between gap-3">
              <div className="flex flex-wrap gap-2">
                <Badge tone={mapOrderStatusTone(result.order.order_status)}>
                  {formatStatusLabel(result.order.order_status)}
                </Badge>
                <Badge tone={mapOrderStatusTone(result.order.payment_status)}>
                  {formatStatusLabel(result.order.payment_status)}
                </Badge>
              </div>
              <span className="text-lg font-bold tabular-nums">{formatInrFromPaise(result.order.total_paise)}</span>
            </div>

            <ul className="mt-4 divide-y divide-[var(--subtle-border)] text-xs">
              {(result.items || []).map((oi) => (
                <li key={oi.id} className="py-2 flex justify-between">
                  <span>{oi.product_title_snapshot} ({oi.variant_label_snapshot}) × {oi.qty}</span>
                  <span className="font-semibold tabular-nums">{formatInrFromPaise(oi.line_total_paise)}</span>
                </li>
              ))}
            </ul>
          </Card>

          {result.order.order_status === "pending_payment" ? (
            <ManualUpiPanel
              orderId={result.order.id}
              orderNumber={result.order.order_number}
              totalPaise={result.order.total_paise}
              reservationExpiresAt={result.order.reservation_expires_at}
              submissions={result.manual_submissions || []}
              guestAccessToken={token.trim()}
              onSubmitted={() => lookupMutation.mutate({ ord: orderNumber.trim(), tok: token.trim() })}
            />
          ) : null}
        </div>
      ) : null}
    </div>
  );
}
