/**
 * Intelligent search, typo tolerance, comparison (max 3), stock alerts & rule-based discovery.
 * No external paid AI services or fabricated specs/reviews are used.
 */

const RECENT_SEARCH_KEY = "sneakin_recent_searches_v1";
const COMPARE_KEY = "sneakin_compare_ids_v1";
const STOCK_ALERT_KEY = "sneakin_stock_alerts_v1";
const memStore = new Map();

function readKey(key) {
  try {
    if (typeof localStorage !== "undefined") return localStorage.getItem(key);
  } catch {
    // fallback
  }
  return memStore.get(key) ?? null;
}

function writeKey(key, val) {
  memStore.set(key, val);
  try {
    if (typeof localStorage !== "undefined") localStorage.setItem(key, val);
  } catch {
    // ignore storage errors
  }
}

function removeKey(key) {
  memStore.delete(key);
  try {
    if (typeof localStorage !== "undefined") localStorage.removeItem(key);
  } catch {
    // ignore
  }
}

export const TRENDING_SEARCH_TERMS = ["Sneakers", "Running", "Obsidian", "Nike", "Adidas", "Lifestyle", "Sandals"];

export function damerauLevenshtein(a, b) {
  const s1 = String(a || "").toLowerCase();
  const s2 = String(b || "").toLowerCase();
  const len1 = s1.length;
  const len2 = s2.length;
  if (len1 === 0) return len2;
  if (len2 === 0) return len1;

  const dp = Array.from({ length: len1 + 1 }, () => new Array(len2 + 1).fill(0));
  for (let i = 0; i <= len1; i += 1) dp[i][0] = i;
  for (let j = 0; j <= len2; j += 1) dp[0][j] = j;

  for (let i = 1; i <= len1; i += 1) {
    for (let j = 1; j <= len2; j += 1) {
      const cost = s1[i - 1] === s2[j - 1] ? 0 : 1;
      dp[i][j] = Math.min(dp[i - 1][j] + 1, dp[i][j - 1] + 1, dp[i - 1][j - 1] + cost);
      if (i > 1 && j > 1 && s1[i - 1] === s2[j - 2] && s1[i - 2] === s2[j - 1]) {
        dp[i][j] = Math.min(dp[i][j], dp[i - 2][j - 2] + 1);
      }
    }
  }
  return dp[len1][len2];
}

export function fuzzyMatchScore(query, targetText) {
  const q = String(query || "").trim().toLowerCase();
  const t = String(targetText || "").trim().toLowerCase();
  if (!q || !t) return 0;
  if (t === q) return 100;
  if (t.startsWith(q)) return 90;
  if (t.includes(q)) return 80;

  const words = t.split(/[\s\-_/]+/).filter(Boolean);
  let best = 0;
  for (const w of words) {
    if (w.startsWith(q)) return 85;
    const dist = damerauLevenshtein(q, w);
    const maxAllowed = q.length >= 5 ? 2 : 1;
    if (dist <= maxAllowed) {
      best = Math.max(best, 65 - dist * 12);
    }
  }
  return best;
}

export function highlightMatchSegments(text, query) {
  const raw = String(text || "");
  const q = String(query || "").trim();
  if (!q || q.length < 2) return [{ text: raw, match: false }];
  const escaped = q.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
  const regex = new RegExp(`(${escaped})`, "ig");
  return raw
    .split(regex)
    .filter((part) => part.length > 0)
    .map((part) => ({
      text: part,
      match: part.toLowerCase() === q.toLowerCase(),
    }));
}

export function getRecentSearches() {
  try {
    const parsed = JSON.parse(readKey(RECENT_SEARCH_KEY) || "[]");
    return Array.isArray(parsed) ? parsed.filter((s) => typeof s === "string" && s.trim()).slice(0, 6) : [];
  } catch {
    return [];
  }
}

export function saveRecentSearch(term) {
  const clean = String(term || "").trim().slice(0, 80);
  if (clean.length < 2) return getRecentSearches();
  const next = [clean, ...getRecentSearches().filter((x) => x.toLowerCase() !== clean.toLowerCase())].slice(0, 6);
  writeKey(RECENT_SEARCH_KEY, JSON.stringify(next));
  return next;
}

export function clearRecentSearches() {
  removeKey(RECENT_SEARCH_KEY);
  return [];
}

export function getCompareIds() {
  try {
    const parsed = JSON.parse(readKey(COMPARE_KEY) || "[]");
    return Array.isArray(parsed) ? parsed.filter((id) => typeof id === "string" && id.trim()).slice(0, 3) : [];
  } catch {
    return [];
  }
}

export function toggleCompareId(productId) {
  if (!productId) return getCompareIds();
  const current = getCompareIds();
  const exists = current.includes(productId);
  const next = exists ? current.filter((id) => id !== productId) : [...current, productId].slice(-3);
  writeKey(COMPARE_KEY, JSON.stringify(next));
  return next;
}

export function clearCompareIds() {
  removeKey(COMPARE_KEY);
  return [];
}

export function getStockAlerts() {
  try {
    const parsed = JSON.parse(readKey(STOCK_ALERT_KEY) || "[]");
    return Array.isArray(parsed) ? parsed : [];
  } catch {
    return [];
  }
}

export function saveStockAlert({ productId, variantId, productSlug, productTitle, variantLabel }) {
  const existing = getStockAlerts();
  const filtered = existing.filter((item) => item.variantId !== variantId);
  const next = [
    {
      productId,
      variantId,
      productSlug,
      productTitle,
      variantLabel,
      savedAt: new Date().toISOString(),
    },
    ...filtered,
  ].slice(0, 20);
  writeKey(STOCK_ALERT_KEY, JSON.stringify(next));
  return next;
}

export function buildRuleBasedRecommendations(currentProduct, pool = []) {
  if (!currentProduct || !Array.isArray(pool)) {
    return { sameBrand: [], similarPrice: [], relatedType: [] };
  }
  const basePrice = Number(currentProduct.min_price_paise || 0);
  const candidates = pool.filter((p) => p && p.id !== currentProduct.id);
  const sameShoppingContext = (product) => {
    const currentType = String(currentProduct.product_type_slug || "").trim().toLowerCase();
    const candidateType = String(product.product_type_slug || "").trim().toLowerCase();
    if (currentType && currentType !== candidateType) return false;

    const currentDepartment = String(currentProduct.department || "").trim().toLowerCase();
    const candidateDepartment = String(product.department || "").trim().toLowerCase();
    return !currentDepartment || !candidateDepartment || currentDepartment === candidateDepartment ||
      currentDepartment === "unisex" || candidateDepartment === "unisex";
  };

  const sameBrand = candidates
    .filter((p) => sameShoppingContext(p) && currentProduct.brand_slug && p.brand_slug === currentProduct.brand_slug)
    .slice(0, 4);

  const similarPrice = candidates
    .filter((p) => {
      if (basePrice <= 0 || !sameShoppingContext(p)) return false;
      const pPrice = Number(p.min_price_paise || 0);
      return pPrice >= basePrice * 0.75 && pPrice <= basePrice * 1.25;
    })
    .slice(0, 4);

  const relatedType = candidates
    .filter((p) => sameShoppingContext(p) && p.product_type_slug && p.product_type_slug === currentProduct.product_type_slug)
    .slice(0, 4);

  return { sameBrand, similarPrice, relatedType };
}
