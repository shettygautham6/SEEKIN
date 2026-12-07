import { describe, expect, it } from "vitest";
import {
  WHOLESALE_MAX_LINE_QTY,
  WHOLESALE_MIN_ORDER_QTY,
  applyPincodeLookupToAddress,
  buildOsmEmbedUrl,
  buildReturnItemRequests,
  evaluateWholesaleMinimum,
  filterRealSavedAddresses,
  formatStatusLabel,
  getCartTotalQty,
  getDiscountPercent,
  isDemoResidencyAddress,
  mapOrderStatusTone,
  mergeCartLines,
  normalizePincodeInput,
  normalizeUtr,
  parseNominatimPlace,
  resolveMatchingVariant,
  resolveProductImage,
} from "@/lib/storefrontHelpers.js";

describe("storefront variant matching & pricing helpers", () => {
  const variants = [
    { id: "v1", color_name: "Obsidian", size_label: "UK 8", selling_price_paise: 399900, mrp_paise: 499900 },
    { id: "v2", color_name: "Obsidian", size_label: "UK 9", selling_price_paise: 399900, mrp_paise: 499900 },
    { id: "v3", color_name: "Sky", size_label: null, selling_price_paise: 149900, mrp_paise: 149900 },
  ];

  it("builds explicit return item selections and caps quantities to the order", () => {
    expect(buildReturnItemRequests(
      [{ id: "oi-1", qty: 2 }, { id: "oi-2", qty: 1 }],
      { "oi-1": 3, "oi-2": 0 }
    )).toEqual([{ order_item_id: "oi-1", qty: 2 }]);
    expect(buildReturnItemRequests([{ id: "oi-1", qty: 2 }], { "oi-1": "invalid" })).toEqual([]);
  });

  it("matches exact color + size or single ONE_SIZE variant without auto-picking ambiguous size", () => {
    expect(resolveMatchingVariant(variants, "Obsidian", "")).toBeNull();
    expect(resolveMatchingVariant(variants, "Obsidian", "UK 9")?.id).toBe("v2");
    expect(resolveMatchingVariant(variants, "Sky", "")?.id).toBe("v3");
    expect(resolveMatchingVariant(variants, "Sky", "UK 8")).toBeNull();
  });

  it("computes discount percent and safe demo image fallback", () => {
    expect(getDiscountPercent(500000, 399900)).toBe(20);
    expect(getDiscountPercent(200000, 200000)).toBe(0);
    expect(resolveProductImage("")).toBe("");
    expect(resolveProductImage("/demo-assets/sneakers-pink.svg", "sneakers")).toBe("/demo-assets/sneakers-pink.svg");
  });
});

