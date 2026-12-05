import { describe, expect, it } from "vitest";
import { applyBps, formatInrFromPaise, inrToPaise, paiseToInr } from "@/lib/money.js";
import { calculateGstBreakdown } from "@/lib/tax.js";
import { parseCsvText, sanitizeCsvCell, toSafeCsv } from "@/lib/csv.js";
import {
  bannerSchema,
  isValidStateTransition,
  pincodeSchema,
  productVariantSchema,
  stockTransferSchema,
} from "@/lib/validators.js";

describe("money utilities", () => {
  it("converts INR <-> integer paise accurately", () => {
    expect(inrToPaise(4999.99)).toBe(499999);
    expect(paiseToInr(499999)).toBe(4999.99);
    expect(applyBps(200000, 1000)).toBe(20000);
    expect(formatInrFromPaise(149900)).toContain("1,499.00");
  });
});

describe("GST calculation & deterministic rounding", () => {
  it("splits inclusive 12% GST intra-state into CGST + SGST with exact sum", () => {
    const res = calculateGstBreakdown({
      lineTotalPaise: 112000,
      rateBps: 1200,
      isIntraState: true,
      isInclusive: true,
    });
    expect(res.taxablePaise).toBe(100000);
    expect(res.taxPaise).toBe(12000);
    expect(res.cgstPaise).toBe(6000);
    expect(res.sgstPaise).toBe(6000);
    expect(res.igstPaise).toBe(0);
    expect(res.grandTotalPaise).toBe(112000);
  });

  it("handles odd tax paise deterministically without drift", () => {
    const res = calculateGstBreakdown({
      lineTotalPaise: 10001,
      rateBps: 500,
      isIntraState: true,
      isInclusive: false,
    });
    expect(res.taxPaise).toBe(500);
    expect(res.cgstPaise + res.sgstPaise).toBe(res.taxPaise);
  });

  it("computes inter-state IGST on exclusive base", () => {
    const res = calculateGstBreakdown({
      lineTotalPaise: 100000,
      rateBps: 1800,
      isIntraState: false,
      isInclusive: false,
    });
    expect(res.taxablePaise).toBe(100000);
    expect(res.igstPaise).toBe(18000);
    expect(res.cgstPaise).toBe(0);
    expect(res.sgstPaise).toBe(0);
    expect(res.grandTotalPaise).toBe(118000);
  });
});

describe("CSV formula injection & parsing", () => {
  it("neutralizes leading formula triggers (=, +, -, @, tab, CR)", () => {
    expect(sanitizeCsvCell("=CMD|'/C calc'!A0")).toBe('"\'=CMD|\'/C calc\'!A0"');
    expect(sanitizeCsvCell("+1+1")).toBe('"\'+1+1"');
    expect(sanitizeCsvCell("-2+3")).toBe('"\'-2+3"');
    expect(sanitizeCsvCell("@SUM(A1:A2)")).toBe('"\'@SUM(A1:A2)"');
    expect(sanitizeCsvCell("Nike Air")).toBe("Nike Air");
  });

  it("builds safe CRLF CSV lines and parses quoted CSV rows", () => {
    const csv = toSafeCsv(["sku", "name"], [{ sku: "SKN-01", name: '=HYPERLINK("x")' }]);
    expect(csv).toBe('sku,name\r\nSKN-01,"\'=HYPERLINK(""x"")"');

    const parsed = parseCsvText('slug,title\r\nseekin-one,"Runner, Pro"\r\n');
    expect(parsed.headers).toEqual(["slug", "title"]);
    expect(parsed.records[0].title).toBe("Runner, Pro");
    expect(parsed.records[0]._rowNumber).toBe(2);
  });
});

describe("validators & order state transitions", () => {
  it("rejects selling price above MRP and invalid banner URLs", () => {
    const badVar = productVariantSchema.safeParse({
      sku: "SKN-1",
      color_name: "Black",
      color_hex: "#161616",
      mrp_inr: 1000,
      selling_price_inr: 1200,
    });
    expect(badVar.success).toBe(false);

    const badUrl = bannerSchema.safeParse({
      title: "Drop",
      image_path: "/x.png",
      alt_text: "Banner",
      target_url: "javascript:alert(1)",
    });
    expect(badUrl.success).toBe(false);
  });

  it("validates stock transfers, pincodes, and state transitions", () => {
    const sameLoc = stockTransferSchema.safeParse({
      variant_id: "11111111-1111-4111-8111-111111111111",
      from_location_id: "22222222-2222-4222-8222-222222222222",
      to_location_id: "22222222-2222-4222-8222-222222222222",
      qty: 2,
      reason: "Rebalance",
    });
    expect(sameLoc.success).toBe(false);

    const badPin = pincodeSchema.safeParse({
      pincode: "560001",
      city: "Bengaluru",
      state: "Karnataka",
      eta_min_days: 5,
      eta_max_days: 2,
    });
    expect(badPin.success).toBe(false);

    expect(isValidStateTransition("confirmed", "processing")).toBe(true);
    expect(isValidStateTransition("cancelled", "confirmed")).toBe(false);
    expect(isValidStateTransition("delivered", "cancelled")).toBe(false);
  });
});
