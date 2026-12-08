import { describe, expect, it } from "vitest";
import { FOOTWEAR_SIZE_CHART, convertFootwearSize, getDisplaySizeLabel } from "@/lib/sizeConversion.js";
import {
  buildRuleBasedRecommendations,
  fuzzyMatchScore,
  highlightMatchSegments,
  saveStockAlert,
  toggleCompareId,
  clearCompareIds,
  saveRecentSearch,
  clearRecentSearches,
} from "@/lib/storefrontDiscovery.js";
import { createSimulatedRazorpayTestPayment } from "@/lib/razorpayTest.js";
import { buildOrderReceiptPdfBytes } from "@/lib/receiptPdf.js";

describe("Module 6-12 Storefront Extension Helpers", () => {
  it("converts UK/US/EU/CM sizes accurately and preserves non-footwear ONE_SIZE", () => {
    expect(FOOTWEAR_SIZE_CHART.length).toBeGreaterThanOrEqual(8);
    expect(convertFootwearSize("UK 8")).toEqual({
      uk: "UK 8",
      us: "US 9",
      eu: "EU 42.5",
      cm: "26.5",
    });
    expect(getDisplaySizeLabel("UK 8", "US")).toBe("US 9");
    expect(getDisplaySizeLabel("UK 8", "EU")).toBe("EU 42.5");
    expect(getDisplaySizeLabel("UK 8", "CM")).toBe("26.5 cm");
    expect(getDisplaySizeLabel("ONE_SIZE", "UK")).toBe("One Size");
    expect(convertFootwearSize("XL")).toBeNull();
  });

  it("handles typo-tolerant search scoring and keyword highlighting", () => {
    expect(fuzzyMatchScore("snakers", "Studio Sneakers Obsidian")).toBeGreaterThan(0);
    expect(fuzzyMatchScore("obsid", "Obsidian Runner")).toBeGreaterThan(70);
    expect(fuzzyMatchScore("xyz999", "Studio Runner")).toBe(0);

    const segs = highlightMatchSegments("Nike Obsidian Runner", "obsidian");
    expect(segs.some((s) => s.match && s.text.toLowerCase() === "obsidian")).toBe(true);
  });

  it("caps comparison to 3 products, stores recent searches and stock alerts, and builds rule-based recommendations", () => {
    clearCompareIds();
    toggleCompareId("p1");
    toggleCompareId("p2");
    toggleCompareId("p3");
    const fourth = toggleCompareId("p4");
    expect(fourth).toEqual(["p2", "p3", "p4"]);

    clearRecentSearches();
    const searches = saveRecentSearch("Air Force 1");
    expect(searches).toEqual(["Air Force 1"]);

    const alerts = saveStockAlert({
      productId: "p1",
      variantId: "v1",
      productSlug: "studio-runner",
      productTitle: "Studio Runner",
      variantLabel: "Pink / UK 9",
    });
    expect(alerts[0].variantId).toBe("v1");

    const recs = buildRuleBasedRecommendations(
      { id: "p1", brand_slug: "seekin", product_type_slug: "sneakers", min_price_paise: 300000 },
      [
        { id: "p1", brand_slug: "seekin", product_type_slug: "sneakers", min_price_paise: 300000 },
        { id: "p2", brand_slug: "seekin", product_type_slug: "sneakers", min_price_paise: 320000 },
        { id: "p3", brand_slug: "other", product_type_slug: "sandals", min_price_paise: 900000 },
        { id: "p4", brand_slug: "seekin", product_type_slug: "t-shirts", min_price_paise: 310000 },
      ]
    );
    expect(recs.sameBrand.map((p) => p.id)).toEqual(["p2"]);
    expect(recs.similarPrice.map((p) => p.id)).toEqual(["p2"]);
  });

  it("generates clearly marked Razorpay test-mode payment references", () => {
    const sim = createSimulatedRazorpayTestPayment("SKN-1001");
    expect(sim.razorpay_payment_id).toMatch(/^pay_TEST_/);
    expect(sim.razorpay_order_id).toContain("SKN-1001");
    expect(sim.simulated).toBe(true);
  });

  it("builds a valid PDF 1.4 demonstration order receipt document", () => {
    const bytes = buildOrderReceiptPdfBytes({
      order: {
        order_number: "SKN-9001",
        order_status: "confirmed",
        payment_status: "authorized",
        subtotal_paise: 299900,
        discount_paise: 30000,
        shipping_paise: 0,
        tax_paise: 0,
        total_paise: 269900,
        created_at: "2026-12-07T06:00:00Z",
      },
      items: [
        { product_title_snapshot: "Studio Runner", variant_label_snapshot: "UK 8 / Pink", qty: 1, line_total_paise: 299900 },
      ],
      shipAddr: {
        recipient_name: "Demo Shopper",
        line1: "14 MG Road",
        city: "Bengaluru",
        state: "Karnataka",
        pincode: "560001",
      },
    });
    const text = new TextDecoder().decode(bytes);
    expect(text.startsWith("%PDF-1.4")).toBe(true);
    expect(text).toContain("ACADEMIC DEMONSTRATION ORDER RECEIPT");
    expect(text).toContain("SKN-9001");
    expect(text).toContain("Studio Runner");
    expect(text).toContain("Rs. 2699.00");
    expect(text.trim().endsWith("%%EOF")).toBe(true);
  });
});