describe("cart merge, UTR normalization & order status mapping", () => {
  it("merges guest and user cart items deterministically capped by live stock", () => {
    const merged = mergeCartLines(
      [{ variant_id: "v1", qty: 2 }, { variant_id: "v2", qty: 1 }],
      [{ variant_id: "v1", qty: 3 }, { variant_id: "v3", qty: 2 }],
      { v1: 4, v2: 10, v3: 0 }
    );
    expect(merged).toEqual([
      { variant_id: "v1", qty: 4 },
      { variant_id: "v2", qty: 1 },
    ]);
  });

  it("normalizes UTR strings and maps status badges", () => {
    expect(normalizeUtr(" ut-r 4123-4567 ")).toBe("UTR41234567");
    expect(mapOrderStatusTone("pending_payment")).toBe("warning");
    expect(mapOrderStatusTone("captured")).toBe("success");
    expect(mapOrderStatusTone("rejected")).toBe("danger");
    expect(formatStatusLabel("pending_verification")).toBe("Pending Verification");
  });

  it("normalizes PIN input and auto-updates delivery city/state only for serviceable lookup results", () => {
    expect(normalizePincodeInput(" 40-00 01abc ")).toBe("400001");

    const baseAddr = {
      recipient_name: "Asha",
      line1: "12 MG Road",
      city: "Bengaluru",
      state: "Karnataka",
      pincode: "400001",
    };

    expect(
      applyPincodeLookupToAddress(baseAddr, {
        serviceable: true,
        pincode: "400001",
        city: "Mumbai",
        state: "Maharashtra",
      })
    ).toEqual({
      recipient_name: "Asha",
      line1: "12 MG Road",
      city: "Mumbai",
      state: "Maharashtra",
      pincode: "400001",
    });

    expect(
      applyPincodeLookupToAddress(baseAddr, {
        serviceable: false,
        pincode: "999999",
      })
    ).toEqual(baseAddr);
  });

  it("parses Nominatim map location results and builds valid OSM embed URLs", () => {
    const parsed = parseNominatimPlace({
      lat: "19.0760",
      lon: "72.8777",
      display_name: "42, Marine Drive, Churchgate, Mumbai, Maharashtra, 400001, India",
      address: {
        house_number: "42",
        road: "Marine Drive",
        suburb: "Churchgate",
        city: "Mumbai",
        state: "Maharashtra",
        postcode: "400 001",
      },
    });
    expect(parsed).toEqual({
      displayName: "42, Marine Drive, Churchgate, Mumbai, Maharashtra, 400001, India",
      line1: "42 Marine Drive",
      line2: "Churchgate",
      city: "Mumbai",
      state: "Maharashtra",
      pincode: "400001",
      lat: 19.076,
      lon: 72.8777,
    });

    const url = buildOsmEmbedUrl(parsed.lat, parsed.lon);
    expect(url).toContain("openstreetmap.org/export/embed.html");
    expect(url).toContain("marker=19.076000%2C72.877700");
    expect(buildOsmEmbedUrl(NaN, 72.8)).toBe("");
  });
});

describe("demo residency address filtering & wholesale minimum quantity helpers", () => {
  it("detects and filters out Primary Demo Residency addresses", () => {
    const demoPrimary = {
      id: "a1",
      label: "Primary",
      line1: "42, Demo Residency Road",
      city: "Bengaluru",
      pincode: "560001",
    };
    const demoLine2 = {
      id: "a2",
      label: "Home",
      line1: "14 MG Road",
      line2: "Near Demo Residency",
      city: "Bengaluru",
      pincode: "560001",
    };
    const realAddress = {
      id: "a3",
      label: "Office",
      line1: "221B Baker Street",
      city: "Mumbai",
      pincode: "400001",
    };

    expect(isDemoResidencyAddress(demoPrimary)).toBe(true);
    expect(isDemoResidencyAddress(demoLine2)).toBe(true);
    expect(isDemoResidencyAddress(realAddress)).toBe(false);
    expect(isDemoResidencyAddress(null)).toBe(false);

    expect(filterRealSavedAddresses([demoPrimary, realAddress, demoLine2])).toEqual([realAddress]);
  });

  it("evaluates wholesale minimum 20-unit requirement and supports bulk line caps", () => {
    const lines = [
      { variant_id: "v1", qty: 12 },
      { variant_id: "v2", qty: 5 },
    ];
    expect(getCartTotalQty(lines)).toBe(17);
    expect(evaluateWholesaleMinimum(lines)).toEqual({
      totalQty: 17,
      minUnits: WHOLESALE_MIN_ORDER_QTY,
      met: false,
      remaining: 3,
    });

    const metLines = [
      { variant_id: "v1", qty: 15 },
      { variant_id: "v2", qty: 5 },
    ];
    expect(evaluateWholesaleMinimum(metLines)).toEqual({
      totalQty: 20,
      minUnits: WHOLESALE_MIN_ORDER_QTY,
      met: true,
      remaining: 0,
    });

    const mergedBulk = mergeCartLines([{ variant_id: "v1", qty: 20 }], [{ variant_id: "v1", qty: 30 }], {}, WHOLESALE_MAX_LINE_QTY);
    expect(mergedBulk).toEqual([{ variant_id: "v1", qty: 50 }]);

    const cappedBulk = mergeCartLines([{ variant_id: "v1", qty: 480 }], [{ variant_id: "v1", qty: 50 }], {}, WHOLESALE_MAX_LINE_QTY);
    expect(cappedBulk).toEqual([{ variant_id: "v1", qty: WHOLESALE_MAX_LINE_QTY }]);
  });
});
