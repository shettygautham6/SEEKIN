import { useMemo } from "react";
import { Link, useSearchParams } from "react-router-dom";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { CheckCircle2, Clock } from "lucide-react";
import { Badge, Card, ErrorState } from "../../../components/ui/Primitives.jsx";
import { formatInrFromPaise } from "../../../lib/money.js";
import { formatStatusLabel, mapOrderStatusTone } from "../../../lib/storefrontHelpers.js";
import { fetchMyOrderDetail, lookupGuestOrder } from "../../../services/storefrontApi.js";
import { ManualUpiPanel } from "./ManualUpiPanel.jsx";
import { useAuth } from "../../../app/AuthContext.jsx";

export function OrderConfirmationPage() {
  const auth = useAuth();
  const qc = useQueryClient();
  const [searchParams] = useSearchParams();
  const orderNumber = searchParams.get("order") || "";
  const orderIdParam = searchParams.get("id") || "";

  const guestSession = useMemo(() => {
    if (typeof window === "undefined") return null;
    try {
      const raw = window.sessionStorage.getItem("seekin_guest_recent_order");
      return raw ? JSON.parse(raw) : null;
    } catch {
      return null;
    }
  }, []);

  const guestToken =
    guestSession?.order_number === orderNumber ? guestSession.guest_access_token : null;

  const signedDetailQuery = useQuery({
    queryKey: ["customer-order-confirm", orderIdParam],
    queryFn: () => fetchMyOrderDetail(orderIdParam),
    enabled: Boolean(auth.session && orderIdParam),
  });

  const guestDetailQuery = useQuery({
    queryKey: ["storefront-guest-confirm", orderNumber, guestToken],
    queryFn: () => lookupGuestOrder(orderNumber, guestToken),
    enabled: Boolean(!auth.session && orderNumber && guestToken),
  });

  const isLoading = signedDetailQuery.isLoading || guestDetailQuery.isLoading;
  const isError = signedDetailQuery.isError || guestDetailQuery.isError;
  const data = auth.session ? signedDetailQuery.data : guestDetailQuery.data;

  if (isLoading) {
    return (
      <div className="mx-auto max-w-3xl px-4 py-16">
        <p className="text-sm text-[var(--muted-text)]">Loading order confirmation...</p>
      </div>
    );
  }

  if (isError) {
    return (
      <div className="mx-auto max-w-2xl px-4 py-16">
        <ErrorState message={(signedDetailQuery.error || guestDetailQuery.error).message} />
      </div>
    );
  }

  if (!data?.order) {
    return (
      <div className="mx-auto max-w-xl px-4 py-16 text-center space-y-4">
        <h1 className="font-display text-4xl font-bold uppercase">Order Lookup Required</h1>
        <p className="text-sm text-[var(--muted-text)]">
          For guest privacy, confirmation details require your secret guest access token or signing into your customer account.
        </p>
        <Link to="/track-order" className="inline-flex min-h-[44px] items-center rounded-lg bg-[var(--ink)] px-5 text-sm font-semibold text-[var(--ink-inverse)]">
          Track Guest Order
        </Link>
      </div>
    );
  }

  const order = data.order;
  const submissions = data.submissions || data.manual_submissions || [];
  const needsManualUpi = order.order_status === "pending_payment";

  return (
    <div className="mx-auto max-w-4xl px-4 py-10 space-y-6">
      <Card>
        <div className="flex flex-wrap items-start justify-between gap-4">
          <div className="flex items-start gap-3">
            {needsManualUpi ? (
              <span className="inline-flex h-12 w-12 shrink-0 items-center justify-center rounded-full brutalist-border bg-[var(--amber)] text-[#161616]">
                <Clock className="h-6 w-6" aria-hidden="true" />
              </span>
            ) : (
              <span className="inline-flex h-12 w-12 shrink-0 items-center justify-center rounded-full brutalist-border bg-[var(--blue)] text-[#161616]">
                <CheckCircle2 className="h-6 w-6" aria-hidden="true" />
              </span>
            )}
            <div>
              <p className="text-xs font-bold uppercase tracking-[0.06em] text-[var(--muted-text)]">
                Order Reference: {order.order_number}
              </p>
              <h1 className="font-display text-3xl md:text-4xl font-bold uppercase mt-1">
                {needsManualUpi ? "Order Created — Awaiting Payment Verification" : "Order Confirmed (DEMO)"}
              </h1>
              <div className="mt-2 flex flex-wrap gap-2">
                <Badge tone={mapOrderStatusTone(order.order_status)}>{formatStatusLabel(order.order_status)}</Badge>
                <Badge tone={mapOrderStatusTone(order.payment_status)}>{formatStatusLabel(order.payment_status)}</Badge>
                {order.is_demo_order ? <Badge tone="accent">ACADEMIC DEMO</Badge> : null}
              </div>
            </div>
          </div>

          <div className="text-right tabular-nums">
            <p className="text-xs font-bold uppercase text-[var(--muted-text)]">Order Total</p>
            <p className="text-2xl font-black">{formatInrFromPaise(order.total_paise)}</p>
          </div>
        </div>

        <div className="mt-6 grid grid-cols-1 md:grid-cols-3 gap-0 brutalist-border text-xs uppercase">
          <div className="p-3 brutalist-border-b md:border-b-0 md:brutalist-border-r space-y-1">
            <p className="font-bold text-[var(--muted-text)]">01 // ORDER_STATUS</p>
            <p className="font-bold text-[var(--ink)]">{formatStatusLabel(order.order_status)}</p>
          </div>
          <div className="p-3 brutalist-border-b md:border-b-0 md:brutalist-border-r space-y-1">
            <p className="font-bold text-[var(--muted-text)]">02 // FULFILMENT & SHIPPING</p>
            <p className="font-bold text-[var(--ink)]">{order.place_of_supply_state || "PAN-INDIA DISPATCH"}</p>
          </div>
          <div className="p-3 space-y-1">
            <p className="font-bold text-[var(--muted-text)]">03 // PAYMENT_MODE</p>
            <p className="font-bold text-[var(--ink)]">{formatStatusLabel(order.payment_status)}</p>
          </div>
        </div>

        {guestToken ? (
          <div className="mt-4 rounded-xl border border-amber-500/30 bg-amber-500/10 p-3 text-xs space-y-1">
            <p className="font-bold text-[var(--warning)]">Save Your Guest Access Token (Shown Only Here)</p>
            <p className="font-mono break-all select-all text-[var(--ink)]">{guestToken}</p>
            <Link
              to={`/track-order?order=${encodeURIComponent(order.order_number)}&token=${encodeURIComponent(guestToken)}`}
              className="inline-block font-semibold underline"
            >
              Bookmark Scoped Order Tracking Link
            </Link>
          </div>
        ) : null}
      </Card>

      {needsManualUpi ? (
        <ManualUpiPanel
          orderId={order.id}
          orderNumber={order.order_number}
          totalPaise={order.total_paise}
          reservationExpiresAt={order.reservation_expires_at}
          submissions={submissions}
          guestAccessToken={guestToken}
          onSubmitted={() => {
            qc.invalidateQueries({ queryKey: ["customer-order-confirm", orderIdParam] });
            qc.invalidateQueries({ queryKey: ["storefront-guest-confirm", orderNumber, guestToken] });
          }}
        />
      ) : null}

      <Card title="Order Items">
        <ul className="divide-y divide-[var(--subtle-border)] text-sm">
          {(data.items || []).map((oi) => (
            <li key={oi.id} className="py-2.5 flex justify-between gap-3">
              <span>
                <strong>{oi.product_title_snapshot}</strong> ({oi.variant_label_snapshot}) × {oi.qty}
              </span>
              <span className="font-semibold tabular-nums">{formatInrFromPaise(oi.line_total_paise)}</span>
            </li>
          ))}
        </ul>
      </Card>

      <div className="flex flex-wrap gap-3">
        <Link
          to={auth.session ? `/account/orders/${order.id}` : "/track-order"}
          className="brutalist-btn inline-flex min-h-[44px] items-center bg-[var(--ink)] px-5 text-xs text-[var(--ink-inverse)] hover:bg-[var(--pink)] hover:text-[#161616]"
        >
          {auth.session ? "View in My Orders / Invoices" : "Track Order Status"}
        </Link>
        <Link
          to="/policies/returns_policy"
          className="brutalist-btn inline-flex min-h-[44px] items-center bg-[var(--surface)] px-5 text-xs text-[var(--ink)] hover:bg-[var(--blue)] hover:text-[#161616]"
        >
          Return Policy
        </Link>
        <Link
          to="/shop"
          className="brutalist-btn inline-flex min-h-[44px] items-center bg-[var(--surface)] px-5 text-xs text-[var(--ink)] hover:bg-[var(--amber)] hover:text-[#161616]"
        >
          Continue Shopping
        </Link>
      </div>
    </div>
  );
}
