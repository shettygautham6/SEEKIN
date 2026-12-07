import { useEffect, useRef } from "react";
import { Minus, Plus, ShoppingBag, Trash2, X } from "lucide-react";
import { useNavigate } from "react-router-dom";
import { Button } from "../ui/Primitives.jsx";
import { formatInrFromPaise } from "../../lib/money.js";
import { resolveProductImage, RETAIL_MAX_LINE_QTY } from "../../lib/storefrontHelpers.js";
import { CatalogueImage } from "./CatalogueImage.jsx";
import { BagSizeChanger } from "./BagSizeChanger.jsx";
import { useCustomer } from "../../app/CustomerContext.jsx";
import { useLocale } from "../../lib/i18n.js";

export function CartDrawer() {
  const { cartOpen, setCartOpen, hydratedCart, updateBagQty, removeFromBag, bagCount } = useCustomer();
  const { t } = useLocale();
  const navigate = useNavigate();
  const closeBtnRef = useRef(null);

  useEffect(() => {
    if (!cartOpen) return;
    closeBtnRef.current?.focus();
    function onKeyDown(e) {
      if (e.key === "Escape") setCartOpen(false);
    }
    window.addEventListener("keydown", onKeyDown);
    return () => window.removeEventListener("keydown", onKeyDown);
  }, [cartOpen, setCartOpen]);

  if (!cartOpen) return null;

  const subtotalPaise = hydratedCart.reduce(
    (acc, item) => acc + (item.detail?.selling_price_paise || 0) * item.qty,
    0
  );

  return (
    <div
      className="fixed inset-0 z-50 flex justify-end"
      role="dialog"
      aria-modal="true"
      aria-label="Shopping Bag"
    >
      <div
        className="fixed inset-0 bg-[var(--backdrop-overlay)] transition-opacity"
        onClick={() => setCartOpen(false)}
      />
      <div className="relative z-10 flex h-full w-full max-w-[440px] flex-col border-l border-[var(--subtle-border)] bg-[var(--surface)] shadow-[var(--shadow-elevated)]">
        <div className="flex h-16 items-center justify-between border-b border-[var(--subtle-border)] px-5">
          <div className="flex items-center gap-2">
            <ShoppingBag className="h-5 w-5" aria-hidden="true" />
            <h2 className="font-display text-2xl font-bold uppercase text-[var(--ink)]">
              {t("bag")} ({bagCount})
            </h2>
          </div>
          <button
            ref={closeBtnRef}
            type="button"
            aria-label="Close shopping bag"
            onClick={() => setCartOpen(false)}
            className="inline-flex h-11 w-11 items-center justify-center rounded-lg hover:bg-[var(--soft-surface)] cursor-pointer"
          >
            <X className="h-5 w-5" />
          </button>
        </div>

        <div className="flex-1 overflow-y-auto p-5 space-y-4">
          {hydratedCart.length === 0 ? (
            <div className="py-16 text-center space-y-3">
              <p className="text-base font-semibold text-[var(--ink)]">{t("emptyBag")}</p>
              <Button
                variant="secondary"
                onClick={() => {
                  setCartOpen(false);
                  navigate("/shop");
                }}
              >
                {t("continueShopping")}
              </Button>
            </div>
          ) : (
            hydratedCart.map((line) => {
              const d = line.detail;
              if (!d) return null;
              const imgSrc = resolveProductImage(d.image_path);
              const maxStock = Math.min(RETAIL_MAX_LINE_QTY, Math.max(1, d.available_qty || 0));
              return (
                <div
                  key={line.variant_id}
                  className="flex gap-3 rounded-xl border border-[var(--subtle-border)] p-3"
                >
                  <CatalogueImage
                    src={imgSrc}
                    alt={d.product_title}
                    className="h-20 w-20 shrink-0 rounded-lg bg-[var(--soft-surface)] object-contain p-1"
                  />
                  <div className="min-w-0 flex-1 space-y-1">
                    <p className="text-sm font-semibold text-[var(--ink)] truncate">{d.product_title}</p>
                    <p className="text-xs text-[var(--muted-text)]">
                      {d.size_label || "ONE SIZE"} • {d.color_name}
                    </p>
                    <BagSizeChanger
                      variantId={line.variant_id}
                      productSlug={d.product_slug}
                      productTitle={d.product_title}
                      colorName={d.color_name}
                      compact
                    />
                    {!d.is_available || d.available_qty <= 0 ? (
                      <p className="text-xs font-semibold text-[var(--error)]">Currently unavailable</p>
                    ) : null}
                    <div className="flex items-center justify-between pt-1">
                      <div className="inline-flex items-center rounded-lg border border-[var(--control-border)]">
                        <button
                          type="button"
                          aria-label={`Decrease quantity for ${d.product_title}`}
                          onClick={() => updateBagQty(line.variant_id, line.qty - 1, maxStock)}
                          className="inline-flex h-11 w-10 items-center justify-center hover:bg-[var(--soft-surface)] cursor-pointer"
                        >
                          <Minus className="h-3.5 w-3.5" />
                        </button>
                        <span className="px-2 text-xs font-semibold tabular-nums">{line.qty}</span>
                        <button
                          type="button"
                          aria-label={`Increase quantity for ${d.product_title}`}
                          disabled={line.qty >= maxStock}
                          onClick={() => updateBagQty(line.variant_id, line.qty + 1, maxStock)}
                          className="inline-flex h-11 w-10 items-center justify-center hover:bg-[var(--soft-surface)] disabled:opacity-40 cursor-pointer"
                        >
                          <Plus className="h-3.5 w-3.5" />
                        </button>
                      </div>

                      <div className="flex items-center gap-2">
                        <span className="text-sm font-bold tabular-nums">
                          {formatInrFromPaise(d.selling_price_paise * line.qty)}
                        </span>
                        <button
                          type="button"
                          aria-label={`Remove ${d.product_title}`}
                          onClick={() => removeFromBag(line.variant_id)}
                          className="inline-flex h-11 w-10 items-center justify-center text-[var(--muted-text)] hover:text-[var(--error)] cursor-pointer"
                        >
                          <Trash2 className="h-4 w-4" />
                        </button>
                      </div>
                    </div>
                  </div>
                </div>
              );
            })
          )}
        </div>

        {hydratedCart.length > 0 ? (
          <div className="border-t border-[var(--subtle-border)] p-5 space-y-3 bg-[var(--surface)]">
            <div className="flex items-baseline justify-between">
              <span className="text-sm font-medium text-[var(--muted-text)]">Estimated Subtotal</span>
              <span className="text-xl font-bold tabular-nums">{formatInrFromPaise(subtotalPaise)}</span>
            </div>
            <p className="text-xs text-[var(--muted-text)]">
              Shipping & discounts calculated at checkout.
            </p>
            <div className="grid grid-cols-2 gap-2">
              <Button
                variant="secondary"
                onClick={() => {
                  setCartOpen(false);
                  navigate("/cart");
                }}
              >
                View Bag
              </Button>
              <Button
                onClick={() => {
                  setCartOpen(false);
                  navigate("/checkout");
                }}
              >
                {t("checkout")}
              </Button>
            </div>
          </div>
        ) : null}
      </div>
    </div>
  );
}
