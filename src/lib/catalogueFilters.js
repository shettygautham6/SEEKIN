import { inrToPaise } from "./money.js";

export const catalogueFacets = [
  ["brand", "Brand", "brand_slug", "brand_name"],
  ["department", "Gender", "department", "department"],
  ["category", "Category"],
  ["activity", "Activity"],
  ["type", "Shoe type", "product_type_slug", "product_type_name"],
  ["material", "Material", "material", "material"],
  ["color", "Colour"],
  ["size", "UK size"],
];

export const rangeFields = [["min", "Min price ₹"], ["max", "Max price ₹"], ["minDiscount", "Min discount %"], ["maxDiscount", "Max discount %"]];

const includes = (selection, value) => !selection.length || selection.some((item) => item.toLowerCase() === String(value ?? "").toLowerCase());
const discount = (variant) => {
  const mrp = Number(variant.mrp_paise);
  return mrp > 0 ? Math.max(0, Math.floor((1 - Number(variant.selling_price_paise) / mrp) * 100 + 1e-8)) : 0;
};

export function readCatalogueFilters(params, routeFilter) {
  const filters = Object.fromEntries(catalogueFacets.map(([key]) => [key, [...new Set(params.getAll(key).filter(Boolean))]]));
  if (routeFilter) filters[routeFilter.key] = [routeFilter.value];
  for (const [key] of rangeFields) {
    const value = params.get(key) || "";
    filters[key] = /^(?:\d{1,7}(?:\.\d{1,2})?)$/.test(value) && (!key.includes("Discount") || Number(value) <= 100) ? value : "";
  }
  return { ...filters, q: params.get("q") || "", sort: params.get("sort") || "newest", in_stock: params.get("in_stock") === "1",
    page: Math.max(1, Math.trunc(Number(params.get("page"))) || 1) };
}

export function getCatalogueOptions(items, facets) {
  const options = {};
  for (const [key, , valueKey, labelKey] of catalogueFacets) {
    const pairs = valueKey ? items.map((item) => [item[valueKey], item[labelKey] || item[valueKey]]) :
      ["category", "activity"].includes(key) ? (facets[key === "category" ? "categories" : "activities"] || []).map((item) => [item.slug, item.name]) :
        key === "color" ? (facets.colors || []).map((item) => [item.name, item.name]) :
          (facets.sizes || []).filter((size) => /^UK[\s-]*\d/i.test(size)).map((size) => [size, size]);
    options[key] = [...new Map(pairs.filter(([value]) => value)).entries()].sort(([, a], [, b]) => a.localeCompare(b, undefined, { numeric: true }));
  }
  return options;
}

export function matchesProductFacet(item, filters) {
  return catalogueFacets.every(([key, , valueKey]) => !valueKey || includes(filters[key], item[valueKey]) ||
    (key === "department" && item.department === "unisex" && filters.department.some((value) => ["men", "women"].includes(value))));
}

export function needsVariantDetails(filters) {
  return Boolean(filters.size.length || filters.color.length || filters.category.length || filters.activity.length || filters.min || filters.max
    || filters.minDiscount || filters.maxDiscount || filters.in_stock || filters.sort === "discount");
}

function hasExplicitCategoryTypeMismatch(product, selectedCategories) {
  const categories = product?.categories || [];
  const selected = categories.filter((category) => selectedCategories.some((slug) =>
    String(category.slug || "").toLowerCase() === String(slug).toLowerCase()
  ));
  if (!selected.length) return false;

  const categoryText = selected.map((category) => `${category.slug || ""} ${category.name || ""}`).join(" ").toLowerCase();
  const productType = `${product.product_type_slug || ""} ${product.product_type_name || ""}`.toLowerCase();
  const apparelCategory = /\b(t[\s_-]*shirts?|shirts?|apparel|clothing)\b/.test(categoryText);
  const footwearCategory = /\b(shoes?|sneakers?|footwear|sandals?|boots?)\b/.test(categoryText);
  const apparelProduct = /\b(t[\s_-]*shirts?|shirts?|apparel|clothing|bags?|socks?|accessories)\b/.test(productType);
  const footwearProduct = /\b(shoes?|sneakers?|footwear|sandals?|boots?)\b/.test(productType);

  return (apparelCategory && footwearProduct) || (footwearCategory && apparelProduct);
}

export function filterCatalogue(items, details, filters) {
  const narrow = needsVariantDetails(filters);
  const min = filters.min ? inrToPaise(filters.min) : 0;
  const max = filters.max ? inrToPaise(filters.max) : Infinity;
  const results = [];
  for (const item of items) {
    if (!matchesProductFacet(item, filters)) continue;
    if (!narrow) {
      results.push(item);
      continue;
    }
    const detail = details.get(item.id);
    if (!detail || (filters.category.length && !detail.product?.categories?.some((category) => includes(filters.category, category.slug)))) continue;
    if (filters.category.length && hasExplicitCategoryTypeMismatch(detail.product, filters.category)) continue;
    if (filters.activity.length && !detail.product?.activities?.some((activity) => includes(filters.activity, activity.slug))) continue;
    const variants = (detail.variants || []).filter((variant) => {
      const price = Number(variant.selling_price_paise);
      const percent = discount(variant);
      return includes(filters.size, variant.size_label) && includes(filters.color, variant.color_name) &&
        price >= min && price <= max && percent >= Number(filters.minDiscount || 0) && percent <= Number(filters.maxDiscount || 100) &&
        (!filters.in_stock || Number(variant.available_qty) > 0);
    });
    if (!variants.length) continue;
    results.push({ ...item,
      min_price_paise: Math.min(...variants.map((variant) => Number(variant.selling_price_paise))),
      max_price_paise: Math.max(...variants.map((variant) => Number(variant.selling_price_paise))),
      total_available_qty: variants.reduce((sum, variant) => sum + Number(variant.available_qty || 0), 0),
      matched_discount: Math.max(...variants.map(discount)),
    });
  }
  const compare = {
    price_asc: (a, b) => a.min_price_paise - b.min_price_paise,
    price_desc: (a, b) => b.min_price_paise - a.min_price_paise,
    discount: (a, b) => b.matched_discount - a.matched_discount,
    popular: (a, b) => Number(b.sold_qty || 0) - Number(a.sold_qty || 0),
  }[filters.sort];
  return compare ? results.sort(compare) : results;
}
