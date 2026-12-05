import { z } from "zod";
import { inrToPaise, paiseToInr } from "./money.js";

export const INDIAN_GSTIN_REGEX = /^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z]{1}[1-9A-Z]{1}Z[0-9A-Z]{1}$/;

export const INDIAN_STATES_AND_UTS = [
  "Andhra Pradesh",
  "Arunachal Pradesh",
  "Assam",
  "Bihar",
  "Chhattisgarh",
  "Goa",
  "Gujarat",
  "Haryana",
  "Himachal Pradesh",
  "Jharkhand",
  "Karnataka",
  "Kerala",
  "Madhya Pradesh",
  "Maharashtra",
  "Manipur",
  "Meghalaya",
  "Mizoram",
  "Nagaland",
  "Odisha",
  "Punjab",
  "Rajasthan",
  "Sikkim",
  "Tamil Nadu",
  "Telangana",
  "Tripura",
  "Uttar Pradesh",
  "Uttarakhand",
  "West Bengal",
  "Andaman and Nicobar Islands",
  "Chandigarh",
  "Dadra and Nagar Haveli and Daman and Diu",
  "Delhi",
  "Jammu and Kashmir",
  "Ladakh",
  "Lakshadweep",
  "Puducherry",
];

/**
 * Proposed academic demonstration defaults (applied in draft ONLY when Owner explicitly clicks
 * "Load Proposed Demo Defaults", and saved ONLY after Owner chooses their GST status & confirms).
 */
export const PROPOSED_DEMO_DEFAULTS = Object.freeze({
  currency: "INR",
  country: "India",
  origin_state: "Karnataka",
  gst_status: "unregistered", // Owner updates to "registered" + real GSTIN if registered
  gstin: "",
  tax_inclusive: true,
  demo_mode: true,
  shipping_type: "fixed",
  fixed_fee_inr: "49",
  free_threshold_inr: "1999",
  eta_min_days: "3",
  eta_max_days: "7",
  pickup_address: "SEEKIN Demo Fulfillment Hub, Bengaluru, Karnataka",
  cod_enabled: true,
  manual_upi_enabled: true,
  live_razorpay_enabled: false,
  return_window_days: "7",
  unused_with_tags: true,
  exclusions_confirmed: true,
  exchange_supported: true,
  default_seller_commission_percent: "10",
  b2b_enabled: false,
  coupon_stacking: false,
});

const requiredNonNegNumber = (label) =>
  z.preprocess(
    (val) => (val === "" || val === null || val === undefined ? undefined : val),
    z.coerce.number({ required_error: `${label} is required`, invalid_type_error: `${label} must be a valid number` }).min(0, `${label} must be >= 0`)
  );

const requiredIntInRange = (label, min, max) =>
  z.preprocess(
    (val) => (val === "" || val === null || val === undefined ? undefined : val),
    z.coerce
      .number({ required_error: `${label} is required`, invalid_type_error: `${label} must be an integer` })
      .int(`${label} must be a whole number`)
      .min(min, `${label} must be >= ${min}`)
      .max(max, `${label} must be <= ${max}`)
  );

export const gstSettingsSchema = z
  .object({
    currency: z.literal("INR", { errorMap: () => ({ message: "Currency must be INR" }) }),
    country: z.literal("India", { errorMap: () => ({ message: "Country must be India" }) }),
    origin_state: z.string().trim().min(2, "Origin state is required").max(80),
    gst_status: z.enum(["unregistered", "registered"]),
    gstin: z.string().trim().toUpperCase().optional().or(z.literal("")),
    tax_inclusive: z.boolean().default(true),
    demo_mode: z.boolean().default(true),
  })
  .superRefine((val, ctx) => {
    if (val.gst_status === "registered") {
      if (!val.gstin || !INDIAN_GSTIN_REGEX.test(val.gstin)) {
        ctx.addIssue({
          code: z.ZodIssueCode.custom,
          message: "GST-registered stores require a valid 15-character Indian GSTIN",
          path: ["gstin"],
        });
      }
    } else if (val.gstin && val.gstin.length > 0) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        message: "Clear GSTIN when operating as an unregistered business (never fabricate a GSTIN)",
        path: ["gstin"],
      });
    }
  });

