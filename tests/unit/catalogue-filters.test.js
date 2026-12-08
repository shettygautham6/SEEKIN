import { describe, expect, it } from "vitest";
import { filterCatalogue, readCatalogueFilters } from "../../src/lib/catalogueFilters.js";

const items = [
  { id: "a", brand_slug: "nike", department: "men", material: "Mesh", product_type_slug: "sneakers" },
  { id: "b", brand_slug: "asics", department: "unisex", material: "Leather", product_type_slug: "sneakers" },
];
const variant = (color_name, size_label, available_qty, selling_price_paise = 90000) =>
  ({ color_name, size_label, available_qty, selling_price_paise, mrp_paise: 100000 });
const details = new Map([
  ["a", { product: { categories: [{ slug: "running" }] }, variants: [variant("Blue", "UK 8", 0), variant("Pink", "UK 9", 2, 75000)] }],
  ["b", { product: { categories: [{ slug: "running" }] }, variants: [variant("Blue", "UK 9", 2, 80000)] }],
]);
const filters = (query) => readCatalogueFilters(new URLSearchParams(query));

describe("catalogue filters", () => {
  it("ORs choices within a facet and ANDs stock, size, colour and price on a single variant", () => {
    const result = filterCatalogue(items, details, filters("brand=nike&brand=asics&size=UK+9&color=Blue&in_stock=1&max=800"));
    expect(result.map((item) => item.id)).toEqual(["b"]);
    expect(result[0].min_price_paise).toBe(80000);
    expect(result[0].matched_discount).toBe(20);
  });
  it("supports category, material, gender and inclusive discount bounds", () => {
    expect(filterCatalogue(items, details, filters("department=women&material=Leather&category=running&minDiscount=20&maxDiscount=20"))
      .map((item) => item.id)).toEqual(["b"]);
  });
  it("uses match-specific discount sorting and an empty result for impossible combinations", () => {
    expect(filterCatalogue(items, details, filters("sort=discount")).map((item) => item.id)).toEqual(["a", "b"]);
    expect(filterCatalogue(items, details, filters("size=UK+8&color=Blue&in_stock=1"))).toEqual([]);
  });

  it("excludes explicitly mismatched product types from a selected category", () => {
    const product = {
      product_type_slug: "sneakers",
      categories: [{ slug: "men-tshirts", name: "Men Performance T-Shirts" }],
    };
    const result = filterCatalogue(
      [items[0]],
      new Map([["a", { product, variants: [variant("Blue", "UK 8", 2)] }]]),
      filters("category=men-tshirts")
    );
    expect(result).toEqual([]);
  });
});
