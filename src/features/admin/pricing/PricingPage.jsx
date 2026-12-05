import { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Calculator } from "lucide-react";
import {
  Badge,
  Button,
  Card,
  ErrorState,
  Input,
  PageHeader,
  Select,
} from "../../../components/ui/Primitives.jsx";
import { requireClient, runQuery } from "../../../services/adminApi.js";
import { formatInrFromPaise, inrToPaise } from "../../../lib/money.js";
import { calculateGstBreakdown } from "../../../lib/tax.js";
import { taxRateSchema } from "../../../lib/validators.js";
import { useAuth } from "../../../app/AuthContext.jsx";

export function PricingPage() {
  const auth = useAuth();
  const qc = useQueryClient();
  const [opError, setOpError] = useState("");
  const [taxForm, setTaxForm] = useState({
    tax_class_id: "",
    hsn_code: "6404",
    description: "",
    rate_percent: 12,
    effective_from: "2026-12-01",
    effective_to: "",
  });
  const [tierForm, setTierForm] = useState({ product_id: "", min_qty: 5, discount_percent: 10 });
  const [promoForm, setPromoForm] = useState({
    code: "",
    name: "",
    promo_type: "coupon",
    discount_type: "percentage",
    discount_value: 1000,
    min_order_inr: 1500,
  });

  // Live GST preview calculator state
  const [calcAmount, setCalcAmount] = useState(4999);
  const [calcRate, setCalcRate] = useState(12);
  const [calcIntra, setCalcIntra] = useState(true);
  const [calcInclusive, setCalcInclusive] = useState(true);

  const pricingQuery = useQuery({
    queryKey: ["admin-pricing"],
    queryFn: async () => {
      const sb = requireClient();
      const [taxClasses, taxRates, tiers, promotions, products] = await Promise.all([
        runQuery(sb.from("tax_classes").select("*").order("code")),
        runQuery(sb.from("tax_rates").select("*, tax_classes(code)").order("effective_from", { ascending: false })),
        runQuery(sb.from("price_tiers").select("*, products(title)").order("min_qty")),
        runQuery(sb.from("promotions").select("*").order("created_at", { ascending: false })),
        runQuery(sb.from("products").select("id, title").order("title")),
      ]);
      return { taxClasses, taxRates, tiers, promotions, products };
    },
  });

  const addTaxRateMutation = useMutation({
    mutationFn: async (values) => {
      const parsed = taxRateSchema.parse(values);
      const sb = requireClient();
      return runQuery(
        sb.from("tax_rates").insert({
          tax_class_id: parsed.tax_class_id,
          hsn_code: parsed.hsn_code,
          description: parsed.description,
          rate_bps: Math.round(parsed.rate_percent * 100),
          effective_from: parsed.effective_from,
          effective_to: parsed.effective_to || null,
        })
      );
    },
    onSuccess: () => {
      setOpError("");
      setTaxForm({ ...taxForm, description: "" });
      qc.invalidateQueries({ queryKey: ["admin-pricing"] });
    },
    onError: (err) => setOpError(err.message),
  });

  const addTierMutation = useMutation({
    mutationFn: async (values) => {
      const sb = requireClient();
      return runQuery(
        sb.from("price_tiers").insert({
          product_id: values.product_id,
          min_qty: Number(values.min_qty),
          discount_bps: Math.round(Number(values.discount_percent) * 100),
        })
      );
    },
    onSuccess: () => {
      setOpError("");
      qc.invalidateQueries({ queryKey: ["admin-pricing"] });
    },
    onError: (err) => setOpError(err.message),
  });

  const addPromoMutation = useMutation({
    mutationFn: async (values) => {
      const sb = requireClient();
      return runQuery(
        sb.from("promotions").insert({
          code: values.code ? values.code.toUpperCase() : null,
          name: values.name,
          promo_type: values.promo_type,
          discount_type: values.discount_type,
          discount_value: Number(values.discount_value),
          min_order_paise: inrToPaise(values.min_order_inr),
        })
      );
    },
    onSuccess: () => {
      setOpError("");
      setPromoForm({ ...promoForm, code: "", name: "" });
      qc.invalidateQueries({ queryKey: ["admin-pricing"] });
    },
    onError: (err) => setOpError(err.message),
  });

  if (pricingQuery.isLoading) return <p className="text-sm text-[var(--muted-text)]">Loading pricing & tax rules...</p>;
  if (pricingQuery.isError) return <ErrorState message={pricingQuery.error.message} onRetry={pricingQuery.refetch} />;

  const { taxClasses, taxRates, tiers, promotions, products } = pricingQuery.data;

  const gstSample = calculateGstBreakdown({
    lineTotalPaise: inrToPaise(Number(calcAmount) || 0),
    rateBps: Math.round((Number(calcRate) || 0) * 100),
    isIntraState: calcIntra,
    isInclusive: calcInclusive,
  });

  return (
    <div className="space-y-6">
      <PageHeader
        breadcrumb="Module E • Pricing, Tax & Promotions"
        title="B2B Tiers, Effective HSN GST & Promotions"
        description="Configure effective-dated HSN GST rules, non-overlapping B2B tiers, and promotional campaigns. Stacking remains disabled until configured."
      />

      {opError ? <ErrorState message={opError} /> : null}

      <Card
        title="Deterministic GST Breakdown Preview"
        subtitle="Uses integer-paise arithmetic matching server invoice snapshots (not a legal tax filing claim)."
      >
        <div className="grid grid-cols-1 sm:grid-cols-4 gap-3">
          <Input label="Line Amount (INR)" type="number" value={calcAmount} onChange={(e) => setCalcAmount(e.target.value)} />
          <Input label="GST Rate (%)" type="number" value={calcRate} onChange={(e) => setCalcRate(e.target.value)} />
          <Select label="Supply Type" value={calcIntra ? "intra" : "inter"} onChange={(e) => setCalcIntra(e.target.value === "intra")}>
            <option value="intra">Intra-state (CGST + SGST)</option>
            <option value="inter">Inter-state (IGST)</option>
          </Select>
          <Select label="Mode" value={calcInclusive ? "inc" : "exc"} onChange={(e) => setCalcInclusive(e.target.value === "inc")}>
            <option value="inc">Tax Inclusive</option>
            <option value="exc">Tax Exclusive</option>
          </Select>
        </div>
        <div className="mt-4 grid grid-cols-2 sm:grid-cols-5 gap-3 rounded-xl bg-[var(--soft-surface)] p-4 text-xs">
          <div><span className="text-[var(--muted-text)]">Taxable</span><p className="font-semibold text-sm">{formatInrFromPaise(gstSample.taxablePaise)}</p></div>
          <div><span className="text-[var(--muted-text)]">CGST</span><p className="font-semibold text-sm">{formatInrFromPaise(gstSample.cgstPaise)}</p></div>
          <div><span className="text-[var(--muted-text)]">SGST</span><p className="font-semibold text-sm">{formatInrFromPaise(gstSample.sgstPaise)}</p></div>
          <div><span className="text-[var(--muted-text)]">IGST</span><p className="font-semibold text-sm">{formatInrFromPaise(gstSample.igstPaise)}</p></div>
          <div><span className="text-[var(--muted-text)]">Grand Total</span><p className="font-bold text-sm">{formatInrFromPaise(gstSample.grandTotalPaise)}</p></div>
        </div>
      </Card>

      <Card title="Effective-Dated HSN GST Rates">
        <form
          onSubmit={(e) => {
            e.preventDefault();
            addTaxRateMutation.mutate(taxForm);
          }}
          className="mb-4 grid grid-cols-1 sm:grid-cols-3 lg:grid-cols-6 gap-2 items-end"
        >
          <Select label="Tax Class" value={taxForm.tax_class_id} onChange={(e) => setTaxForm({ ...taxForm, tax_class_id: e.target.value })}>
            <option value="">Select...</option>
            {taxClasses.map((tc) => <option key={tc.id} value={tc.id}>{tc.code}</option>)}
          </Select>
          <Input label="HSN Code" value={taxForm.hsn_code} onChange={(e) => setTaxForm({ ...taxForm, hsn_code: e.target.value })} />
          <Input label="Description" value={taxForm.description} onChange={(e) => setTaxForm({ ...taxForm, description: e.target.value })} />
          <Input label="Rate (%)" type="number" value={taxForm.rate_percent} onChange={(e) => setTaxForm({ ...taxForm, rate_percent: e.target.value })} />
          <Input label="Effective From" type="date" value={taxForm.effective_from} onChange={(e) => setTaxForm({ ...taxForm, effective_from: e.target.value })} />
          <Button type="submit" disabled={!auth.can("pricing:write")}><Calculator className="h-4 w-4" /> Add Rate</Button>
        </form>
        <ul className="divide-y divide-[var(--subtle-border)] text-sm">
          {taxRates.map((tr) => (
            <li key={tr.id} className="py-2 flex flex-wrap justify-between gap-2">
              <span><strong>HSN {tr.hsn_code}</strong> — {tr.description} ({tr.tax_classes?.code})</span>
              <span><Badge tone="accent">{(tr.rate_bps / 100).toFixed(2)}%</Badge> from {tr.effective_from}</span>
            </li>
          ))}
        </ul>
      </Card>

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <Card title="B2B Quantity Price Tiers (Overlap-Protected)">
          <form
            onSubmit={(e) => {
              e.preventDefault();
              addTierMutation.mutate(tierForm);
            }}
            className="mb-4 grid grid-cols-1 sm:grid-cols-4 gap-2 items-end"
          >
            <Select label="Product" value={tierForm.product_id} onChange={(e) => setTierForm({ ...tierForm, product_id: e.target.value })}>
              <option value="">Select...</option>
              {products.map((p) => <option key={p.id} value={p.id}>{p.title}</option>)}
            </Select>
            <Input label="Min Qty" type="number" min={2} value={tierForm.min_qty} onChange={(e) => setTierForm({ ...tierForm, min_qty: e.target.value })} />
            <Input label="Discount %" type="number" value={tierForm.discount_percent} onChange={(e) => setTierForm({ ...tierForm, discount_percent: e.target.value })} />
            <Button type="submit" disabled={!auth.can("pricing:write")}>Add Tier</Button>
          </form>
          <ul className="divide-y divide-[var(--subtle-border)] text-sm">
            {tiers.map((t) => (
              <li key={t.id} className="py-2 flex justify-between">
                <span>{t.products?.title} (MOQ {t.min_qty}+)</span>
                <Badge tone="success">{(t.discount_bps / 100).toFixed(1)}% off</Badge>
              </li>
            ))}
          </ul>
        </Card>

        <Card title="Promotions & Coupons">
          <form
            onSubmit={(e) => {
              e.preventDefault();
              addPromoMutation.mutate(promoForm);
            }}
            className="mb-4 grid grid-cols-1 sm:grid-cols-3 gap-2 items-end"
          >
            <Input label="Code" placeholder="SEEKIN10" value={promoForm.code} onChange={(e) => setPromoForm({ ...promoForm, code: e.target.value })} />
            <Input label="Campaign Name" required value={promoForm.name} onChange={(e) => setPromoForm({ ...promoForm, name: e.target.value })} />
            <Button type="submit" disabled={!auth.can("pricing:write")}>Create Promo</Button>
          </form>
          <ul className="divide-y divide-[var(--subtle-border)] text-sm">
            {promotions.map((pr) => (
              <li key={pr.id} className="py-2 flex justify-between">
                <span><strong>{pr.code || pr.promo_type}</strong> — {pr.name}</span>
                <Badge>{pr.discount_type === "percentage" ? `${pr.discount_value / 100}%` : formatInrFromPaise(pr.discount_value)}</Badge>
              </li>
            ))}
          </ul>
        </Card>
      </div>
    </div>
  );
}