export const shippingSettingsSchema = z
  .object({
    shipping_type: z.literal("fixed").default("fixed"),
    fixed_fee_inr: requiredNonNegNumber("Fixed shipping charge (INR)").refine((n) => n <= 50000, "Max ₹50,000"),
    free_threshold_inr: z
      .union([z.literal(""), z.null(), z.coerce.number().min(0, "Free shipping threshold must be >= 0").max(500000)])
      .optional(),
    eta_min_days: requiredIntInRange("Min delivery days", 0, 60),
    eta_max_days: requiredIntInRange("Max delivery days", 1, 60),
    pickup_address: z.string().trim().min(5, "Warehouse/pickup address (min 5 chars) is required").max(240),
    cod_enabled: z.boolean().default(true),
    manual_upi_enabled: z.boolean().default(true),
    live_razorpay_enabled: z.boolean().default(false),
    demo_mode: z.boolean().default(true),
  })
  .superRefine((val, ctx) => {
    if (val.eta_max_days < val.eta_min_days) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        message: "Maximum estimated delivery days must be >= minimum days",
        path: ["eta_max_days"],
      });
    }
    if (!val.cod_enabled && !val.manual_upi_enabled && !val.live_razorpay_enabled) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        message: "Enable at least one checkout payment method (Demo COD or Manual UPI)",
        path: ["cod_enabled"],
      });
    }
    if (val.demo_mode && val.live_razorpay_enabled) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        message: "Live Razorpay gateway payments must remain disabled in Academic Demonstration Mode",
        path: ["live_razorpay_enabled"],
      });
    }
  });

export const returnPolicySchema = z.object({
  return_window_days: requiredIntInRange("Return window (days)", 1, 60),
  unused_with_tags: z.boolean().default(true),
  exclusions_confirmed: z.boolean().refine((v) => v === true, {
    message: "Confirm return eligibility & inspection rules before publishing return policy",
  }),
  exchange_supported: z.boolean().default(true),
});

export const commercialRulesSchema = z.object({
  default_seller_commission_percent: requiredNonNegNumber("Default seller commission (%)").refine(
    (n) => n <= 50,
    "Commission % max 50"
  ),
  b2b_enabled: z.boolean().default(false),
  coupon_stacking: z.boolean().default(false),
});

export const storeCheckoutBundleSchema = gstSettingsSchema
  .and(shippingSettingsSchema)
  .and(returnPolicySchema);

export const storeSettingsBundleSchema = storeCheckoutBundleSchema.and(commercialRulesSchema);

/**
 * Hydrates SettingsPage form fields faithfully from saved Supabase `settings` rows.
 * Missing/unconfirmed DB values remain empty/blank instead of pretending to be saved.
 */
export function hydrateSettingsFormFromDb(settingsRows = []) {
  const byKey = new Map(settingsRows.map((row) => [row.key, row]));
  const gst = byKey.get("gst_config")?.value_json || {};
  const ship = byKey.get("shipping_config")?.value_json || {};
  const ret = byKey.get("return_policy")?.value_json || {};
  const comm = byKey.get("commercial_rules")?.value_json || {};

  const isRegistered = Boolean(gst.is_gst_registered);
  const fixedPaise = ship.fixed_fee_paise;
  const freePaise = ship.free_threshold_paise;
  const commBps = comm.default_seller_commission_bps;

  return {
    currency: gst.currency || "INR",
    country: gst.country || "India",
    origin_state: gst.origin_state || "",
    gst_status: isRegistered ? "registered" : "unregistered",
    gstin: gst.gstin || "",
    tax_inclusive: gst.tax_inclusive ?? true,
    demo_mode: gst.demo_mode ?? ship.demo_mode ?? true,
    shipping_type: ship.shipping_type || "fixed",
    fixed_fee_inr: fixedPaise === null || fixedPaise === undefined ? "" : String(paiseToInr(fixedPaise)),
    free_threshold_inr: freePaise === null || freePaise === undefined ? "" : String(paiseToInr(freePaise)),
    eta_min_days: ship.eta_min_days === null || ship.eta_min_days === undefined ? "" : String(ship.eta_min_days),
    eta_max_days: ship.eta_max_days === null || ship.eta_max_days === undefined ? "" : String(ship.eta_max_days),
    pickup_address: ship.pickup_address || "",
    cod_enabled: ship.cod_enabled ?? true,
    manual_upi_enabled: ship.manual_upi_enabled ?? true,
    live_razorpay_enabled: ship.live_razorpay_enabled ?? false,
    return_window_days: ret.window_days === null || ret.window_days === undefined ? "7" : String(ret.window_days),
    unused_with_tags: ret.unused_with_tags ?? true,
    exclusions_confirmed: ret.exclusions_confirmed ?? false,
    exchange_supported: ret.exchange_supported ?? true,
    default_seller_commission_percent:
      commBps === null || commBps === undefined ? "" : String(Number((commBps / 100).toFixed(2))),
    b2b_enabled: comm.b2b_enabled ?? false,
    coupon_stacking: comm.coupon_stacking ?? false,
  };
}

