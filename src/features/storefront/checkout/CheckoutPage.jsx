import { useCallback, useMemo, useState } from "react";
import { Link, useNavigate } from "react-router-dom";
import { useMutation, useQuery } from "@tanstack/react-query";
import { AlertTriangle, Building2, CheckCircle2, Lock, MapPin, Minus, Plus, Tag, Truck } from "lucide-react";
import { Badge, Button, Card, EmptyState, ErrorState, Input, Modal } from "../../../components/ui/Primitives.jsx";
import { DeliveryMapModal } from "../../../components/storefront/DeliveryMapModal.jsx";
import { formatInrFromPaise } from "../../../lib/money.js";
import {
  createRazorpayOrderViaEdge,
  createSimulatedRazorpayTestPayment,
  getRazorpayPublicKey,
  getRazorpayTestKey,
  loadRazorpayCheckoutScript,
  verifyRazorpayPaymentViaEdge,
} from "../../../lib/razorpayTest.js";
import {
  applyPincodeLookupToAddress,
  evaluateWholesaleMinimum,
  filterRealSavedAddresses,
  WHOLESALE_MAX_LINE_QTY,
} from "../../../lib/storefrontHelpers.js";
import { usePincodeAutofill } from "../../../hooks/usePincodeAutofill.js";
import {
  fetchMyAddresses,
  fetchMyCustomerProfile,
  placeStorefrontOrder,
  quoteCheckout,
} from "../../../services/storefrontApi.js";
import { useAuth } from "../../../app/AuthContext.jsx";
import { useCustomer } from "../../../app/CustomerContext.jsx";

