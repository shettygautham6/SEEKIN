import { getPublicMediaUrl } from "../services/adminApi.js";

export function resolveProductImage(imagePath) {
  return getPublicMediaUrl(imagePath);
}

export function normalizeUtr(raw) {
  return String(raw || "")
    .trim()
    .replace(/[^a-zA-Z0-9]/g, "")
    .toUpperCase();
}

export function getDiscountPercent(mrpPaise, sellPaise) {
  if (!mrpPaise || !sellPaise || sellPaise >= mrpPaise) return 0;
  return Math.round(((mrpPaise - sellPaise) * 100) / mrpPaise);
}

export function mapOrderStatusTone(status) {
  switch (status) {
    case "delivered":
    case "verified":
    case "captured":
    case "cod_collected":
      return "success";
    case "pending_payment":
    case "pending_verification":
    case "cod_pending":
    case "confirmed":
    case "processing":
    case "return_requested":
      return "warning";
    case "cancelled":
    case "rejected":
    case "expired":
    case "failed":
    case "refunded":
      return "danger";
    default:
      return "neutral";
  }
}

export function formatStatusLabel(status) {
  if (!status) return "Unknown";
  return String(status)
    .replace(/_/g, " ")
    .replace(/\b\w/g, (ch) => ch.toUpperCase());
}

/**
 * Deterministic variant selector matcher for Colour x Size grids.
 */
export function resolveMatchingVariant(variants = [], selectedColor, selectedSize) {
  if (!variants.length) return null;
  if (selectedColor && selectedSize) {
    return (
      variants.find(
        (v) => v.color_name === selectedColor && (v.size_label || "ONE_SIZE") === selectedSize
      ) || null
    );
  }
  if (selectedColor && !selectedSize) {
    const colorVars = variants.filter((v) => v.color_name === selectedColor);
    if (colorVars.length === 1 && !colorVars[0].size_label) return colorVars[0];
  }
  return null;
}

export const RETAIL_MAX_LINE_QTY = 50;
export const WHOLESALE_MIN_ORDER_QTY = 20;
export const WHOLESALE_MAX_LINE_QTY = 500;

/**
 * Deterministically merges guest cart items [{ variant_id, qty }] with server/existing items,
 * avoiding duplicates and clamping to validated available_qty.
 */
export function mergeCartLines(existingLines = [], incomingLines = [], stockLookup = {}, maxCap = RETAIL_MAX_LINE_QTY) {
  const map = new Map();
  for (const item of [...existingLines, ...incomingLines]) {
    if (!item?.variant_id || !Number.isInteger(item.qty) || item.qty <= 0) continue;
    map.set(item.variant_id, (map.get(item.variant_id) || 0) + item.qty);
  }
  const merged = [];
  for (const [variant_id, totalQty] of map.entries()) {
    const maxAvail = stockLookup[variant_id];
    const capped =
      typeof maxAvail === "number" ? Math.min(maxCap, Math.min(Math.max(0, maxAvail), totalQty)) : Math.min(maxCap, totalQty);
    if (capped > 0) merged.push({ variant_id, qty: capped });
  }
  return merged;
}

/**
 * Identifies seeded placeholder "Primary: Demo Residency..." addresses so customer/business
 * checkouts never display synthetic seed residency strings.
 */
export function isDemoResidencyAddress(addr) {
  if (!addr) return false;
  const lineText = `${addr.line1 || ""} ${addr.line2 || ""}`;
  return /demo\s*residency/i.test(lineText);
}

export function filterRealSavedAddresses(addresses = []) {
  return (Array.isArray(addresses) ? addresses : []).filter((a) => !isDemoResidencyAddress(a));
}

export function getCartTotalQty(lines = []) {
  return (Array.isArray(lines) ? lines : []).reduce((sum, item) => sum + Math.max(0, Number(item?.qty || 0)), 0);
}

/** Convert an explicit customer return selection into the RPC item payload. */
export function buildReturnItemRequests(orderItems = [], selections = {}) {
  if (!Array.isArray(orderItems) || !selections || typeof selections !== "object") return [];
  return orderItems.flatMap((item) => {
    const orderedQty = Number(item?.qty);
    const requestedQty = Number(selections[item?.id]);
    if (!item?.id || !Number.isFinite(orderedQty) || orderedQty < 1 || !Number.isFinite(requestedQty) || requestedQty < 1) return [];
    return [{ order_item_id: item.id, qty: Math.min(orderedQty, Math.floor(requestedQty)) }];
  });
}

export function evaluateWholesaleMinimum(lines = [], minUnits = WHOLESALE_MIN_ORDER_QTY) {
  const totalQty = getCartTotalQty(lines);
  return {
    totalQty,
    minUnits,
    met: totalQty >= minUnits,
    remaining: Math.max(0, minUnits - totalQty),
  };
}

export function normalizePincodeInput(raw) {
  return String(raw || "")
    .replace(/[^0-9]/g, "")
    .slice(0, 6);
}

/**
 * Applies verified PIN lookup city/state fields onto an address draft without overwriting other fields.
 */
export function applyPincodeLookupToAddress(prevAddress = {}, lookupResult) {
  if (!lookupResult?.serviceable) return prevAddress;
  return {
    ...prevAddress,
    pincode: lookupResult.pincode || prevAddress.pincode,
    city: lookupResult.city || prevAddress.city,
    state: lookupResult.state || prevAddress.state,
  };
}

/**
 * Extracts structured delivery fields (line1, line2, city, state, pincode, lat, lon)
 * from an OpenStreetMap Nominatim search or reverse-geocode result.
 */
export function parseNominatimPlace(place) {
  if (!place) return null;
  const addr = place.address || {};
  const streetParts = [addr.house_number, addr.road || addr.pedestrian || addr.footway].filter(Boolean);
  const firstDisplaySegment = String(place.display_name || "")
    .split(",")[0]
    ?.trim();
  const line1 = streetParts.join(" ") || addr.neighbourhood || addr.suburb || firstDisplaySegment || "";
  const areaParts = [addr.neighbourhood, addr.suburb, addr.residential].filter(
    (part) => part && !line1.toLowerCase().includes(part.toLowerCase())
  );
  const city =
    addr.city ||
    addr.town ||
    addr.village ||
    addr.municipality ||
    addr.city_district ||
    addr.state_district ||
    "";
  const state = addr.state || "";
  const pincode = normalizePincodeInput(addr.postcode);
  const lat = Number(place.lat);
  const lon = Number(place.lon);

  return {
    displayName: place.display_name || "",
    line1,
    line2: areaParts.join(", "),
    city,
    state,
    pincode,
    lat: Number.isFinite(lat) ? lat : null,
    lon: Number.isFinite(lon) ? lon : null,
  };
}

/**
 * Builds an OpenStreetMap embed URL around verified finite coordinates.
 */
export function buildOsmEmbedUrl(lat, lon, delta = 0.008) {
  const numLat = Number(lat);
  const numLon = Number(lon);
  if (!Number.isFinite(numLat) || !Number.isFinite(numLon)) return "";
  const minLon = (numLon - delta).toFixed(6);
  const minLat = (numLat - delta).toFixed(6);
  const maxLon = (numLon + delta).toFixed(6);
  const maxLat = (numLat + delta).toFixed(6);
  return `https://www.openstreetmap.org/export/embed.html?bbox=${minLon}%2C${minLat}%2C${maxLon}%2C${maxLat}&layer=mapnik&marker=${numLat.toFixed(6)}%2C${numLon.toFixed(6)}`;
}
