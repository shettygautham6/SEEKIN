import { z } from "zod";

export const loginSchema = z.object({
  email: z.string().trim().email("Enter a valid email address"),
  password: z.string().min(8, "Password must be at least 8 characters"),
});

export const mfaCodeSchema = z.object({
  code: z.string().trim().regex(/^[0-9]{6}$/, "Enter the 6-digit authenticator code"),
});

export const brandSchema = z.object({
  name: z.string().trim().min(2, "Brand name is required").max(80),
  slug: z.string().trim().regex(/^[a-z0-9-]+$/, "Slug must be lowercase letters, numbers, or hyphens"),
  is_own_brand: z.boolean().default(false),
  description: z.string().trim().max(500).optional().or(z.literal("")),
});

export const categorySchema = z.object({
  name: z.string().trim().min(2, "Category name is required").max(80),
  slug: z.string().trim().regex(/^[a-z0-9-]+$/, "Use lowercase letters, numbers, or hyphens"),
  department: z.enum(["men", "women", "kids", "accessories", "unisex"]),
  parent_id: z.string().uuid().nullable().optional().or(z.literal("")),
  sort_order: z.coerce.number().int().min(0).default(0),
});

export const productVariantSchema = z
  .object({
    id: z.string().uuid().optional().or(z.literal("")),
    sku: z.string().trim().min(2, "SKU is required").max(64),
    barcode: z.string().trim().max(64).optional().or(z.literal("")),
    size_label: z.string().trim().max(32).optional().or(z.literal("")),
    size_system: z.enum(["UK", "US", "EU", "APPAREL", "ONE_SIZE"]).optional().or(z.literal("")),
    color_name: z.string().trim().min(1, "Color name required").max(40),
    color_hex: z.string().trim().regex(/^#[0-9A-Fa-f]{6}$/, "Hex color like #161616"),
    mrp_inr: z.coerce.number().positive("MRP must be > 0"),
    selling_price_inr: z.coerce.number().positive("Selling price must be > 0"),
    cost_inr: z.coerce.number().min(0, "Cost cannot be negative").optional().or(z.literal("")),
    is_active: z.boolean().default(true),
  })
  .refine((v) => v.selling_price_inr <= v.mrp_inr, {
    message: "Selling price cannot exceed MRP",
    path: ["selling_price_inr"],
  });

export const stockAdjustmentSchema = z.object({
  variant_id: z.string().uuid("Select a variant"),
  location_id: z.string().uuid("Select a location"),
  qty_delta: z.coerce.number().int().refine((n) => n !== 0, "Delta cannot be zero"),
  reason: z.string().trim().min(3, "Reason is required (min 3 chars)").max(240),
});

export const stockTransferSchema = z
  .object({
    variant_id: z.string().uuid("Select a variant"),
    from_location_id: z.string().uuid("Select source location"),
    to_location_id: z.string().uuid("Select destination location"),
    qty: z.coerce.number().int().positive("Transfer quantity must be positive"),
    reason: z.string().trim().min(3, "Reason is required").max(240),
  })
  .refine((v) => v.from_location_id !== v.to_location_id, {
    message: "Source and destination locations must differ",
    path: ["to_location_id"],
  });

export const taxRateSchema = z.object({
  tax_class_id: z.string().uuid("Select a tax class"),
  hsn_code: z.string().trim().regex(/^[0-9]{4,8}$/, "HSN must be 4-8 digits"),
  description: z.string().trim().min(2).max(160),
  rate_percent: z.coerce.number().min(0).max(40),
  effective_from: z.string().min(10, "Select effective date"),
  effective_to: z.string().optional().or(z.literal("")),
});

export const pincodeSchema = z
  .object({
    pincode: z.string().trim().regex(/^[0-9]{6}$/, "6-digit PIN required"),
    city: z.string().trim().min(2).max(80),
    state: z.string().trim().min(2).max(80),
    is_serviceable: z.boolean().default(true),
    cod_available: z.boolean().default(true),
    eta_min_days: z.coerce.number().int().min(0).max(60),
    eta_max_days: z.coerce.number().int().min(0).max(60),
  })
  .refine((v) => v.eta_max_days >= v.eta_min_days, {
    message: "Max ETA must be >= Min ETA",
    path: ["eta_max_days"],
  });

export const bannerSchema = z.object({
  title: z.string().trim().min(2, "Title required").max(120),
  subtitle: z.string().trim().max(240).optional().or(z.literal("")),
  image_path: z.string().trim().min(1, "Upload or enter an image path"),
  alt_text: z.string().trim().min(3, "Descriptive alt text required").max(200),
  target_url: z
    .string()
    .trim()
    .refine((u) => !u || u.startsWith("/") || u.startsWith("https://"), "Must start with / or https://")
    .optional()
    .or(z.literal("")),
  sort_order: z.coerce.number().int().min(0).default(0),
  is_active: z.boolean().default(false),
});

export function isValidStateTransition(fromStatus, toStatus) {
  const allowed = {
    pending_payment: ["confirmed", "cancelled"],
    confirmed: ["processing", "shipped", "cancelled"],
    processing: ["partially_shipped", "shipped", "cancelled"],
    partially_shipped: ["shipped", "delivered"],
    shipped: ["delivered", "return_requested"],
    delivered: ["return_requested"],
    return_requested: ["returned", "delivered"],
    returned: [],
    cancelled: [],
  };
  return (allowed[fromStatus] || []).includes(toStatus);
}