export function CheckoutPage({ mode = "retail" }) {
  const isWholesale = mode === "wholesale";
  const auth = useAuth();
  const { hydratedCart, cartLines, clearBag, updateBagQty } = useCustomer();
  const navigate = useNavigate();

  const [contactDraft, setContactDraft] = useState({ full_name: null, email: null, phone: null });
  const [companyDraft, setCompanyDraft] = useState(null);
  const [addressDraft, setAddressDraft] = useState({
    recipient_name: null,
    phone: null,
    line1: null,
    line2: null,
    city: null,
    state: null,
    pincode: null,
  });
  const [couponInput, setCouponInput] = useState("");
  const [appliedCoupon, setAppliedCoupon] = useState("");
  const [paymentMethod, setPaymentMethod] = useState("razorpay_manual_upi");
  const [gstinDraft, setGstinDraft] = useState(null);
  const [marketingConsent, setMarketingConsent] = useState(false);
  const [mapModalOpen, setMapModalOpen] = useState(false);
  const [rpTestOrder, setRpTestOrder] = useState(null);
  const [idempotencyKey] = useState(() =>
    typeof crypto !== "undefined" && crypto.randomUUID ? crypto.randomUUID() : `ck-${Date.now()}-${Math.random().toString(16).slice(2)}`
  );
  const [opError, setOpError] = useState("");

  const profileQuery = useQuery({
    queryKey: ["customer-profile", auth.session?.user?.id],
    queryFn: () => fetchMyCustomerProfile(auth.session.user.id),
    enabled: Boolean(auth.session?.user?.id),
  });

  const addrQuery = useQuery({
    queryKey: ["customer-addresses", auth.session?.user?.id],
    queryFn: fetchMyAddresses,
    enabled: Boolean(auth.session?.user?.id),
  });

  const savedCust = profileQuery.data?.customer;
  const savedAddresses = useMemo(
    () => filterRealSavedAddresses(addrQuery.data || []),
    [addrQuery.data]
  );

  const contact = {
    full_name: contactDraft.full_name ?? (savedCust?.full_name || ""),
    email: contactDraft.email ?? (savedCust?.email || ""),
    phone: contactDraft.phone ?? (savedCust?.phone || ""),
  };
  const companyName = companyDraft ?? (profileQuery.data?.b2b?.company_name || "");
  // Never auto-pre-fill seeded demo/primary residency addresses; shopper starts with PIN-first check or picks a real saved address
  const address = {
    recipient_name: addressDraft.recipient_name ?? "",
    phone: addressDraft.phone ?? "",
    line1: addressDraft.line1 ?? "",
    line2: addressDraft.line2 ?? "",
    city: addressDraft.city ?? "",
    state: addressDraft.state ?? "",
    pincode: addressDraft.pincode ?? "",
  };
  const billingGstin = gstinDraft ?? (isWholesale ? profileQuery.data?.b2b?.gstin || "" : "");

  const setContact = (next) => setContactDraft(next);
  const setAddress = (next) => setAddressDraft(next);
  const setBillingGstin = (val) => setGstinDraft(val);

  const wholesaleCheck = useMemo(() => evaluateWholesaleMinimum(hydratedCart), [hydratedCart]);
  const wholesaleBlocked = isWholesale && !wholesaleCheck.met;

  const handlePinDraftChange = useCallback((pin) => {
    setAddressDraft((prev) => ({ ...prev, pincode: pin }));
  }, []);

  const handlePinDraftResolved = useCallback((res) => {
    setAddressDraft((prev) => applyPincodeLookupToAddress(prev, res));
  }, []);

  const { pinStatus, handlePincodeInput, resetLookup } = usePincodeAutofill({
    onPinChange: handlePinDraftChange,
    onResolved: handlePinDraftResolved,
  });

  const handleApplyMapAddress = useCallback(
    (mapped) => {
      setAddressDraft((prev) => ({
        ...prev,
        line1: mapped.line1 || prev.line1 || "",
        line2: mapped.line2 || prev.line2 || "",
        city: mapped.city || prev.city || "",
        state: mapped.state || prev.state || "",
        pincode: mapped.pincode || prev.pincode || "",
      }));
      if (mapped.pincode && mapped.pincode.length === 6) {
        handlePincodeInput(mapped.pincode);
      }
    },
    [handlePincodeInput]
  );

  const quoteItems = useMemo(
    () => cartLines.map((c) => ({ variant_id: c.variant_id, qty: c.qty })),
    [cartLines]
  );

  const validPin = /^[0-9]{6}$/.test(address.pincode.trim());

  const quoteQuery = useQuery({
    queryKey: ["storefront-quote", mode, quoteItems, address.pincode, address.state, appliedCoupon],
    queryFn: () =>
      quoteCheckout({
        checkout_mode: isWholesale ? "wholesale" : "retail",
        items: quoteItems,
        pincode: address.pincode.trim(),
        state: address.state.trim(),
        coupon_code: appliedCoupon || null,
      }),
    enabled: quoteItems.length > 0 && validPin && !wholesaleBlocked,
    staleTime: 0,
    refetchOnMount: "always",
    refetchOnWindowFocus: true,
    retry: false,
  });

  const quote = quoteQuery.data;
  const pinConfirmedServiceable =
    Boolean(pinStatus.result?.serviceable) || Boolean(quote?.ready);
  const quoteBlocked = Boolean(quote && quote.ready === false);
  const missingDetails = Array.isArray(quote?.missing_details) ? quote.missing_details : [];
  const missingConfigs = Array.isArray(quote?.missing_configs) ? quote.missing_configs : [];
  const manualUpiEnabled = quote?.ready ? quote.manual_upi_enabled !== false : true;
  const codEnabledInStore = quote?.ready ? quote.cod_enabled !== false : true;
  const codSupported = codEnabledInStore && Boolean(quote?.cod_available);
  const liveRazorpayEnabled = Boolean(quote?.live_razorpay_enabled);
  const effectivePaymentMethod =
    paymentMethod === "cod" && quote?.ready && !codSupported && manualUpiEnabled
      ? "razorpay_manual_upi"
      : paymentMethod === "razorpay_manual_upi" && quote?.ready && !manualUpiEnabled && codSupported
        ? "cod"
        : paymentMethod;

  const placeMutation = useMutation({
    mutationFn: () =>
      placeStorefrontOrder({
        idempotency_key: idempotencyKey,
        checkout_mode: isWholesale ? "wholesale" : "retail",
        items: quoteItems,
        contact: {
          full_name: contact.full_name.trim() || address.recipient_name.trim(),
          email: contact.email.trim(),
          phone: contact.phone.trim() || address.phone.trim(),
        },
        shipping_address: address,
        coupon_code: appliedCoupon || null,
        payment_method:
          effectivePaymentMethod === "razorpay"
            ? "razorpay"
            : effectivePaymentMethod === "razorpay_test"
              ? "razorpay_test"
              : effectivePaymentMethod,
        billing_gstin: isWholesale ? billingGstin.trim() || null : null,
        notes:
          effectivePaymentMethod === "razorpay_test"
            ? "Razorpay Test Mode Checkout"
            : effectivePaymentMethod === "razorpay"
              ? "Razorpay Online Gateway Checkout"
              : isWholesale && companyName.trim()
                ? `Wholesale Business: ${companyName.trim()}`
                : null,
        marketing_consent: marketingConsent,
        clear_cart: true,
      }),
    onSuccess: async (res) => {
      setOpError("");
      if (res.guest_access_token && typeof window !== "undefined") {
        window.sessionStorage.setItem(
          "seekin_guest_recent_order",
          JSON.stringify({
            order_id: res.order_id,
            order_number: res.order_number,
            guest_access_token: res.guest_access_token,
          })
        );
      }
      if (effectivePaymentMethod === "razorpay" || effectivePaymentMethod === "razorpay_test") {
        const isLiveMode = effectivePaymentMethod === "razorpay";
        try {
          const rpInit = await createRazorpayOrderViaEdge({
            orderId: res.order_id,
            guestAccessToken: res.guest_access_token || null,
          });
          const key = rpInit.key_id || getRazorpayPublicKey({ liveEnabled: isLiveMode });
          const scriptOk = await loadRazorpayCheckoutScript();
          if (!key || !scriptOk || !window.Razorpay) {
            throw new Error("Razorpay Checkout script failed to load.");
          }
          const rzp = new window.Razorpay({
            key,
            amount: Number(rpInit.amount_paise || res.total_paise || quote?.total_paise || 0),
            currency: rpInit.currency || "INR",
            order_id: rpInit.razorpay_order_id,
            name: isLiveMode ? "SNEAKIN" : "SNEAKIN (Test Mode)",
            description: `Order ${res.order_number}`,
            prefill: {
              name: contact.full_name.trim() || address.recipient_name.trim(),
              email: contact.email.trim(),
              contact: contact.phone.trim() || address.phone.trim(),
            },
            handler: async (rzpResponse) => {
              try {
                await verifyRazorpayPaymentViaEdge({
                  order_id: res.order_id,
                  guest_access_token: res.guest_access_token || null,
                  razorpay_order_id: rzpResponse.razorpay_order_id,
                  razorpay_payment_id: rzpResponse.razorpay_payment_id,
                  razorpay_signature: rzpResponse.razorpay_signature,
                });
                await clearBag();
                navigate(
                  `/order-confirmation?order=${encodeURIComponent(res.order_number)}&id=${encodeURIComponent(res.order_id)}`
                );
              } catch (verErr) {
                setOpError(verErr.message || "Payment verification failed on server. Check Orders or retry.");
              }
            },
            modal: {
              ondismiss: async () => {
                try {
                  await verifyRazorpayPaymentViaEdge({
                    order_id: res.order_id,
                    guest_access_token: res.guest_access_token || null,
                    razorpay_order_id: rpInit.razorpay_order_id,
                    action: "cancelled",
                  });
                } catch {
                  // Non-blocking audit update on dismissal
                }
                setOpError(`Payment cancelled for order ${res.order_number}. You can retry payment or place again.`);
              },
            },
          });
          rzp.on("payment.failed", async (failEvt) => {
            try {
              await verifyRazorpayPaymentViaEdge({
                order_id: res.order_id,
                guest_access_token: res.guest_access_token || null,
                razorpay_order_id: rpInit.razorpay_order_id,
                action: "failed",
                error_code: failEvt?.error?.code,
                error_description: failEvt?.error?.description,
              });
            } catch {
              // Ignore telemetry failure
            }
            setOpError(failEvt?.error?.description || "Payment failed at Razorpay. Please retry.");
          });
          rzp.open();
          return;
        } catch (edgeErr) {
          if (isLiveMode) {
            setOpError(edgeErr.message || "Unable to start secure Razorpay checkout. Verify Edge Functions and keys.");
            return;
          }
          // Offline / local test fallback only when in razorpay_test without deployed Edge Function
          setRpTestOrder(res);
          return;
        }
      }
      await clearBag();
      navigate(`/order-confirmation?order=${encodeURIComponent(res.order_number)}&id=${encodeURIComponent(res.order_id)}`);
    },
    onError: (err) => setOpError(err.message),
  });

  if (cartLines.length === 0) {
    return (
      <div className="mx-auto max-w-xl px-4 py-16">
        <EmptyState
          title={isWholesale ? "Your wholesale order bag is empty" : "Your bag is empty"}
          description={
            isWholesale
              ? "Add at least 20 units from our Wholesale B2B catalogue to unlock bulk business pricing."
              : "Add a valid product variant before proceeding to checkout."
          }
          action={
            <Button onClick={() => navigate(isWholesale ? "/b2b" : "/shop")}>
              {isWholesale ? "Browse Wholesale B2B Catalogue" : "Browse Shop"}
            </Button>
          }
        />
      </div>
    );
  }

  return (
    <div className="mx-auto max-w-[1440px] px-4 md:px-8 lg:px-12 py-10 space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-2 border-b border-[var(--subtle-border)] pb-4">
        <div>
          <div className="flex flex-wrap items-center gap-2">
            <h1 className="font-display text-4xl md:text-5xl font-bold uppercase">
              {isWholesale ? "Wholesale Business Checkout" : "Checkout"}
            </h1>
            {isWholesale ? <Badge tone="accent">Min 20 Units • Wholesale Pricing</Badge> : null}
          </div>
          <p className="text-xs text-[var(--muted-text)] mt-1 flex items-center gap-1.5">
            {isWholesale ? (
              <Building2 className="h-3.5 w-3.5" aria-hidden="true" />
            ) : (
              <Lock className="h-3.5 w-3.5" aria-hidden="true" />
            )}
            {isWholesale
              ? "Dedicated business bulk ordering (minimum 20 total units), wholesale tier pricing, and GST invoicing."
              : "Delivery availability, shipping & order totals verified securely at checkout."}
          </p>
        </div>
        <div className="flex flex-wrap items-center gap-4 text-xs font-semibold">
          {isWholesale ? (
            <Link to="/b2b" className="underline">
              Add More Wholesale Products
            </Link>
          ) : null}
          {!auth.session ? (
            <Link to="/login" state={{ from: isWholesale ? "/b2b/checkout" : "/checkout" }} className="underline">
              Have an account? Sign in
            </Link>
          ) : null}
        </div>
      </div>

      {isWholesale ? (
        <div
          className={`rounded-2xl border p-4 flex flex-wrap items-center justify-between gap-3 text-sm ${
            wholesaleBlocked
              ? "border-amber-500/40 bg-amber-500/10 text-[var(--warning)]"
              : "border-emerald-500/30 bg-emerald-500/10 text-[var(--success)]"
          }`}
        >
          <div className="space-y-0.5">
            <p className="font-bold">
              {wholesaleBlocked
                ? `Wholesale Minimum Quantity Not Met (${wholesaleCheck.totalQty} / ${wholesaleCheck.minUnits} units)`
                : `Wholesale Minimum Met (${wholesaleCheck.totalQty} units in order)`}
            </p>
            <p className="text-xs">
              {wholesaleBlocked
                ? `Add ${wholesaleCheck.remaining} more unit(s) using the quantity controls in Order Summary or browse /b2b to proceed with wholesale pricing.`
                : "Wholesale bulk tier pricing and business invoicing are unlocked for this order."}
            </p>
          </div>
          <Badge tone={wholesaleBlocked ? "warning" : "success"}>
            {wholesaleCheck.totalQty} / {wholesaleCheck.minUnits} MIN UNITS
          </Badge>
        </div>
      ) : null}

      {opError ? <ErrorState message={opError} /> : null}
      {quoteQuery.isError ? <ErrorState message={quoteQuery.error.message} /> : null}
      {quoteBlocked ? (
        <div className="rounded-2xl border border-amber-500/40 bg-amber-500/10 p-4 flex items-start gap-3 text-sm text-[var(--warning)]">
          <AlertTriangle className="h-5 w-5 shrink-0 mt-0.5" aria-hidden="true" />
          <div className="flex-1 space-y-2">
            <div className="flex flex-wrap items-center gap-2">
              <p className="font-bold">{quote.blocker_title || "Checkout Paused — Store Settings Unconfirmed"}</p>
              {missingConfigs.map((cfg) => (
                <Badge key={cfg} tone="warning">
                  {cfg}
                </Badge>
              ))}
            </div>
            {missingDetails.length > 0 ? (
              <ul className="list-disc pl-5 text-xs space-y-1">
                {missingDetails.map((detail) => (
                  <li key={detail}>{detail}</li>
                ))}
              </ul>
            ) : (
              <p className="text-xs">{quote.blocker}</p>
            )}
            <div className="flex flex-wrap items-center gap-3 pt-1">
              {auth.isAdminStaff ? (
                <Link to="/admin/settings" className="text-xs font-bold underline text-[var(--ink)]">
                  Open Admin Settings to Confirm GST & Shipping
                </Link>
              ) : null}
              <button
                type="button"
                onClick={() => quoteQuery.refetch()}
                className="text-xs font-semibold underline text-[var(--ink)] cursor-pointer"
              >
                Re-check Store Settings
              </button>
            </div>
          </div>
        </div>
      ) : null}

      {/* Brutalist 3-Step Indicator */}
      <ol className="grid grid-cols-1 sm:grid-cols-3 brutalist-border brutalist-shadow-sm bg-[var(--surface)] divide-y-[3px] sm:divide-y-0 sm:divide-x-[3px] divide-[var(--brutalist-border-color)] text-xs font-bold uppercase tracking-[0.06em]" aria-label="Checkout progress steps">
        <li className="px-4 py-3 flex items-center justify-between bg-[#f04485] text-[#161616]">
          <span>01 // SHIPPING &amp; CONTACT</span>
          <span>ACTIVE</span>
        </li>
        <li className={`px-4 py-3 flex items-center justify-between ${quote?.ready ? "bg-[#1eb2f8] text-[#161616]" : "bg-[var(--soft-surface)] text-[var(--ink)]"}`}>
          <span>02 // DELIVERY &amp; PIN</span>
          <span>{quote?.ready ? "VERIFIED" : "PENDING"}</span>
        </li>
        <li className="px-4 py-3 flex items-center justify-between bg-[var(--surface)] text-[var(--ink)]">
          <span>03 // PAYMENT</span>
          <span>READY</span>
        </li>
      </ol>

      <form
        onSubmit={(e) => {
          e.preventDefault();
          setOpError("");
          if (!quote?.ready) return setOpError("Wait for a valid server quote before placing order.");
          placeMutation.mutate();
        }}
        className="grid grid-cols-1 lg:grid-cols-12 gap-8 items-start"
      >
        <div className="lg:col-span-7 space-y-6">
          <Card title={isWholesale ? "1. Business & Contact Details" : "1. Contact Details"}>
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <Input
                id="ck-name"
                label="Full Name"
                required
                value={contact.full_name}
                onChange={(e) => setContact({ ...contact, full_name: e.target.value })}
              />
              <Input
                id="ck-email"
                type="email"
                label={isWholesale ? "Business Email (for GST invoice & tracking)" : "Email (for order tracking & receipt)"}
                required
                value={contact.email}
                onChange={(e) => setContact({ ...contact, email: e.target.value })}
              />
              <Input
                id="ck-phone"
                type="tel"
                label="Phone"
                required
                value={contact.phone}
                onChange={(e) => setContact({ ...contact, phone: e.target.value })}
              />
              {isWholesale ? (
                <>
                  <Input
                    id="ck-company"
                    label="Company / Business Name"
                    required
                    value={companyName}
                    onChange={(e) => setCompanyDraft(e.target.value)}
                    placeholder="Registered business or store name"
                  />
                  <Input
                    id="ck-gstin"
                    label="Billing GSTIN (15-Char, Optional)"
                    value={billingGstin}
                    onChange={(e) => setBillingGstin(e.target.value.toUpperCase())}
                    placeholder="15-char GSTIN if registered"
                  />
                </>
              ) : null}
            </div>
            {!auth.session ? (
              <label className="mt-3 flex items-center gap-2 text-xs text-[var(--muted-text)] cursor-pointer">
                <input
                  type="checkbox"
                  checked={marketingConsent}
                  onChange={(e) => setMarketingConsent(e.target.checked)}
                  className="h-4 w-4"
                />
                <span>Optional: send seasonal offers & drop announcements</span>
              </label>
            ) : null}
          </Card>

          <Card
            title="2. Delivery PIN Check & Address"
            actions={
              <Button type="button" size="sm" variant="secondary" onClick={() => setMapModalOpen(true)}>
                <MapPin className="h-3.5 w-3.5" aria-hidden="true" />
                Update via Map
              </Button>
            }
          >
            {savedAddresses.length > 0 ? (
              <div className="mb-4 flex flex-wrap gap-2">
                {savedAddresses.map((a) => (
                  <button
                    key={a.id}
                    type="button"
                    onClick={() => {
                      resetLookup();
                      setAddress({
                        recipient_name: a.recipient_name,
                        phone: a.phone,
                        line1: a.line1,
                        line2: a.line2 || "",
                        city: a.city,
                        state: a.state,
                        pincode: a.pincode,
                      });
                    }}
                    className="rounded-lg border border-[var(--subtle-border)] px-3 py-2 text-left text-xs hover:border-[var(--ink)] cursor-pointer"
                  >
                    <strong>{a.label}:</strong> {a.line1}, {a.city} ({a.pincode})
                  </button>
                ))}
              </div>
            ) : null}

            {/* Step 2A: Enter PIN/ZIP first and check availability */}
            <div className="rounded-xl border border-[var(--subtle-border)] bg-[var(--soft-surface)] p-4 space-y-3 mb-4">
              <div className="flex flex-wrap items-end gap-2">
                <div className="flex-1 min-w-[200px]">
                  <Input
                    label="Step 1: Enter 6-Digit Delivery PIN / ZIP Code"
                    inputMode="numeric"
                    required
                    maxLength={6}
                    placeholder="Enter 6-digit PIN"
                    value={address.pincode}
                    onChange={(e) => handlePincodeInput(e.target.value)}
                  />
                </div>
                <Button
                  type="button"
                  variant="secondary"
                  disabled={!validPin || pinStatus.loading}
                  onClick={() => handlePincodeInput(address.pincode)}
                >
                  {pinStatus.loading ? "Checking..." : "Check Availability"}
                </Button>
              </div>

              {pinStatus.loading ? (
                <p className="text-xs text-[var(--muted-text)]">
                  Checking serviceability for PIN {address.pincode}...
                </p>
              ) : pinStatus.error ? (
                <p className="text-xs text-[var(--error)]">{pinStatus.error}</p>
              ) : pinStatus.result && !pinStatus.result.serviceable ? (
                <p className="text-xs text-[var(--error)] font-medium">
                  Delivery is currently unavailable for PIN {pinStatus.result.pincode || address.pincode}. Try another PIN or pick an area on the map.
                </p>
              ) : pinConfirmedServiceable ? (
                <p className="text-xs font-medium text-[var(--success)] flex items-center gap-1.5">
                  <CheckCircle2 className="h-3.5 w-3.5 shrink-0" aria-hidden="true" />
                  Delivery available for PIN {address.pincode}
                  {address.city || address.state ? ` (${[address.city, address.state].filter(Boolean).join(", ")})` : ""}
                  {quote?.ready ? ` • Est. ${quote.eta_min_days}–${quote.eta_max_days} days` : ""}
                </p>
              ) : (
                <p className="text-xs text-[var(--muted-text)]">
                  Enter your 6-digit PIN code to verify delivery availability first, or click Update via Map to locate your address.
                </p>
              )}
            </div>

            {/* Step 2B: Manual address typing (always editable; auto-updates when PIN / Map is used) */}
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                <Input
                  label="Recipient Name"
                  required
                  value={address.recipient_name}
                  onChange={(e) => setAddress({ ...address, recipient_name: e.target.value })}
                />
                <Input
                  label="Delivery Phone"
                  required
                  value={address.phone}
                  onChange={(e) => setAddress({ ...address, phone: e.target.value })}
                />
                <Input
                  label="Address Line 1 (House / Flat / Street)"
                  required
                  value={address.line1}
                  onChange={(e) => setAddress({ ...address, line1: e.target.value })}
                />
                <Input
                  label="Address Line 2 / Landmark (Optional)"
                  value={address.line2}
                  onChange={(e) => setAddress({ ...address, line2: e.target.value })}
                />
                <Input
                  label="City"
                  required
                  value={address.city}
                  onChange={(e) => setAddress({ ...address, city: e.target.value })}
                />
                <Input
                  label="State (Place of Supply)"
                  required
                  value={address.state}
                  onChange={(e) => setAddress({ ...address, state: e.target.value })}
                />
              </div>

            {quote?.ready ? (
              <p className="mt-3 text-xs font-medium text-[var(--success)] flex items-center gap-1.5">
                <Truck className="h-3.5 w-3.5" aria-hidden="true" />
                Serviceable ({quote.place_of_supply_city ? `${quote.place_of_supply_city}, ` : ""}{quote.place_of_supply_state}) • Est. {quote.eta_min_days}–{quote.eta_max_days} days •{" "}
                {codSupported && manualUpiEnabled
                  ? "COD & Manual UPI available"
                  : codSupported
                    ? "Cash on Delivery available"
                    : manualUpiEnabled
                      ? "Prepaid Manual UPI only"
                      : "Payment methods restricted"}
              </p>
            ) : null}
          </Card>

          <Card title="3. Payment Method (Academic Demo Safe Mode)">
            <div className="space-y-3">
              <label
                className={`flex items-start gap-3 brutalist-border p-4 ${
                  quote?.ready && !manualUpiEnabled ? "opacity-50 cursor-not-allowed" : "cursor-pointer hover:bg-[var(--soft-surface)]"
                }`}
              >
                <input
                  type="radio"
                  name="pay_method"
                  value="razorpay_manual_upi"
                  disabled={quote?.ready && !manualUpiEnabled}
                  checked={effectivePaymentMethod === "razorpay_manual_upi"}
                  onChange={() => setPaymentMethod("razorpay_manual_upi")}
                  className="mt-1 h-4 w-4"
                />
                <div className="text-sm">
                  <p className="font-semibold">
                    Manual UPI / QR <Badge tone="warning">{quote?.demo_mode === false ? "MANUAL VERIFY" : "DEMONSTRATION MODE"}</Badge>
                  </p>
                  <p className="text-xs text-[var(--muted-text)] mt-0.5">
                    {quote?.ready && !manualUpiEnabled
                      ? "Disabled in store payment configuration."
                      : "Creates a pending order with 30-min stock reservation, then lets you submit a simulated UTR reference for Admin verification. Zero real money movement."}
                  </p>
                </div>
              </label>

              <label
                className={`flex items-start gap-3 brutalist-border p-4 ${
                  quote?.ready && !codSupported ? "opacity-50 cursor-not-allowed" : "cursor-pointer hover:bg-[var(--soft-surface)]"
                }`}
              >
                <input
                  type="radio"
                  name="pay_method"
                  value="cod"
                  disabled={quote?.ready && !codSupported}
                  checked={effectivePaymentMethod === "cod"}
                  onChange={() => setPaymentMethod("cod")}
                  className="mt-1 h-4 w-4"
                />
                <div className="text-sm">
                  <p className="font-semibold">
                    Cash on Delivery (COD) <Badge tone={codSupported ? "accent" : "neutral"}>{codSupported ? "DEMO ENABLED" : "UNAVAILABLE"}</Badge>
                  </p>
                  <p className="text-xs text-[var(--muted-text)] mt-0.5">
                    {quote?.ready && !codEnabledInStore
                      ? "COD is disabled in Store Shipping Settings."
                      : quote?.ready && !quote.cod_available
                        ? "COD unavailable for entered PIN code."
                        : "Confirmed with cod_pending status in demonstration mode until Admin marks payment collected."}
                  </p>
                </div>
              </label>

              <label className="flex items-start gap-3 brutalist-border p-4 cursor-pointer hover:bg-[var(--soft-surface)]">
                <input
                  type="radio"
                  name="pay_method"
                  value="razorpay_test"
                  checked={effectivePaymentMethod === "razorpay_test"}
                  onChange={() => setPaymentMethod("razorpay_test")}
                  className="mt-1 h-4 w-4"
                />
                <div className="text-sm">
                  <p className="font-semibold">
                    Razorpay Test Mode (Sandbox) <Badge tone="accent">TEST MODE ONLY</Badge>
                  </p>
                  <p className="text-xs text-[var(--muted-text)] mt-0.5">
                    {getRazorpayTestKey()
                      ? "Uses your configured public rzp_test_* Sandbox key (zero real charges)."
                      : "Simulated Razorpay Sandbox modal for test authorization without real charges."}
                  </p>
                </div>
              </label>

              <label
                className={`flex items-start gap-3 brutalist-border p-4 ${
                  liveRazorpayEnabled ? "cursor-pointer hover:bg-[var(--soft-surface)]" : "bg-[var(--soft-surface)] cursor-not-allowed"
                }`}
              >
                <input
                  type="radio"
                  name="pay_method"
                  value="razorpay"
                  aria-label={liveRazorpayEnabled ? "Razorpay Online Payment" : "Live Razorpay Gateway (disabled in demonstration mode)"}
                  disabled={!liveRazorpayEnabled}
                  checked={effectivePaymentMethod === "razorpay"}
                  onChange={() => setPaymentMethod("razorpay")}
                  className="mt-1 h-4 w-4"
                />
                <div className="text-sm">
                  <p className="font-semibold">
                    Razorpay Online Payment (UPI, Cards, Netbanking){" "}
                    <Badge tone={liveRazorpayEnabled ? "success" : "neutral"}>
                      {liveRazorpayEnabled ? "VERIFIED GATEWAY" : "DISABLED IN DEMO"}
                    </Badge>
                  </p>
                  <p className="text-xs text-[var(--muted-text)] mt-0.5">
                    {liveRazorpayEnabled
                      ? "Creates a secure server Razorpay Order, verifies payment signature & fetches transaction status before confirming."
                      : "Enable Live Razorpay Payments in Admin Settings & deploy Edge Functions to activate live gateway checkout."}
                  </p>
                </div>
              </label>
            </div>
          </Card>
        </div>

        <Card title={isWholesale ? "Wholesale Order Summary" : "Order Summary"} className="lg:col-span-5 lg:sticky lg:top-24 space-y-4">
          <ul className="divide-y divide-[var(--subtle-border)] text-xs">
            {hydratedCart.map((line) => {
              const unitPaise = line.detail?.selling_price_paise || 0;
              const maxStock = Math.max(line.qty, Number(line.detail?.available_qty || WHOLESALE_MAX_LINE_QTY));
              return (
                <li key={line.variant_id} className="py-2.5 flex items-center justify-between gap-2">
                  <div className="min-w-0 flex-1">
                    <p>
                      <strong>{line.detail?.product_title || "Item"}</strong> ({line.detail?.size_label || "ONE SIZE"} / {line.detail?.color_name}) × {line.qty}
                    </p>
                    {isWholesale ? (
                      <div className="mt-1.5 inline-flex items-center rounded-md border border-[var(--control-border)]">
                        <button
                          type="button"
                          aria-label={`Decrease wholesale qty for ${line.detail?.product_title || "item"}`}
                          onClick={() => updateBagQty(line.variant_id, line.qty - 1, maxStock, WHOLESALE_MAX_LINE_QTY)}
                          className="inline-flex h-8 w-8 items-center justify-center hover:bg-[var(--soft-surface)] cursor-pointer"
                        >
                          <Minus className="h-3 w-3" />
                        </button>
                        <input
                          type="number"
                          min="1"
                          max={maxStock}
                          aria-label={`Wholesale quantity for ${line.detail?.product_title || "item"}`}
                          value={line.qty}
                          onChange={(e) => {
                            const val = parseInt(e.target.value, 10);
                            if (Number.isInteger(val) && val > 0) {
                              updateBagQty(line.variant_id, val, maxStock, WHOLESALE_MAX_LINE_QTY);
                            }
                          }}
                          className="h-8 w-14 border-x border-[var(--subtle-border)] bg-transparent text-center text-xs font-semibold tabular-nums"
                        />
                        <button
                          type="button"
                          aria-label={`Increase wholesale qty for ${line.detail?.product_title || "item"}`}
                          disabled={line.qty >= maxStock}
                          onClick={() => updateBagQty(line.variant_id, line.qty + 1, maxStock, WHOLESALE_MAX_LINE_QTY)}
                          className="inline-flex h-8 w-8 items-center justify-center hover:bg-[var(--soft-surface)] disabled:opacity-40 cursor-pointer"
                        >
                          <Plus className="h-3 w-3" />
                        </button>
                      </div>
                    ) : null}
                  </div>
                  <span className="font-semibold tabular-nums">
                    {formatInrFromPaise(unitPaise * line.qty)}
                  </span>
                </li>
              );
            })}
          </ul>

          {/* Coupon Box */}
          <div className="flex gap-2 items-end pt-2 border-t border-[var(--subtle-border)]">
            <Input
              id="ck-coupon"
              label="Coupon Code"
              value={couponInput}
              onChange={(e) => setCouponInput(e.target.value.toUpperCase())}
              placeholder="Enter promo code"
            />
            <Button
              type="button"
              variant="secondary"
              size="sm"
              onClick={() => setAppliedCoupon(couponInput.trim().toUpperCase())}
            >
              <Tag className="h-3.5 w-3.5" aria-hidden="true" /> Apply
            </Button>
            {appliedCoupon ? (
              <Button
                type="button"
                variant="ghost"
                size="sm"
                onClick={() => {
                  setCouponInput("");
                  setAppliedCoupon("");
                }}
              >
                Clear
              </Button>
            ) : null}
          </div>

          {quote?.ready ? (
            <dl className="space-y-2 border-t border-[var(--subtle-border)] pt-3 text-sm tabular-nums">
              {isWholesale ? (
                <>
                  <div className="flex justify-between">
                    <dt className="text-[var(--muted-text)]">Pricing Mode</dt>
                    <dd className="uppercase font-semibold">WHOLESALE ({wholesaleCheck.totalQty} units)</dd>
                  </div>
                  {quote.wholesale_savings_paise > 0 ? (
                    <div className="flex justify-between text-[var(--success)]">
                      <dt>Wholesale Tier Savings</dt>
                      <dd>-{formatInrFromPaise(quote.wholesale_savings_paise)}</dd>
                    </div>
                  ) : null}
                </>
              ) : null}
              <div className="flex justify-between">
                <dt className="text-[var(--muted-text)]">Subtotal</dt>
                <dd>{formatInrFromPaise(quote.subtotal_paise)}</dd>
              </div>
              {quote.discount_paise > 0 ? (
                <div className="flex justify-between text-[var(--success)]">
                  <dt>Discount ({quote.coupon_code || "Promo"})</dt>
                  <dd>-{formatInrFromPaise(quote.discount_paise)}</dd>
                </div>
              ) : null}
              <div className="flex justify-between">
                <dt className="text-[var(--muted-text)]">
                  Shipping ({quote.shipping_type === "fixed" ? "Fixed" : "Standard"})
                </dt>
                <dd>{quote.shipping_paise === 0 ? "FREE" : formatInrFromPaise(quote.shipping_paise)}</dd>
              </div>
              {quote.free_threshold_paise != null ? (
                <p className="text-xs text-[var(--muted-text)]">
                  {quote.shipping_paise === 0
                    ? `Unlocked free shipping (order meets ${formatInrFromPaise(quote.free_threshold_paise)} threshold).`
                    : `Add ${formatInrFromPaise(quote.free_shipping_remaining_paise || 0)} more for free shipping above ${formatInrFromPaise(quote.free_threshold_paise)}.`}
                </p>
              ) : null}
              {isWholesale || quote.is_gst_registered ? (
                <div className="flex justify-between text-xs text-[var(--muted-text)]">
                  <dt>
                    {quote.is_gst_registered === false
                      ? "GST (Unregistered Seller — No Tax Charged)"
                      : `GST (${quote.is_intra_state ? "CGST + SGST" : "IGST"}, ${quote.tax_inclusive ? "included in item price" : "added"})`}
                  </dt>
                  <dd>
                    {quote.is_gst_registered === false
                      ? formatInrFromPaise(0)
                      : quote.is_intra_state
                        ? `${formatInrFromPaise(quote.cgst_paise)} + ${formatInrFromPaise(quote.sgst_paise)}`
                        : formatInrFromPaise(quote.igst_paise)}
                  </dd>
                </div>
              ) : null}
              <div className="flex justify-between text-xs text-[var(--muted-text)]">
                <dt>Estimated Delivery & Returns</dt>
                <dd>
                  {quote.eta_min_days}–{quote.eta_max_days} days • {quote.return_window_days || 7}-day returns
                </dd>
              </div>
              <div className="flex justify-between border-t border-[var(--subtle-border)] pt-3 text-lg font-bold">
                <dt>Payable Total ({quote.currency || "INR"})</dt>
                <dd>{formatInrFromPaise(quote.total_paise)}</dd>
              </div>
              {!isWholesale ? (
                <p className="text-[11px] text-[var(--muted-text)]">Inclusive of all applicable taxes.</p>
              ) : null}
            </dl>
          ) : wholesaleBlocked ? (
            <p className="text-xs font-medium text-[var(--warning)]">
              Add {wholesaleCheck.remaining} more unit(s) (minimum 20 total units) to compute wholesale pricing.
            </p>
          ) : (
            <p className="text-xs text-[var(--muted-text)]">
              Enter and verify your 6-digit delivery PIN code to view your order total.
            </p>
          )}

          <Button
            type="submit"
            size="lg"
            className="w-full min-h-[54px]"
            disabled={wholesaleBlocked || !quote?.ready || (!codSupported && !manualUpiEnabled && !liveRazorpayEnabled && effectivePaymentMethod !== "razorpay_test") || placeMutation.isPending}
          >
            {placeMutation.isPending
              ? "Placing Order..."
              : isWholesale
                ? "Confirm & Place Wholesale Order"
                : "Confirm & Place Order"}
          </Button>
        </Card>
      </form>

      <DeliveryMapModal
        key={mapModalOpen ? `map-${address.pincode}-${address.city}` : "map-closed"}
        open={mapModalOpen}
        onClose={() => setMapModalOpen(false)}
        initialQuery={[address.line1, address.city, address.state, address.pincode].filter(Boolean).join(", ")}
        onApplyAddress={handleApplyMapAddress}
      />

      <Modal
        open={Boolean(rpTestOrder)}
        onClose={() => setRpTestOrder(null)}
        title="Razorpay Test Mode Simulator (Zero Real Charge)"
        maxWidth="max-w-md"
      >
        <div className="space-y-4 text-xs">
          <div className="rounded-xl border border-amber-500/40 bg-amber-500/10 p-3">
            <strong>TEST MODE SIMULATION:</strong> Order <strong>{rpTestOrder?.order_number}</strong> created cleanly. Choose a test outcome below (no real money is transferred).
          </div>
          <div className="flex flex-wrap gap-2 justify-end">
            <Button
              type="button"
              variant="danger"
              onClick={() => {
                setRpTestOrder(null);
                setOpError("Simulated Razorpay Test Mode payment cancelled by user.");
              }}
            >
              Simulate Failure
            </Button>
            <Button
              type="button"
              onClick={async () => {
                const sim = createSimulatedRazorpayTestPayment(rpTestOrder?.order_number);
                await clearBag();
                const url = `/order-confirmation?order=${encodeURIComponent(rpTestOrder.order_number)}&id=${encodeURIComponent(rpTestOrder.order_id)}&rp_test=${encodeURIComponent(sim.razorpay_payment_id)}`;
                setRpTestOrder(null);
                navigate(url);
              }}
            >
              Simulate Test Success
            </Button>
          </div>
        </div>
      </Modal>
    </div>
  );
}