/**
 * Validates and converts the SettingsPage draft form into structured Supabase JSONB payloads.
 * Always validates gst_config, shipping_config, and return_policy; includes commercial_rules when
 * commission % is provided (or when requireCommercial = true).
 */
export function buildValidatedSettingsPayloads(formDraft, { requireCommercial = false } = {}) {
  const parsedCheckout = storeCheckoutBundleSchema.parse(formDraft);
  const hasComm =
    formDraft?.default_seller_commission_percent !== "" &&
    formDraft?.default_seller_commission_percent !== null &&
    formDraft?.default_seller_commission_percent !== undefined;
  const parsedComm = requireCommercial || hasComm ? commercialRulesSchema.parse(formDraft) : null;

  const isRegistered = parsedCheckout.gst_status === "registered";
  const hasThreshold =
    parsedCheckout.free_threshold_inr !== "" &&
    parsedCheckout.free_threshold_inr !== null &&
    parsedCheckout.free_threshold_inr !== undefined;

  return {
    gst_config: {
      currency: parsedCheckout.currency,
      country: parsedCheckout.country,
      origin_state: parsedCheckout.origin_state,
      is_gst_registered: isRegistered,
      gstin: isRegistered ? parsedCheckout.gstin : null,
      tax_inclusive: parsedCheckout.tax_inclusive,
      demo_mode: parsedCheckout.demo_mode,
      rounding_mode: "half_up",
      invoice_prefix: parsedCheckout.demo_mode ? "INV-DEMO" : "INV",
      multi_seller_issuer: parsedCheckout.demo_mode ? "platform_demo" : "platform",
    },
    shipping_config: {
      currency: parsedCheckout.currency,
      country: parsedCheckout.country,
      shipping_type: parsedCheckout.shipping_type,
      fixed_fee_paise: inrToPaise(parsedCheckout.fixed_fee_inr),
      free_threshold_paise: hasThreshold ? inrToPaise(parsedCheckout.free_threshold_inr) : null,
      per_order_basis: true,
      eta_min_days: parsedCheckout.eta_min_days,
      eta_max_days: parsedCheckout.eta_max_days,
      pickup_address: parsedCheckout.pickup_address,
      cod_enabled: parsedCheckout.cod_enabled,
      manual_upi_enabled: parsedCheckout.manual_upi_enabled,
      live_razorpay_enabled: parsedCheckout.live_razorpay_enabled,
      demo_mode: parsedCheckout.demo_mode,
    },
    return_policy: {
      window_days: parsedCheckout.return_window_days,
      unused_with_tags: parsedCheckout.unused_with_tags,
      exclusions_confirmed: parsedCheckout.exclusions_confirmed,
      exchange_supported: parsedCheckout.exchange_supported,
      demo_mode: parsedCheckout.demo_mode,
    },
    ...(parsedComm
      ? {
          commercial_rules: {
            coupon_stacking: parsedComm.coupon_stacking,
            default_seller_commission_bps: Math.round(Number(parsedComm.default_seller_commission_percent) * 100),
            b2b_enabled: parsedComm.b2b_enabled,
            cost_method: "weighted_avg",
            demo_mode: parsedCheckout.demo_mode,
          },
        }
      : {}),
  };
}

