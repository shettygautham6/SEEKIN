import { describe, expect, it } from "vitest";
import {
  buildValidatedSettingsPayloads,
  hydrateSettingsFormFromDb,
  inspectSettingsReadiness,
  PROPOSED_DEMO_DEFAULTS,
} from "@/lib/settingsConfig.js";
import { calculateGstBreakdown } from "@/lib/tax.js";

describe("store settings readiness diagnostics", () => {
  it("identifies both unconfirmed gst_config and shipping_config with exact missing fields", () => {
    const diag = inspectSettingsReadiness([
      {
        key: "gst_config",
        is_configured: false,
        value_json: { is_gst_registered: false, gstin: null, origin_state: null },
      },
      {
        key: "shipping_config",
        is_configured: false,
        value_json: { fixed_fee_paise: null, free_threshold_paise: null, pickup_address: null },
      },
      {
        key: "return_policy",
        is_configured: false,
        value_json: { window_days: 7, exclusions_confirmed: false },
      },
    ]);

    expect(diag.ready).toBe(false);
    expect(diag.gstOk).toBe(false);
    expect(diag.shipOk).toBe(false);
    expect(diag.missingConfigs).toEqual(["gst_config", "shipping_config"]);
    expect(diag.missingDetails.some((d) => d.includes("origin_state"))).toBe(true);
    expect(diag.missingDetails.some((d) => d.includes("fixed_fee_paise"))).toBe(true);
    expect(diag.missingDetails.some((d) => d.includes("pickup_address"))).toBe(true);
    expect(diag.missingDetails.some((d) => d.includes("eta_min_days"))).toBe(true);
  });

  it("blocks checkout if is_configured is true in DB while required fields remain null or invalid", () => {
    const diag = inspectSettingsReadiness([
      {
        key: "gst_config",
        is_configured: true,
        value_json: { is_gst_registered: true, gstin: "INVALID", origin_state: "Karnataka" },
      },
      {
        key: "shipping_config",
        is_configured: true,
        value_json: {
          fixed_fee_paise: 4900,
          free_threshold_paise: 199900,
          pickup_address: "Bengaluru Hub",
          eta_min_days: 3,
          eta_max_days: 7,
        },
      },
    ]);

    expect(diag.ready).toBe(false);
    expect(diag.gstOk).toBe(false);
    expect(diag.shipOk).toBe(true);
    expect(diag.missingDetails.some((d) => d.includes("15-character GSTIN"))).toBe(true);
  });
});

describe("DB hydration and Owner validation workflow", () => {
  it("hydrates blank values faithfully from unconfirmed DB rows without masking nulls", () => {
    const draft = hydrateSettingsFormFromDb([
      { key: "gst_config", is_configured: false, value_json: { is_gst_registered: false, origin_state: null } },
      { key: "shipping_config", is_configured: false, value_json: { fixed_fee_paise: null, pickup_address: null } },
      { key: "commercial_rules", is_configured: false, value_json: { default_seller_commission_bps: null } },
    ]);

    expect(draft.origin_state).toBe("");
    expect(draft.fixed_fee_inr).toBe("");
    expect(draft.free_threshold_inr).toBe("");
    expect(draft.eta_min_days).toBe("");
    expect(draft.pickup_address).toBe("");
    expect(draft.default_seller_commission_percent).toBe("");
  });

  it("builds valid payloads for legitimate unregistered business using proposed demo defaults", () => {
    const payloads = buildValidatedSettingsPayloads(PROPOSED_DEMO_DEFAULTS);

    expect(payloads.gst_config.currency).toBe("INR");
    expect(payloads.gst_config.country).toBe("India");
    expect(payloads.gst_config.origin_state).toBe("Karnataka");
    expect(payloads.gst_config.is_gst_registered).toBe(false);
    expect(payloads.gst_config.gstin).toBeNull();
    expect(payloads.gst_config.demo_mode).toBe(true);

    expect(payloads.shipping_config.shipping_type).toBe("fixed");
    expect(payloads.shipping_config.fixed_fee_paise).toBe(4900);
    expect(payloads.shipping_config.free_threshold_paise).toBe(199900);
    expect(payloads.shipping_config.eta_min_days).toBe(3);
    expect(payloads.shipping_config.eta_max_days).toBe(7);
    expect(payloads.shipping_config.cod_enabled).toBe(true);
    expect(payloads.shipping_config.manual_upi_enabled).toBe(true);
    expect(payloads.shipping_config.live_razorpay_enabled).toBe(false);

    expect(payloads.return_policy.window_days).toBe(7);
    expect(payloads.return_policy.exclusions_confirmed).toBe(true);

    const readiness = inspectSettingsReadiness([
      { key: "gst_config", is_configured: true, value_json: payloads.gst_config },
      { key: "shipping_config", is_configured: true, value_json: payloads.shipping_config },
      { key: "return_policy", is_configured: true, value_json: payloads.return_policy },
      { key: "commercial_rules", is_configured: true, value_json: payloads.commercial_rules },
    ]);
    expect(readiness.ready).toBe(true);
    expect(readiness.missingDetails).toEqual([]);
  });

  it("rejects empty numeric strings, invalid GSTIN, inverted ETA, and live Razorpay in demo mode", () => {
    expect(() =>
      buildValidatedSettingsPayloads({
        ...PROPOSED_DEMO_DEFAULTS,
        fixed_fee_inr: "",
      })
    ).toThrow();

    expect(() =>
      buildValidatedSettingsPayloads({
        ...PROPOSED_DEMO_DEFAULTS,
        gst_status: "registered",
        gstin: "BADGSTIN",
      })
    ).toThrow(/15-character Indian GSTIN/);

    expect(() =>
      buildValidatedSettingsPayloads({
        ...PROPOSED_DEMO_DEFAULTS,
        gst_status: "unregistered",
        gstin: "29ABCDE1234F1Z5",
      })
    ).toThrow(/never fabricate a GSTIN/);

    expect(() =>
      buildValidatedSettingsPayloads({
        ...PROPOSED_DEMO_DEFAULTS,
        eta_min_days: 7,
        eta_max_days: 3,
      })
    ).toThrow(/Maximum estimated delivery days/);

    expect(() =>
      buildValidatedSettingsPayloads({
        ...PROPOSED_DEMO_DEFAULTS,
        live_razorpay_enabled: true,
        demo_mode: true,
      })
    ).toThrow(/Live Razorpay gateway/);
  });

  it("accepts a valid 15-character GSTIN when gst_status is registered and supports zero tax when unregistered", () => {
    const reg = buildValidatedSettingsPayloads({
      ...PROPOSED_DEMO_DEFAULTS,
      gst_status: "registered",
      gstin: "29abcde1234f1z5",
    });
    expect(reg.gst_config.is_gst_registered).toBe(true);
    expect(reg.gst_config.gstin).toBe("29ABCDE1234F1Z5");

    const unregTax = calculateGstBreakdown({
      lineTotalPaise: 149900,
      rateBps: 0,
      isIntraState: true,
      isInclusive: true,
    });
    expect(unregTax.taxPaise).toBe(0);
    expect(unregTax.grandTotalPaise).toBe(149900);
  });
});
