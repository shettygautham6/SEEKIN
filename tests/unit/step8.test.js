import { describe, expect, it } from "vitest";
import { buildAppUrl, getCanonicalAppUrl } from "@/lib/appUrl.js";
import { validateRazorpayPaymentSummary } from "@/lib/razorpayTest.js";
import { buildOrderReceiptPdfBytes } from "@/lib/receiptPdf.js";
import { calculateGstBreakdown } from "@/lib/tax.js";

describe("canonical app URL helpers", () => {
  it("uses valid VITE_APP_URL and strips trailing slashes", () => {
    const url = getCanonicalAppUrl({ VITE_APP_URL: "https://shop.sneakin.in/" }, { location: { origin: "http://localhost:5173" } });
    expect(url).toBe("https://shop.sneakin.in");
    expect(buildAppUrl("/auth/reset-password", { VITE_APP_URL: "https://shop.sneakin.in/" }, null)).toBe(
      "https://shop.sneakin.in/auth/reset-password"
    );
  });

  it("ignores placeholder domains and falls back to browser origin", () => {
    const win = { location: { origin: "https://sneakin.vercel.app" } };
    expect(getCanonicalAppUrl({ VITE_APP_URL: "https://your-domain.com" }, win)).toBe("https://sneakin.vercel.app");
    expect(getCanonicalAppUrl({ VITE_APP_URL: "https://example.com" }, win)).toBe("https://sneakin.vercel.app");
  });
});

describe("Razorpay payment summary verification helper", () => {
  it("accepts matching INR captured/authorized payments and rejects mismatches", () => {
    expect(
      validateRazorpayPaymentSummary(
        { total_paise: 599900 },
        { amount: 599900, currency: "INR", status: "captured" }
      )
    ).toEqual({ valid: true });

    expect(
      validateRazorpayPaymentSummary(
        { total_paise: 599900 },
        { amount: 500000, currency: "INR", status: "captured" }
      ).valid
    ).toBe(false);

    expect(
      validateRazorpayPaymentSummary(
        { total_paise: 599900 },
        { amount: 599900, currency: "USD", status: "captured" }
      ).valid
    ).toBe(false);

    expect(
      validateRazorpayPaymentSummary(
        { total_paise: 599900 },
        { amount: 599900, currency: "INR", status: "failed" }
      ).valid
    ).toBe(false);
  });
});

describe("GST calculation across all 5 Indian tax slabs", () => {
  it.each([0, 5, 12, 18, 28])("computes tax-exclusive intra-state CGST + SGST for %i%% slab", (ratePercent) => {
    const res = calculateGstBreakdown({
      lineTotalPaise: 100000,
      rateBps: ratePercent * 100,
      isIntraState: true,
      isInclusive: false,
    });
    const expectedTax = Math.round(100000 * (ratePercent / 100));
    expect(res.taxablePaise).toBe(100000);
    expect(res.cgstPaise + res.sgstPaise).toBe(expectedTax);
    expect(res.igstPaise).toBe(0);
    expect(res.grandTotalPaise).toBe(100000 + expectedTax);
  });

  it("computes tax-inclusive inter-state IGST cleanly for 12% and 18% slabs", () => {
    const inc12 = calculateGstBreakdown({
      lineTotalPaise: 112000,
      rateBps: 1200,
      isIntraState: false,
      isInclusive: true,
    });
    expect(inc12.taxablePaise).toBe(100000);
    expect(inc12.igstPaise).toBe(12000);
    expect(inc12.cgstPaise).toBe(0);
    expect(inc12.sgstPaise).toBe(0);
    expect(inc12.grandTotalPaise).toBe(112000);

    const inc18 = calculateGstBreakdown({
      lineTotalPaise: 118000,
      rateBps: 1800,
      isIntraState: false,
      isInclusive: true,
    });
    expect(inc18.taxablePaise).toBe(100000);
    expect(inc18.igstPaise).toBe(18000);
  });
});

describe("PDF Receipt and formal GST Tax Invoice generation", () => {
  it("renders valid PDF bytes for both demo receipts and formal GST tax invoices", () => {
    const demoBytes = buildOrderReceiptPdfBytes({
      order: {
        order_number: "SNK-DEMO-101",
        is_demo_order: true,
        order_status: "confirmed",
        payment_status: "captured",
        subtotal_paise: 399900,
        tax_paise: 0,
        total_paise: 399900,
      },
      items: [{ product_title_snapshot: "Velocity Runner", variant_label_snapshot: "UK 9", qty: 1, line_total_paise: 399900 }],
    });
    const demoText = new TextDecoder().decode(demoBytes);
    expect(demoText.startsWith("%PDF-1.4")).toBe(true);
    expect(demoText).toContain("ACADEMIC DEMONSTRATION ORDER RECEIPT");

    const gstBytes = buildOrderReceiptPdfBytes({
      order: {
        order_number: "SNK-LIVE-202",
        is_demo_order: false,
        order_status: "confirmed",
        payment_status: "captured",
      },
      invoice: {
        invoice_number: "INV-2026-000001",
        is_demo_invoice: false,
        issuer_name: "SNEAKIN Retail Pvt Ltd",
        issuer_gstin: "29ABCDE1234F1Z5",
        customer_gstin: "27AABCU9603R1ZM",
        place_of_supply_state: "Maharashtra",
        issued_at: "2026-12-07T10:00:00Z",
        subtotal_paise: 400000,
        cgst_total_paise: 0,
        sgst_total_paise: 0,
        igst_total_paise: 72000,
        tax_paise: 72000,
        total_paise: 472000,
        invoice_items: [
          {
            description_snapshot: "Apex Court Low - UK 9",
            hsn_snapshot: "6404",
            qty: 1,
            taxable_paise: 400000,
            line_total_paise: 472000,
          },
        ],
      },
    });
    const gstText = new TextDecoder().decode(gstBytes);
    expect(gstText.startsWith("%PDF-1.4")).toBe(true);
    expect(gstText).toContain("TAX INVOICE \\(GST REGISTERED SUPPLY\\)");
    expect(gstText).toContain("29ABCDE1234F1Z5");
    expect(gstText).toContain("27AABCU9603R1ZM");
    expect(gstText).toContain("HSN 6404");
  });
});
