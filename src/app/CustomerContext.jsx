import { createContext, useCallback, useContext, useEffect, useMemo, useRef, useState } from "react";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { useAuth } from "./AuthContext.jsx";
import { resolveVariants, syncServerCart, syncServerWishlist } from "../services/storefrontApi.js";
import { mergeCartLines, RETAIL_MAX_LINE_QTY } from "../lib/storefrontHelpers.js";
import { clearCompareIds, getCompareIds, toggleCompareId } from "../lib/storefrontDiscovery.js";

const CART_KEY = "seekin_guest_cart_v1";
const WISHLIST_KEY = "seekin_guest_wishlist_v1";

function readStorage(key) {
  if (typeof window === "undefined") return [];
  try {
    const raw = window.localStorage.getItem(key);
    const parsed = raw ? JSON.parse(raw) : [];
    return Array.isArray(parsed) ? parsed : [];
  } catch {
    return [];
  }
}

function writeStorage(key, val) {
  if (typeof window === "undefined") return;
  window.localStorage.setItem(key, JSON.stringify(val));
}

const CustomerContext = createContext(null);

export function CustomerProvider({ children }) {
  const auth = useAuth();
  const qc = useQueryClient();
  const prevUidRef = useRef(null);

  const [cartLines, setCartLines] = useState(() => readStorage(CART_KEY));
  const [wishlistItems, setWishlistItems] = useState(() => readStorage(WISHLIST_KEY));
  const [compareIds, setCompareIds] = useState(() => getCompareIds());
  const [cartOpen, setCartOpen] = useState(false);
  const [announcement, setAnnouncement] = useState("");
  const [mergeNotice, setMergeNotice] = useState("");

  const userId = auth.session?.user?.id || null;

  // Persist guest cart/wishlist locally when signed out; sync & merge cleanly on sign-in
  useEffect(() => {
    const prevUid = prevUidRef.current;
    if (prevUid && !userId) {
      // Logout: clear customer-private caches & reset active local view cleanly
      qc.removeQueries({ predicate: (q) => String(q.queryKey[0] || "").startsWith("customer-") });
      setCartLines([]);
      setWishlistItems([]);
      writeStorage(CART_KEY, []);
      writeStorage(WISHLIST_KEY, []);
      setMergeNotice("");
    }
    prevUidRef.current = userId;
  }, [userId, qc]);

  useEffect(() => {
    if (!userId || auth.loading) return;
    let active = true;
    async function mergeOnLogin() {
      try {
        const guestCart = readStorage(CART_KEY);
        const guestWl = readStorage(WISHLIST_KEY);
        const [cartRes, wlRes] = await Promise.all([
          syncServerCart(guestCart, "merge"),
          syncServerWishlist(guestWl, "merge"),
        ]);
        if (!active) return;
        setCartLines(cartRes?.items || []);
        setWishlistItems((wlRes?.items || []).map((w) => ({ product_id: w.product_id, variant_id: w.variant_id })));
        writeStorage(CART_KEY, []);
        writeStorage(WISHLIST_KEY, []);
        if ((cartRes?.adjustments || []).length > 0) {
          setMergeNotice("Some bag quantities were adjusted to match live stock availability.");
        }
      } catch {
        // Non-fatal fallback if Phase 2 SQL not yet applied or transient error
      }
    }
    mergeOnLogin();
    return () => {
      active = false;
    };
  }, [userId, auth.loading]);

  const variantIds = useMemo(() => cartLines.map((c) => c.variant_id), [cartLines]);

  const cartDetailsQuery = useQuery({
    queryKey: ["storefront-cart-variants", variantIds],
    queryFn: () => resolveVariants(variantIds),
    enabled: variantIds.length > 0,
  });

  const hydratedCart = useMemo(() => {
    const detailsMap = new Map((cartDetailsQuery.data || []).map((d) => [d.variant_id, d]));
    return cartLines.map((line) => {
      const detail = detailsMap.get(line.variant_id) || null;
      return {
        variant_id: line.variant_id,
        qty: line.qty,
        detail,
      };
    });
  }, [cartLines, cartDetailsQuery.data]);

  const bagCount = useMemo(() => cartLines.reduce((acc, l) => acc + (l.qty || 0), 0), [cartLines]);
  const wishlistCount = wishlistItems.length;

  const commitCart = useCallback(
    async (nextLines) => {
      setCartLines(nextLines);
      if (userId) {
        try {
          const res = await syncServerCart(nextLines, "replace");
          setCartLines(res?.items || nextLines);
        } catch {
          // Keep optimistic lines visible and allow retry
        }
      } else {
        writeStorage(CART_KEY, nextLines);
      }
    },
    [userId]
  );

  const addToBag = useCallback(
    async (variantId, qty = 1, availableQty = RETAIL_MAX_LINE_QTY, openDrawer = true, maxCap = RETAIL_MAX_LINE_QTY) => {
      if (!variantId || !Number.isInteger(qty) || qty <= 0) return false;
      const previousQty = cartLines.find((line) => line.variant_id === variantId)?.qty ?? 0;
      if (previousQty >= Math.min(availableQty, maxCap)) return false;
      const merged = mergeCartLines(cartLines, [{ variant_id: variantId, qty }], { [variantId]: availableQty }, maxCap);
      await commitCart(merged);
      setAnnouncement(`Updated bag (${merged.reduce((a, b) => a + b.qty, 0)} items)`);
      if (openDrawer) setCartOpen(true);
      return true;
    },
    [cartLines, commitCart]
  );

  const updateBagQty = useCallback(
    async (variantId, qty, availableQty = RETAIL_MAX_LINE_QTY, maxCap = RETAIL_MAX_LINE_QTY) => {
      const next =
        qty <= 0
          ? cartLines.filter((c) => c.variant_id !== variantId)
          : cartLines.map((c) =>
              c.variant_id === variantId ? { ...c, qty: Math.min(maxCap, Math.min(availableQty, qty)) } : c
            );
      await commitCart(next);
    },
    [cartLines, commitCart]
  );

  const removeFromBag = useCallback(
    async (variantId) => {
      await commitCart(cartLines.filter((c) => c.variant_id !== variantId));
    },
    [cartLines, commitCart]
  );

  const changeBagVariant = useCallback(
    async (oldVariantId, newVariantId, availableQty = RETAIL_MAX_LINE_QTY, maxCap = RETAIL_MAX_LINE_QTY) => {
      if (!oldVariantId || !newVariantId || oldVariantId === newVariantId) return false;
      const existingLine = cartLines.find((c) => c.variant_id === oldVariantId);
      if (!existingLine) return false;
      const withoutOld = cartLines.filter((c) => c.variant_id !== oldVariantId);
      const merged = mergeCartLines(
        withoutOld,
        [{ variant_id: newVariantId, qty: existingLine.qty }],
        { [newVariantId]: availableQty },
        maxCap
      );
      if (merged.length === withoutOld.length && !withoutOld.some((c) => c.variant_id === newVariantId)) {
        return false;
      }
      await commitCart(merged);
      setAnnouncement("Updated bag item size");
      return true;
    },
    [cartLines, commitCart]
  );

  const clearBag = useCallback(async () => {
    await commitCart([]);
  }, [commitCart]);

  const toggleWishlist = useCallback(
    async (productId, variantId = null) => {
      if (!productId) return;
      const exists = wishlistItems.some((w) => w.product_id === productId);
      const next = exists
        ? wishlistItems.filter((w) => w.product_id !== productId)
        : [{ product_id: productId, variant_id: variantId }, ...wishlistItems];
      setWishlistItems(next);
      setAnnouncement(exists ? "Removed from wishlist" : "Saved to wishlist");
      if (userId) {
        try {
          await syncServerWishlist(next, "replace");
          qc.invalidateQueries({ queryKey: ["customer-wishlist"] });
        } catch {
          // Preserve local fallback state on transient failure
        }
      } else {
        writeStorage(WISHLIST_KEY, next);
      }
    },
    [wishlistItems, userId, qc]
  );

  const isWishlisted = useCallback(
    (productId) => wishlistItems.some((w) => w.product_id === productId),
    [wishlistItems]
  );

  const toggleCompare = useCallback((productId) => {
    const next = toggleCompareId(productId);
    setCompareIds(next);
    setAnnouncement(next.includes(productId) ? "Added to comparison list (max 3)" : "Removed from comparison list");
    return next;
  }, []);

  const clearCompare = useCallback(() => {
    setCompareIds(clearCompareIds());
  }, []);

  const isCompared = useCallback((productId) => compareIds.includes(productId), [compareIds]);

  return (
    <CustomerContext.Provider
      value={{
        cartLines,
        hydratedCart,
        cartLoading: cartDetailsQuery.isLoading && variantIds.length > 0,
        bagCount,
        wishlistItems,
        wishlistCount,
        compareIds,
        cartOpen,
        setCartOpen,
        announcement,
        mergeNotice,
        setMergeNotice,
        addToBag,
        updateBagQty,
        removeFromBag,
        changeBagVariant,
        clearBag,
        toggleWishlist,
        isWishlisted,
        toggleCompare,
        clearCompare,
        isCompared,
      }}
    >
      {children}
      <div className="sr-only" aria-live="polite" aria-atomic="true">
        {announcement}
      </div>
    </CustomerContext.Provider>
  );
}

// eslint-disable-next-line react-refresh/only-export-components
export function useCustomer() {
  const ctx = useContext(CustomerContext);
  if (!ctx) throw new Error("useCustomer must be used inside CustomerProvider");
  return ctx;
}