/**
 * Inspects saved DB settings rows and returns exact missing sections and field-level reasons
 * so Admin and Checkout display specific diagnostics rather than a generic pause banner.
 */
export function inspectSettingsReadiness(settingsRows = []) {
  const byKey = new Map(settingsRows.map((row) => [row.key, row]));
  const gstRow = byKey.get("gst_config");
  const shipRow = byKey.get("shipping_config");
  const retRow = byKey.get("return_policy");
  const commRow = byKey.get("commercial_rules");

  const missingConfigs = [];
  const missingDetails = [];

  const gstVal = gstRow?.value_json || {};
  const shipVal = shipRow?.value_json || {};
  const retVal = retRow?.value_json || {};

  const gstFlag = Boolean(gstRow?.is_configured);
  const shipFlag = Boolean(shipRow?.is_configured);
  const returnFlag = Boolean(retRow?.is_configured);
  const commercialFlag = Boolean(commRow?.is_configured);

  if (!gstRow) {
    missingConfigs.push("gst_config");
    missingDetails.push("gst_config record is missing from database settings.");
  } else {
    if (!gstFlag) {
      missingConfigs.push("gst_config");
      missingDetails.push("GST configuration (gst_config) has not been confirmed by the Store Owner.");
    }
    if (!gstVal.origin_state || !String(gstVal.origin_state).trim()) {
      missingDetails.push("Store origin state (origin_state) is missing in gst_config.");
    }
    if (gstVal.is_gst_registered && (!gstVal.gstin || !INDIAN_GSTIN_REGEX.test(String(gstVal.gstin).toUpperCase()))) {
      missingDetails.push("GST-registered store requires a valid 15-character GSTIN in gst_config.");
    }
  }

  if (!shipRow) {
    missingConfigs.push("shipping_config");
    missingDetails.push("shipping_config record is missing from database settings.");
  } else {
    if (!shipFlag) {
      missingConfigs.push("shipping_config");
      missingDetails.push("Shipping configuration (shipping_config) has not been confirmed by the Store Owner.");
    }
    if (shipVal.fixed_fee_paise === null || shipVal.fixed_fee_paise === undefined || Number(shipVal.fixed_fee_paise) < 0) {
      missingDetails.push("Fixed shipping charge (fixed_fee_paise) is missing in shipping_config.");
    }
    if (!shipVal.pickup_address || !String(shipVal.pickup_address).trim()) {
      missingDetails.push("Warehouse / pickup address (pickup_address) is missing in shipping_config.");
    }
    if (shipVal.eta_min_days === null || shipVal.eta_min_days === undefined || shipVal.eta_max_days === null || shipVal.eta_max_days === undefined) {
      missingDetails.push("Estimated delivery window (eta_min_days / eta_max_days) is missing in shipping_config.");
    }
  }

  if (!retRow || !returnFlag || !retVal.exclusions_confirmed) {
    // Non-blocking warning for checkout, shown in admin readiness checklist
  }

  const gstFieldsValid =
    Boolean(gstRow) &&
    gstFlag &&
    Boolean(gstVal.origin_state && String(gstVal.origin_state).trim()) &&
    (!gstVal.is_gst_registered || Boolean(gstVal.gstin && INDIAN_GSTIN_REGEX.test(String(gstVal.gstin).toUpperCase())));

  const shipFieldsValid =
    Boolean(shipRow) &&
    shipFlag &&
    shipVal.fixed_fee_paise !== null &&
    shipVal.fixed_fee_paise !== undefined &&
    Number(shipVal.fixed_fee_paise) >= 0 &&
    Boolean(shipVal.pickup_address && String(shipVal.pickup_address).trim()) &&
    shipVal.eta_min_days !== null &&
    shipVal.eta_min_days !== undefined &&
    shipVal.eta_max_days !== null &&
    shipVal.eta_max_days !== undefined;

  return {
    ready: gstFieldsValid && shipFieldsValid,
    gstOk: gstFieldsValid,
    shipOk: shipFieldsValid,
    returnOk: Boolean(retRow && returnFlag && retVal.exclusions_confirmed),
    commercialOk: Boolean(commRow && commercialFlag),
    missingConfigs: Array.from(new Set(missingConfigs)),
    missingDetails: Array.from(new Set(missingDetails)),
  };
}
