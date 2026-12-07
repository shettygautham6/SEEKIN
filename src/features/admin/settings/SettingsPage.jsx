import { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { AlertTriangle, Check, CheckCircle2, Lock, RotateCcw, Save, ShieldAlert, Sparkles } from "lucide-react";
import {
  Badge,
  Button,
  Card,
  EmptyState,
  ErrorState,
  Input,
  PageHeader,
} from "../../../components/ui/Primitives.jsx";
import { confirmStoreSettings, requireClient, runQuery } from "../../../services/adminApi.js";
import { getCanonicalAppUrl } from "../../../lib/appUrl.js";
import { bannerSchema, pincodeSchema } from "../../../lib/validators.js";
import { formatInrFromPaise } from "../../../lib/money.js";
import {
  buildValidatedSettingsPayloads,
  commercialRulesSchema,
  hydrateSettingsFormFromDb,
  INDIAN_STATES_AND_UTS,
  inspectSettingsReadiness,
  PROPOSED_DEMO_DEFAULTS,
} from "../../../lib/settingsConfig.js";
import { useAuth } from "../../../app/AuthContext.jsx";

function formatSettingError(err) {
  if (!err) return "Failed to save settings";
  if (err.issues?.length) {
    return err.issues.map((i) => i.message).join(" • ");
  }
  const msg = err.message || String(err);
  if (msg.includes("admin_confirm_store_settings") && (msg.includes("Could not find") || msg.includes("404"))) {
    return "Database RPC admin_confirm_store_settings is not installed yet. Run checkout_settings_fix.sql in Supabase SQL Editor first.";
  }
  return msg;
}

export function SettingsPage() {
  const auth = useAuth();
  const qc = useQueryClient();
  const [tab, setTab] = useState("settings");
  const [opError, setOpError] = useState("");
  const [savedNotice, setSavedNotice] = useState("");
  const [formDraft, setFormDraft] = useState(null);
  const [bizDraft, setBizDraft] = useState(null);

  const [pinForm, setPinForm] = useState({
    pincode: "",
    city: "",
    state: "Karnataka",
    is_serviceable: true,
    cod_available: true,
    eta_min_days: 3,
    eta_max_days: 7,
  });
  const [bannerForm, setBannerForm] = useState({
    title: "",
    subtitle: "",
    image_path: "",
    alt_text: "",
    target_url: "/collections/sneakers",
    sort_order: 0,
    is_active: false,
  });
  const [editingBannerId, setEditingBannerId] = useState(null);
  const [contentDraft, setContentDraft] = useState(null);

  const opsQuery = useQuery({
    queryKey: ["admin-ops-settings"],
    queryFn: async () => {
      const sb = requireClient();
      const [settings, pincodes, banners, notifications, auditLogs, contentSections] = await Promise.all([
        runQuery(sb.from("settings").select("*").order("key")),
        runQuery(sb.from("serviceable_pincodes").select("*").order("pincode")),
        runQuery(sb.from("banners").select("*").order("sort_order")),
        runQuery(sb.from("notifications").select("*").order("created_at", { ascending: false }).limit(50)),
        runQuery(sb.from("audit_logs").select("*, profiles(email)").order("created_at", { ascending: false }).limit(50)),
        runQuery(sb.from("content_sections").select("id, section_key, title, body, is_published").order("section_key")),
      ]);
      return { settings, pincodes, banners, notifications, auditLogs, contentSections };
    },
  });

  function invalidateStoreSettingsCaches() {
    qc.invalidateQueries({ queryKey: ["admin-ops-settings"] });
    qc.invalidateQueries({ queryKey: ["unconfigured-settings-banner"] });
    qc.invalidateQueries({ queryKey: ["admin-orders"] });
    qc.invalidateQueries({ queryKey: ["admin-marketplace"] });
    qc.invalidateQueries({ queryKey: ["storefront-quote"] });
    qc.invalidateQueries({ queryKey: ["storefront-home"] });
  }

  const confirmAllMutation = useMutation({
    mutationFn: async (currentDraft) => {
      if (!auth.isOwner || !auth.can("settings:write")) {
        throw new Error("Only the verified Store Owner can confirm store settings.");
      }
      if (!auth.isMfaVerified) {
        throw new Error("TOTP MFA verification (aal2) is required before confirming store settings.");
      }
      const payloads = buildValidatedSettingsPayloads(currentDraft);
      return confirmStoreSettings(payloads);
    },
    onSuccess: () => {
      setOpError("");
      setFormDraft(null);
      setSavedNotice("Store GST, shipping, delivery estimates, and return policy validated, confirmed, and audited.");
      invalidateStoreSettingsCaches();
    },
    onError: (err) => setOpError(formatSettingError(err)),
  });

  const saveCommercialMutation = useMutation({
    mutationFn: async (currentDraft) => {
      if (!auth.isOwner || !auth.can("settings:write")) {
        throw new Error("Only the Store Owner can update commercial rules.");
      }
      if (!auth.isMfaVerified) {
        throw new Error("TOTP MFA verification (aal2) is required.");
      }
      const parsed = commercialRulesSchema.parse(currentDraft);
      const sb = requireClient();
      return runQuery(
        sb
          .from("settings")
          .update({
            value_json: {
              coupon_stacking: parsed.coupon_stacking,
              default_seller_commission_bps: Math.round(Number(parsed.default_seller_commission_percent) * 100),
              b2b_enabled: parsed.b2b_enabled,
              cost_method: "weighted_avg",
              demo_mode: Boolean(currentDraft.demo_mode),
            },
            is_configured: true,
            updated_by: auth.profile?.id,
          })
          .eq("key", "commercial_rules")
      );
    },
    onSuccess: () => {
      setOpError("");
      setFormDraft(null);
      setSavedNotice("Commercial commission & B2B rules confirmed and saved.");
      invalidateStoreSettingsCaches();
    },
    onError: (err) => setOpError(formatSettingError(err)),
  });

  const saveBusinessConfigMutation = useMutation({
    mutationFn: async (draft) => {
      if (!auth.isOwner || !auth.can("settings:write")) {
        throw new Error("Only the Store Owner can update business profile & invoice settings.");
      }
      if (!auth.isMfaVerified) {
        throw new Error("TOTP MFA verification (aal2) is required.");
      }
      const sb = requireClient();
      const rows = [
        {
          key: "business_profile",
          value_json: {
            legal_name: String(draft.legal_name || "").trim() || "SNEAKIN Retail",
            brand_name: String(draft.brand_name || "").trim() || "SNEAKIN — Best or Nothing",
            address: String(draft.address || "").trim(),
            support_email: String(draft.support_email || "").trim(),
            support_phone: String(draft.support_phone || "").trim(),
            website_url: String(draft.website_url || "").trim(),
          },
          is_configured: Boolean(String(draft.legal_name || "").trim() && String(draft.address || "").trim()),
          is_public_safe: true,
          updated_by: auth.profile?.id,
        },
        {
          key: "invoice_config",
          value_json: {
            prefix: String(draft.invoice_prefix || "INV").trim().toUpperCase(),
            demo_prefix: String(draft.demo_prefix || "INV-DEMO").trim().toUpperCase(),
            auto_issue_on_paid: Boolean(draft.auto_issue_on_paid),
            auto_issue_on_cod: Boolean(draft.auto_issue_on_cod),
            footer_note: String(draft.footer_note || "").trim(),
          },
          is_configured: true,
          is_public_safe: false,
          updated_by: auth.profile?.id,
        },
        {
          key: "notification_config",
          value_json: {
            email_provider: draft.email_provider || "queued_only",
            sender_name: String(draft.sender_name || "SNEAKIN Orders").trim(),
            sender_email: String(draft.sender_email || "").trim(),
            send_order_confirmation: Boolean(draft.send_order_confirmation),
            send_payment_receipt: Boolean(draft.send_payment_receipt),
            send_refund_notice: Boolean(draft.send_refund_notice),
          },
          is_configured: true,
          is_public_safe: false,
          updated_by: auth.profile?.id,
        },
      ];
      return runQuery(sb.from("settings").upsert(rows, { onConflict: "key" }));
    },
    onSuccess: () => {
      setOpError("");
      setBizDraft(null);
      setSavedNotice("Business profile, GST invoice formatting, and email preferences saved.");
      invalidateStoreSettingsCaches();
    },
    onError: (err) => setOpError(formatSettingError(err)),
  });

  const addPinMutation = useMutation({
    mutationFn: async (values) => {
      const parsed = pincodeSchema.parse(values);
      const sb = requireClient();
      return runQuery(sb.from("serviceable_pincodes").upsert(parsed));
    },
    onSuccess: () => {
      setOpError("");
      setSavedNotice("Serviceable PIN code saved.");
      setPinForm({ ...pinForm, pincode: "", city: "" });
      invalidateStoreSettingsCaches();
    },
    onError: (err) => setOpError(formatSettingError(err)),
  });

  const addBannerMutation = useMutation({
    mutationFn: async (values) => {
      const parsed = bannerSchema.parse(values);
      const sb = requireClient();
      return runQuery(editingBannerId
        ? sb.from("banners").update(parsed).eq("id", editingBannerId).select("id").single()
        : sb.from("banners").insert(parsed));
    },
    onSuccess: () => {
      setEditingBannerId(null);
      setBannerForm({ title: "", subtitle: "", image_path: "", alt_text: "", target_url: "/collections/sneakers", sort_order: 0, is_active: false });
      qc.invalidateQueries({ queryKey: ["admin-ops-settings"] });
      qc.invalidateQueries({ queryKey: ["storefront-home"] });
    },
    onError: (err) => setOpError(formatSettingError(err)),
  });

  const markReadMutation = useMutation({
    mutationFn: async (id) => {
      const sb = requireClient();
      return runQuery(sb.from("notifications").update({ delivery_status: "read" }).eq("id", id));
    },
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ["admin-ops-settings"] });
      qc.invalidateQueries({ queryKey: ["unread-notifications-count"] });
    },
  });

  const saveContentMutation = useMutation({
    mutationFn: async ({ id, title, body, is_published }) => {
      if (!title.trim() || !body.trim()) throw new Error("A title and content are required.");
      return runQuery(requireClient().from("content_sections")
        .update({ title: title.trim(), body: body.trim(), is_published, updated_at: new Date().toISOString() })
        .eq("id", id).select("id").single());
    },
    onSuccess: () => {
      setOpError("");
      setContentDraft(null);
      qc.invalidateQueries({ queryKey: ["admin-ops-settings"] });
      qc.invalidateQueries({ queryKey: ["storefront-home"] });
    },
    onError: (error) => setOpError(formatSettingError(error)),
  });

  if (opsQuery.isLoading) return <p className="text-sm text-[var(--muted-text)]">Loading settings & logs...</p>;
  if (opsQuery.isError) return <ErrorState message={opsQuery.error.message} onRetry={opsQuery.refetch} />;

  const { settings, pincodes, banners, notifications, auditLogs, contentSections } = opsQuery.data;
  const savedForm = hydrateSettingsFormFromDb(settings);
  const form = formDraft ?? savedForm;
  const readiness = inspectSettingsReadiness(settings);
  const hasUnsavedDraft = formDraft !== null;
  const canConfirmOwner = auth.isOwner && auth.can("settings:write") && auth.isMfaVerified;

  function patchForm(patch) {
    setSavedNotice("");
    setFormDraft((prev) => ({ ...(prev ?? savedForm), ...patch }));
  }

  function applyProposedDemoDefaults() {
    const commConfirmed = settings.find((s) => s.key === "commercial_rules")?.is_configured;
    setOpError("");
    setSavedNotice(
      "Proposed academic demo defaults loaded into the form draft. Review your actual GST registration status and click 'Save & Confirm Store Configuration' to persist."
    );
    setFormDraft({
      ...PROPOSED_DEMO_DEFAULTS,
      gst_status: form.gst_status || "unregistered",
      gstin: form.gst_status === "registered" ? form.gstin : "",
      ...(commConfirmed
        ? {
            default_seller_commission_percent: savedForm.default_seller_commission_percent,
            b2b_enabled: savedForm.b2b_enabled,
            coupon_stacking: savedForm.coupon_stacking,
          }
        : {}),
    });
  }

  const gstSavedRow = settings.find((s) => s.key === "gst_config")?.value_json || {};
  const shipSavedRow = settings.find((s) => s.key === "shipping_config")?.value_json || {};
  const retSavedRow = settings.find((s) => s.key === "return_policy")?.value_json || {};
  const bizSavedRow = settings.find((s) => s.key === "business_profile")?.value_json || {};
  const invSavedRow = settings.find((s) => s.key === "invoice_config")?.value_json || {};
  const notifSavedRow = settings.find((s) => s.key === "notification_config")?.value_json || {};
  const savedBizForm = {
    legal_name: bizSavedRow.legal_name || "SNEAKIN Retail",
    brand_name: bizSavedRow.brand_name || "SNEAKIN — Best or Nothing",
    address: bizSavedRow.address || "",
    support_email: bizSavedRow.support_email || "",
    support_phone: bizSavedRow.support_phone || "",
    website_url: bizSavedRow.website_url || "",
    invoice_prefix: invSavedRow.prefix || "INV",
    demo_prefix: invSavedRow.demo_prefix || "INV-DEMO",
    auto_issue_on_paid: invSavedRow.auto_issue_on_paid ?? true,
    auto_issue_on_cod: invSavedRow.auto_issue_on_cod ?? true,
    footer_note: invSavedRow.footer_note || "All transactions follow SNEAKIN INR & GST billing policies.",
    email_provider: notifSavedRow.email_provider || "queued_only",
    sender_name: notifSavedRow.sender_name || "SNEAKIN Orders",
    sender_email: notifSavedRow.sender_email || "",
    send_order_confirmation: notifSavedRow.send_order_confirmation ?? true,
    send_payment_receipt: notifSavedRow.send_payment_receipt ?? true,
    send_refund_notice: notifSavedRow.send_refund_notice ?? true,
  };
  const bizForm = bizDraft ?? savedBizForm;
  function patchBizForm(patch) {
    setSavedNotice("");
    setBizDraft((prev) => ({ ...(prev ?? savedBizForm), ...patch }));
  }

  return (
    <div className="space-y-6">
      <PageHeader
        breadcrumb="Module H • Content, Shipping & Settings"
        title="Settings, Shipping PINs, Notifications & Audit"
        description="Configure and validate GST registration status, shipping rules, delivery estimates, return window, and academic demonstration mode."
      />

      {!auth.isOwner || !auth.isMfaVerified ? (
        <div className="rounded-xl border border-amber-500/40 bg-amber-500/10 p-3 flex items-start gap-2.5 text-xs text-[var(--warning)]">
          <Lock className="h-4 w-4 shrink-0 mt-0.5" aria-hidden="true" />
          <div>
            <p className="font-bold">Owner Authority + MFA (aal2) Required for Confirmation</p>
            <p className="mt-0.5">
              {!auth.isOwner
                ? "Your current role can inspect settings, but only the Store Owner can confirm checkout rules."
                : "Complete TOTP MFA verification (/admin/mfa) so RLS permits saving & confirming settings."}
            </p>
          </div>
        </div>
      ) : null}

      {opError ? <ErrorState message={opError} /> : null}
      {savedNotice ? (
        <p className="rounded-lg border border-emerald-500/30 bg-emerald-500/10 p-3 text-xs font-semibold text-[var(--success)]">
          {savedNotice}
        </p>
      ) : null}

      <div className="flex flex-wrap gap-2 border-b border-[var(--subtle-border)] pb-3">
        {[
          { id: "settings", label: "Store, GST & Shipping Settings" },
          { id: "shipping", label: `Shipping PINs (${pincodes.length})` },
          { id: "content", label: `Banners (${banners.length})` },
          { id: "notifications", label: `Notifications (${notifications.length})` },
          { id: "audit", label: `Audit Logs (${auditLogs.length})` },
        ].map((t) => (
          <Button key={t.id} size="sm" variant={tab === t.id ? "primary" : "secondary"} onClick={() => setTab(t.id)}>
            {t.label}
          </Button>
        ))}
      </div>

      {tab === "settings" ? (
        <div className="space-y-6">
          {/* Action bar & readiness summary */}
          <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
            <Card title="Live Checkout Readiness Diagnostics" className="lg:col-span-2">
              <div className="space-y-3">
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <div className="flex items-center gap-2">
                    {readiness.ready ? (
                      <CheckCircle2 className="h-5 w-5 text-[var(--success)]" aria-hidden="true" />
                    ) : (
                      <ShieldAlert className="h-5 w-5 text-[var(--warning)]" aria-hidden="true" />
                    )}
                    <span className="text-sm font-bold">
                      {readiness.ready
                        ? "Customer Checkout & Demo Order Creation Active"
                        : "Checkout Paused — Required Store Configuration Missing or Unconfirmed"}
                    </span>
                  </div>
                  <Badge tone={readiness.ready ? "success" : "warning"}>
                    {readiness.ready ? "CONFIRMED IN DB" : "ACTION REQUIRED"}
                  </Badge>
                </div>

                {!readiness.ready && readiness.missingDetails.length > 0 ? (
                  <ul className="rounded-lg border border-amber-500/30 bg-amber-500/10 p-3 space-y-1 text-xs text-[var(--warning)] list-disc pl-5">
                    {readiness.missingDetails.map((detail) => (
                      <li key={detail}>{detail}</li>
                    ))}
                  </ul>
                ) : null}

                {readiness.ready ? (
                  <div className="grid grid-cols-2 sm:grid-cols-4 gap-3 rounded-lg border border-[var(--subtle-border)] bg-[var(--soft-surface)] p-3 text-xs">
                    <div>
                      <p className="text-[var(--muted-text)]">Origin & Tax</p>
                      <p className="font-semibold">
                        {gstSavedRow.origin_state} • {gstSavedRow.is_gst_registered ? "Registered GST" : "Unregistered (No GST)"}
                      </p>
                    </div>
                    <div>
                      <p className="text-[var(--muted-text)]">Fixed Shipping</p>
                      <p className="font-semibold">
                        {formatInrFromPaise(shipSavedRow.fixed_fee_paise || 0)}
                        {shipSavedRow.free_threshold_paise != null
                          ? ` (Free ≥ ${formatInrFromPaise(shipSavedRow.free_threshold_paise)})`
                          : ""}
                      </p>
                    </div>
                    <div>
                      <p className="text-[var(--muted-text)]">Delivery & Return</p>
                      <p className="font-semibold">
                        {shipSavedRow.eta_min_days}–{shipSavedRow.eta_max_days} days • {retSavedRow.window_days || 7}-day returns
                      </p>
                    </div>
                    <div>
                      <p className="text-[var(--muted-text)]">Mode & Payments</p>
                      <p className="font-semibold">
                        {gstSavedRow.demo_mode ? "Academic Demo" : "Standard"} • Razorpay Live:{" "}
                        {shipSavedRow.live_razorpay_enabled ? "ON" : "OFF"}
                      </p>
                    </div>
                  </div>
                ) : null}

                <div className="flex flex-wrap items-center gap-2 pt-1">
                  <Button type="button" size="sm" variant="secondary" onClick={applyProposedDemoDefaults}>
                    <Sparkles className="h-3.5 w-3.5" aria-hidden="true" /> Load Proposed Demo Defaults (Draft)
                  </Button>
                  {hasUnsavedDraft ? (
                    <Button
                      type="button"
                      size="sm"
                      variant="ghost"
                      onClick={() => {
                        setFormDraft(null);
                        setOpError("");
                        setSavedNotice("");
                      }}
                    >
                      <RotateCcw className="h-3.5 w-3.5" aria-hidden="true" /> Reset Draft to Saved DB
                    </Button>
                  ) : null}
                  {hasUnsavedDraft ? <Badge tone="accent">Unsaved Draft Changes</Badge> : null}
                </div>
              </div>
            </Card>

            <Card title="Database Setting Flags">
              <ul className="divide-y divide-[var(--subtle-border)] text-xs">
                {settings.map((s) => (
                  <li key={s.key} className="py-2.5 flex justify-between items-center gap-2">
                    <div className="min-w-0">
                      <p className="font-mono font-semibold">{s.key}</p>
                      <p className="text-[var(--muted-text)] truncate">{s.description}</p>
                    </div>
                    <Badge tone={s.is_configured ? "success" : "warning"}>
                      {s.is_configured ? "Confirmed" : "Unconfirmed"}
                    </Badge>
                  </li>
                ))}
              </ul>
            </Card>
          </div>

          <form
            onSubmit={(e) => {
              e.preventDefault();
              confirmAllMutation.mutate(form);
            }}
            className="grid grid-cols-1 lg:grid-cols-2 gap-6"
          >
            {/* 1. Store Region, Academic Demo Mode & GST */}
            <Card title="1. Tax, Origin & GST Registration Status (gst_config)">
              <div className="space-y-4">
                <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
                  <Input label="Currency" value={form.currency} readOnly />
                  <Input label="Country" value={form.country} readOnly />
                  <label className="flex flex-col gap-1.5 text-sm">
                    <span className="font-medium text-[var(--ink)]">Origin State</span>
                    <select
                      value={form.origin_state}
                      onChange={(e) => patchForm({ origin_state: e.target.value })}
                      className="min-h-[44px] w-full rounded-lg border border-[var(--control-border)] bg-[var(--surface)] px-3 text-sm text-[var(--ink)]"
                    >
                      <option value="">Select state...</option>
                      {INDIAN_STATES_AND_UTS.map((st) => (
                        <option key={st} value={st}>
                          {st}
                        </option>
                      ))}
                    </select>
                  </label>
                </div>

                <div className="space-y-2 rounded-xl border border-[var(--subtle-border)] bg-[var(--soft-surface)] p-3">
                  <p className="text-xs font-bold uppercase tracking-[0.05em]">Owner GST Registration Status</p>
                  <label className="flex items-start gap-2.5 text-xs cursor-pointer">
                    <input
                      type="radio"
                      name="gst_status"
                      checked={form.gst_status === "unregistered"}
                      onChange={() => patchForm({ gst_status: "unregistered", gstin: "" })}
                      className="mt-0.5 h-4 w-4"
                    />
                    <span>
                      <strong>Unregistered Business (No GSTIN)</strong> — Legitimate unregistered configuration. No fake GSTIN is generated; customer receipts show ₹0 GST and clear supply/demo status.
                    </span>
                  </label>
                  <label className="flex items-start gap-2.5 text-xs cursor-pointer">
                    <input
                      type="radio"
                      name="gst_status"
                      checked={form.gst_status === "registered"}
                      onChange={() => patchForm({ gst_status: "registered" })}
                      className="mt-0.5 h-4 w-4"
                    />
                    <span>
                      <strong>GST Registered Business</strong> — Applies database <code>tax_rates</code> (HSN-based CGST+SGST / IGST) and requires your actual 15-character GSTIN.
                    </span>
                  </label>
                </div>

                <div className="grid grid-cols-1 sm:grid-cols-2 gap-3 items-end">
                  <Input
                    label="Owner GSTIN (15-char, Registered only)"
                    value={form.gstin}
                    disabled={form.gst_status !== "registered"}
                    placeholder={form.gst_status === "registered" ? "e.g. 29ABCDE1234F1Z5" : "Not required (Unregistered)"}
                    onChange={(e) => patchForm({ gstin: e.target.value.toUpperCase() })}
                  />
                  <div className="space-y-2 text-xs">
                    <label className="flex items-center gap-2 cursor-pointer">
                      <input
                        type="checkbox"
                        checked={form.tax_inclusive}
                        onChange={(e) => patchForm({ tax_inclusive: e.target.checked })}
                        className="h-4 w-4"
                      />
                      <span>Catalog selling prices include GST (MRP inclusive)</span>
                    </label>
                    <label className="flex items-center gap-2 cursor-pointer">
                      <input
                        type="checkbox"
                        checked={form.demo_mode}
                        onChange={(e) =>
                          patchForm({
                            demo_mode: e.target.checked,
                            ...(e.target.checked ? { live_razorpay_enabled: false } : {}),
                          })
                        }
                        className="h-4 w-4"
                      />
                      <span>
                        <strong>Academic Demonstration Mode</strong> (labels checkout &amp; receipts <code>DEMO</code>)
                      </span>
                    </label>
                  </div>
                </div>
              </div>
            </Card>

            {/* 2. Shipping, Thresholds & Demo Payments */}
            <Card title="2. Fixed Shipping, Delivery Estimate & Payment Modes (shipping_config)">
              <div className="space-y-4">
                <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
                  <label className="flex flex-col gap-1.5 text-sm">
                    <span className="font-medium text-[var(--ink)]">Shipping Type</span>
                    <select
                      value={form.shipping_type}
                      onChange={(e) => patchForm({ shipping_type: e.target.value })}
                      className="min-h-[44px] w-full rounded-lg border border-[var(--control-border)] bg-[var(--surface)] px-3 text-sm text-[var(--ink)]"
                    >
                      <option value="fixed">Fixed Per Order</option>
                    </select>
                  </label>
                  <Input
                    label="Fixed Shipping Charge (INR)"
                    type="number"
                    min="0"
                    step="1"
                    placeholder="e.g. 49"
                    value={form.fixed_fee_inr}
                    onChange={(e) => patchForm({ fixed_fee_inr: e.target.value })}
                  />
                  <Input
                    label="Free Shipping Above (INR)"
                    type="number"
                    min="0"
                    step="1"
                    placeholder="e.g. 1999"
                    value={form.free_threshold_inr}
                    onChange={(e) => patchForm({ free_threshold_inr: e.target.value })}
                  />
                </div>

                <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
                  <Input
                    label="Min Delivery Estimate (Days)"
                    type="number"
                    min="0"
                    max="60"
                    placeholder="3"
                    value={form.eta_min_days}
                    onChange={(e) => patchForm({ eta_min_days: e.target.value })}
                  />
                  <Input
                    label="Max Delivery Estimate (Days)"
                    type="number"
                    min="1"
                    max="60"
                    placeholder="7"
                    value={form.eta_max_days}
                    onChange={(e) => patchForm({ eta_max_days: e.target.value })}
                  />
                  <div className="flex items-end pb-2 text-xs text-[var(--muted-text)]">
                    PIN code serviceability & COD overrides are managed in the Shipping PINs tab.
                  </div>
                </div>

                <Input
                  label="Warehouse / Pickup Dispatch Address"
                  placeholder="Full origin warehouse address for dispatch & labels"
                  value={form.pickup_address}
                  onChange={(e) => patchForm({ pickup_address: e.target.value })}
                />

                <div className="rounded-xl border border-[var(--subtle-border)] bg-[var(--soft-surface)] p-3 space-y-2 text-xs">
                  <p className="font-bold uppercase tracking-[0.05em]">Checkout Payment Modes</p>
                  <label className="flex items-center gap-2 cursor-pointer">
                    <input
                      type="checkbox"
                      checked={form.cod_enabled}
                      onChange={(e) => patchForm({ cod_enabled: e.target.checked })}
                      className="h-4 w-4"
                    />
                    <span>Cash on Delivery (COD) — Enabled in Demonstration Mode (for COD-serviceable PINs)</span>
                  </label>
                  <label className="flex items-center gap-2 cursor-pointer">
                    <input
                      type="checkbox"
                      checked={form.manual_upi_enabled}
                      onChange={(e) => patchForm({ manual_upi_enabled: e.target.checked })}
                      className="h-4 w-4"
                    />
                    <span>Manual UPI / QR Reference — Demonstration Mode (admin UTR verification)</span>
                  </label>
                  <label className={`flex items-center gap-2 ${form.demo_mode ? "opacity-60 cursor-not-allowed" : "cursor-pointer"}`}>
                    <input
                      type="checkbox"
                      checked={form.live_razorpay_enabled}
                      disabled={form.demo_mode}
                      onChange={(e) => patchForm({ live_razorpay_enabled: e.target.checked })}
                      className="h-4 w-4"
                    />
                    <span>
                      Live Razorpay Gateway Payments (UPI, Cards, Netbanking via Edge Functions)
                      {form.demo_mode
                        ? " — Uncheck Demonstration Mode above to enable Test/Live Razorpay API checkout"
                        : " — Requires VITE_RAZORPAY_*_KEY_ID & Supabase RAZORPAY_KEY_SECRET"}
                    </span>
                  </label>
                </div>
              </div>
            </Card>

            {/* 3. Return Policy */}
            <Card title="3. Customer Return Window & Eligibility (return_policy)">
              <div className="space-y-4">
                <div className="grid grid-cols-1 sm:grid-cols-2 gap-3 items-end">
                  <Input
                    label="Return Window (Days)"
                    type="number"
                    min="1"
                    max="60"
                    value={form.return_window_days}
                    onChange={(e) => patchForm({ return_window_days: e.target.value })}
                  />
                  <div className="space-y-2 text-xs pb-1">
                    <label className="flex items-center gap-2 cursor-pointer">
                      <input
                        type="checkbox"
                        checked={form.unused_with_tags}
                        onChange={(e) => patchForm({ unused_with_tags: e.target.checked })}
                        className="h-4 w-4"
                      />
                      <span>Require unused item with original tags & box</span>
                    </label>
                    <label className="flex items-center gap-2 cursor-pointer">
                      <input
                        type="checkbox"
                        checked={form.exchange_supported}
                        onChange={(e) => patchForm({ exchange_supported: e.target.checked })}
                        className="h-4 w-4"
                      />
                      <span>Allow size/variant exchanges within window</span>
                    </label>
                  </div>
                </div>

                <label className="flex items-start gap-2.5 rounded-xl border border-[var(--subtle-border)] p-3 text-xs cursor-pointer">
                  <input
                    type="checkbox"
                    checked={form.exclusions_confirmed}
                    onChange={(e) => patchForm({ exclusions_confirmed: e.target.checked })}
                    className="mt-0.5 h-4 w-4"
                  />
                  <span>
                    I confirm the <strong>{form.return_window_days || 7}-day return & inspection policy</strong> rules shown on Product & Policy pages.
                  </span>
                </label>
              </div>
            </Card>

            {/* 4. Commercial Rules + Primary Save & Confirm CTA */}
            <Card title="4. Retail Commercial Settings">
              <div className="space-y-4">
                <div className="grid grid-cols-1 sm:grid-cols-2 gap-3 items-end">
                  <div className="space-y-2 text-xs pb-1">
<label className="flex items-center gap-2 cursor-pointer">
                      <input
                        type="checkbox"
                        checked={form.coupon_stacking}
                        onChange={(e) => patchForm({ coupon_stacking: e.target.checked })}
                        className="h-4 w-4"
                      />
                      <span>Allow multi-coupon stacking (off recommended)</span>
                    </label>
                  </div>
                </div>

                <div className="border-t border-[var(--subtle-border)] pt-4 flex flex-wrap items-center justify-between gap-3">
                  <p className="text-xs text-[var(--muted-text)] max-w-md">
                    Owner validation checks GST status rules, INR shipping fee, delivery window, pickup address, payment methods, and return window before unlocking Checkout.
                  </p>
                  <div className="flex flex-wrap gap-2">
                    <Button
                      type="button"
                      variant="secondary"
                      size="sm"
                      disabled={!canConfirmOwner || saveCommercialMutation.isPending}
                      onClick={() => saveCommercialMutation.mutate(form)}
                    >
                      Save Commission Only
                    </Button>
                    <Button
                      type="submit"
                      disabled={!canConfirmOwner || confirmAllMutation.isPending}
                    >
                      <Save className="h-4 w-4" aria-hidden="true" />
                      {confirmAllMutation.isPending ? "Validating & Confirming..." : "Save & Confirm Store Configuration"}
                    </Button>
                  </div>
                </div>
              </div>
            </Card>
          </form>

          {/* 5. Business Profile, GST Invoice Formatting & Email Preferences */}
          <form
            onSubmit={(e) => {
              e.preventDefault();
              saveBusinessConfigMutation.mutate(bizForm);
            }}
          >
            <Card
              title="5. Business Profile, GST Invoice & Email Notification Settings"
              subtitle="Non-secret storefront, invoice PDF, and notification details. Payment & email API secrets live strictly in Supabase Edge Function Secrets."
            >
              <div className="space-y-4">
                <div className="rounded-lg border border-[var(--subtle-border)] bg-[var(--soft-surface)] p-3 text-xs flex flex-wrap items-center justify-between gap-2">
                  <span>
                    Canonical Frontend URL (<code>VITE_APP_URL</code>):{" "}
                    <strong className="font-mono">{getCanonicalAppUrl() || "Not set (using window origin)"}</strong>
                  </span>
                  <span className="text-[var(--muted-text)]">Used for Auth redirects, emails &amp; checkout metadata</span>
                </div>

                <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
                  <Input
                    label="Legal Business Name"
                    value={bizForm.legal_name}
                    onChange={(e) => patchBizForm({ legal_name: e.target.value })}
                  />
                  <Input
                    label="Storefront Brand Name"
                    value={bizForm.brand_name}
                    onChange={(e) => patchBizForm({ brand_name: e.target.value })}
                  />
                  <Input
                    label="Production Website URL"
                    placeholder="https://sneakin.in"
                    value={bizForm.website_url}
                    onChange={(e) => patchBizForm({ website_url: e.target.value })}
                  />
                  <Input
                    label="Support Email"
                    type="email"
                    placeholder="support@yourdomain.com"
                    value={bizForm.support_email}
                    onChange={(e) => patchBizForm({ support_email: e.target.value })}
                  />
                  <Input
                    label="Support Phone"
                    placeholder="+91-XXXXXXXXXX"
                    value={bizForm.support_phone}
                    onChange={(e) => patchBizForm({ support_phone: e.target.value })}
                  />
                  <Input
                    label="Registered Address"
                    placeholder="Store address shown on GST tax invoices"
                    value={bizForm.address}
                    onChange={(e) => patchBizForm({ address: e.target.value })}
                  />
                </div>

                <div className="grid grid-cols-1 sm:grid-cols-3 gap-3 border-t border-[var(--subtle-border)] pt-4">
                  <Input
                    label="Live Invoice Prefix"
                    value={bizForm.invoice_prefix}
                    onChange={(e) => patchBizForm({ invoice_prefix: e.target.value })}
                  />
                  <Input
                    label="Demo Invoice Prefix"
                    value={bizForm.demo_prefix}
                    onChange={(e) => patchBizForm({ demo_prefix: e.target.value })}
                  />
                  <Input
                    label="Invoice Footer Note"
                    value={bizForm.footer_note}
                    onChange={(e) => patchBizForm({ footer_note: e.target.value })}
                  />
                  <label className="flex flex-col gap-1.5 text-sm">
                    <span className="font-medium text-[var(--ink)]">Transactional Email Mode</span>
                    <select
                      value={bizForm.email_provider}
                      onChange={(e) => patchBizForm({ email_provider: e.target.value })}
                      className="min-h-[44px] w-full rounded-lg border border-[var(--control-border)] bg-[var(--surface)] px-3 text-sm text-[var(--ink)]"
                    >
                      <option value="queued_only">In-App Queue Only (No External SMTP)</option>
                      <option value="resend">Resend API (Edge Function Secret: RESEND_API_KEY)</option>
                    </select>
                  </label>
                  <Input
                    label="Sender Display Name"
                    value={bizForm.sender_name}
                    onChange={(e) => patchBizForm({ sender_name: e.target.value })}
                  />
                  <Input
                    label="Verified Sender Email"
                    type="email"
                    placeholder="orders@yourdomain.com"
                    value={bizForm.sender_email}
                    onChange={(e) => patchBizForm({ sender_email: e.target.value })}
                  />
                </div>

                <div className="flex flex-wrap gap-4 text-xs">
                  <label className="flex items-center gap-2 cursor-pointer">
                    <input
                      type="checkbox"
                      checked={bizForm.auto_issue_on_paid}
                      onChange={(e) => patchBizForm({ auto_issue_on_paid: e.target.checked })}
                      className="h-4 w-4"
                    />
                    <span>Auto-issue invoice on payment capture</span>
                  </label>
                  <label className="flex items-center gap-2 cursor-pointer">
                    <input
                      type="checkbox"
                      checked={bizForm.send_order_confirmation}
                      onChange={(e) => patchBizForm({ send_order_confirmation: e.target.checked })}
                      className="h-4 w-4"
                    />
                    <span>Send Order Confirmation email</span>
                  </label>
                  <label className="flex items-center gap-2 cursor-pointer">
                    <input
                      type="checkbox"
                      checked={bizForm.send_refund_notice}
                      onChange={(e) => patchBizForm({ send_refund_notice: e.target.checked })}
                      className="h-4 w-4"
                    />
                    <span>Send Refund Notice email</span>
                  </label>
                </div>

                <div className="flex justify-end">
                  <Button type="submit" disabled={!canConfirmOwner || saveBusinessConfigMutation.isPending}>
                    <Save className="h-4 w-4" aria-hidden="true" />
                    {saveBusinessConfigMutation.isPending ? "Saving..." : "Save Business, Invoice & Email Preferences"}
                  </Button>
                </div>
              </div>
            </Card>
          </form>
        </div>
      ) : null}

      {tab === "shipping" ? (
        <Card title="Serviceable PIN Codes & COD Matrix">
          <form
            onSubmit={(e) => {
              e.preventDefault();
              addPinMutation.mutate(pinForm);
            }}
            className="mb-4 grid grid-cols-2 sm:grid-cols-6 gap-2 items-end"
          >
            <Input
              label="PIN"
              maxLength={6}
              placeholder="560001"
              value={pinForm.pincode}
              onChange={(e) => setPinForm({ ...pinForm, pincode: e.target.value })}
            />
            <Input
              label="City"
              placeholder="Bengaluru"
              value={pinForm.city}
              onChange={(e) => setPinForm({ ...pinForm, city: e.target.value })}
            />
            <Input
              label="State"
              value={pinForm.state}
              onChange={(e) => setPinForm({ ...pinForm, state: e.target.value })}
            />
            <Input
              label="Min ETA (Days)"
              type="number"
              min="0"
              value={pinForm.eta_min_days}
              onChange={(e) => setPinForm({ ...pinForm, eta_min_days: e.target.value })}
            />
            <Input
              label="Max ETA (Days)"
              type="number"
              min="0"
              value={pinForm.eta_max_days}
              onChange={(e) => setPinForm({ ...pinForm, eta_max_days: e.target.value })}
            />
            <div className="flex flex-col gap-2">
              <label className="flex items-center gap-1.5 text-xs cursor-pointer">
                <input
                  type="checkbox"
                  checked={pinForm.cod_available}
                  onChange={(e) => setPinForm({ ...pinForm, cod_available: e.target.checked })}
                />
                <span>COD Allowed</span>
              </label>
              <Button type="submit" disabled={!auth.can("settings:write") || !auth.isMfaVerified}>
                Save PIN
              </Button>
            </div>
          </form>
          {pincodes.length === 0 ? (
            <EmptyState title="No serviceable PIN codes configured" />
          ) : (
            <ul className="divide-y divide-[var(--subtle-border)] text-sm">
              {pincodes.map((p) => (
                <li key={p.pincode} className="py-2 flex flex-wrap justify-between gap-2">
                  <span>
                    <strong className="font-mono">{p.pincode}</strong> — {p.city}, {p.state}
                    {!p.is_serviceable ? " (Paused)" : ""}
                  </span>
                  <span className="text-xs text-[var(--muted-text)]">
                    PIN ETA: {p.eta_min_days}–{p.eta_max_days} days • COD: {p.cod_available ? "Yes" : "Prepaid only"}
                  </span>
                </li>
              ))}
            </ul>
          )}
        </Card>
      ) : null}

      {tab === "content" ? (
        <div className="space-y-5">
        <Card title="Homepage Banners & Safe Link Validation">
          <form
            onSubmit={(e) => {
              e.preventDefault();
              addBannerMutation.mutate(bannerForm);
            }}
            className="mb-4 grid grid-cols-1 sm:grid-cols-4 gap-2 items-end"
          >
            <Input label="Title" value={bannerForm.title} onChange={(e) => setBannerForm({ ...bannerForm, title: e.target.value })} />
            <Input label="Subtitle" value={bannerForm.subtitle} onChange={(e) => setBannerForm({ ...bannerForm, subtitle: e.target.value })} />
            <Input label="Approved image path" value={bannerForm.image_path} onChange={(e) => setBannerForm({ ...bannerForm, image_path: e.target.value })} />
            <Input label="Alt Text" value={bannerForm.alt_text} onChange={(e) => setBannerForm({ ...bannerForm, alt_text: e.target.value })} />
            <Input label="Target URL (/ or https://)" value={bannerForm.target_url} onChange={(e) => setBannerForm({ ...bannerForm, target_url: e.target.value })} />
            <Input label="Display order" type="number" min={0} value={bannerForm.sort_order} onChange={(e) => setBannerForm({ ...bannerForm, sort_order: e.target.value })} />
            <label className="flex min-h-11 items-center gap-2">
              <input type="checkbox" checked={bannerForm.is_active} onChange={(e) => setBannerForm({ ...bannerForm, is_active: e.target.checked })} /> Active
            </label>
            <Button type="submit" disabled={!auth.can("content:write") || addBannerMutation.isPending}>{editingBannerId ? "Save Banner" : "Add Banner"}</Button>
            {editingBannerId && <Button type="button" variant="secondary" disabled={addBannerMutation.isPending} onClick={() => {
              setEditingBannerId(null);
              setBannerForm({ title: "", subtitle: "", image_path: "", alt_text: "", target_url: "/collections/sneakers", sort_order: 0, is_active: false });
            }}>Cancel edit</Button>}
          </form>
          {banners.length === 0 ? <EmptyState title="No banners configured" /> : (
            <ul className="divide-y divide-[var(--subtle-border)] text-sm">
              {banners.map((b) => (
                <li key={b.id} className="py-2 flex flex-wrap items-center justify-between gap-2">
                  <span>{b.title} ({b.target_url || "No link"})</span>
                  <Badge tone={b.is_active ? "success" : "neutral"}>{b.is_active ? "Active" : "Draft"}</Badge>
                  <Button type="button" size="sm" variant="secondary" disabled={!auth.can("content:write") || addBannerMutation.isPending} onClick={() => {
                    setEditingBannerId(b.id);
                    setBannerForm({ title: b.title, subtitle: b.subtitle || "", image_path: b.image_path, alt_text: b.alt_text, target_url: b.target_url || "", sort_order: b.sort_order, is_active: b.is_active });
                  }} aria-label={`Edit banner ${b.title}`}>Edit</Button>
                </li>
              ))}
            </ul>
          )}
        </Card>
        <Card title="Published information and policies">
          {contentSections.length ? (
            <Select label="Select a content section" value={contentDraft?.id || ""} disabled={!auth.can("content:write") || saveContentMutation.isPending}
              onChange={(event) => setContentDraft(contentSections.find((section) => section.id === event.target.value) || null)}>
              <option value="">Choose section</option>
              {contentSections.map((section) => <option key={section.id} value={section.id}>{section.title}</option>)}
            </Select>
          ) : <EmptyState title="No content sections configured" />}
          {contentDraft && <form className="mt-4 space-y-3" onSubmit={(event) => {
            event.preventDefault();
            if (auth.can("content:write") && !saveContentMutation.isPending) saveContentMutation.mutate(contentDraft);
          }}>
            <Input label="Section title" required value={contentDraft.title} onChange={(event) => setContentDraft({ ...contentDraft, title: event.target.value })} />
            <label className="grid gap-2 text-sm font-semibold">
              Section content
              <textarea rows={6} required value={contentDraft.body} onChange={(event) => setContentDraft({ ...contentDraft, body: event.target.value })}
                className="rounded-lg border border-[var(--control-border)] bg-[var(--surface)] p-3 font-normal" />
            </label>
            <label className="flex min-h-11 items-center gap-2">
              <input type="checkbox" checked={contentDraft.is_published}
                onChange={(event) => setContentDraft({ ...contentDraft, is_published: event.target.checked })} /> Published
            </label>
            <Button type="submit" disabled={saveContentMutation.isPending || !auth.can("content:write")}>Save section</Button>
          </form>}
        </Card>
        </div>
      ) : null}

      {tab === "notifications" ? (
        <Card title="In-App Alerts & Outbox Queue (No Live Messages Sent)">
          {notifications.length === 0 ? (
            <EmptyState title="No notifications" />
          ) : (
            <ul className="divide-y divide-[var(--subtle-border)] text-sm">
              {notifications.map((n) => (
                <li key={n.id} className="py-3 flex justify-between items-center gap-3">
                  <div>
                    <p className="font-semibold">{n.title} <Badge>{n.category}</Badge></p>
                    <p className="text-xs text-[var(--muted-text)]">{n.message}</p>
                  </div>
                  {n.delivery_status === "unread" ? (
                    <Button size="sm" variant="secondary" onClick={() => markReadMutation.mutate(n.id)}>
                      <Check className="h-3.5 w-3.5" /> Mark read
                    </Button>
                  ) : (
                    <Badge tone="neutral">{n.delivery_status}</Badge>
                  )}
                </li>
              ))}
            </ul>
          )}
        </Card>
      ) : null}

      {tab === "audit" ? (
        <Card title="Immutable Audit Logs (Redacted)">
          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead>
                <tr className="border-b border-[var(--subtle-border)] uppercase text-[var(--muted-text)]">
                  <th className="py-2 pr-3">Timestamp</th>
                  <th className="py-2 pr-3">Actor</th>
                  <th className="py-2 pr-3">Action</th>
                  <th className="py-2 pr-3">Entity</th>
                  <th className="py-2">Reason</th>
                </tr>
              </thead>
              <tbody>
                {auditLogs.map((a) => (
                  <tr key={a.id} className="border-b border-[var(--subtle-border)]">
                    <td className="py-2 pr-3">{new Date(a.created_at).toLocaleString("en-IN")}</td>
                    <td className="py-2 pr-3">{a.profiles?.email || "System"}</td>
                    <td className="py-2 pr-3 font-mono">{a.action}</td>
                    <td className="py-2 pr-3">{a.entity_type}</td>
                    <td className="py-2">{a.reason || "—"}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </Card>
      ) : null}
    </div>
  );
}
