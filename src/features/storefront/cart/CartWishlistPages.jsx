import { Link, useNavigate } from "react-router-dom";
import { useQuery } from "@tanstack/react-query";
import { Minus, Plus, Trash2 } from "lucide-react";
import { Badge, Button, Card, EmptyState } from "../../../components/ui/Primitives.jsx";
import { formatInrFromPaise } from "../../../lib/money.js";
import { resolveProductImage, RETAIL_MAX_LINE_QTY } from "../../../lib/storefrontHelpers.js";
import { CatalogueImage } from "../../../components/storefront/CatalogueImage.jsx";
import { useCustomer } from "../../../app/CustomerContext.jsx";
import { useAuth } from "../../../app/AuthContext.jsx";
import { browseProducts, syncServerWishlist } from "../../../services/storefrontApi.js";
import { useLocale } from "../../../lib/i18n.js";

export function CartPage() {
  const { hydratedCart, cartLoading, updateBagQty, removeFromBag, mergeNotice } = useCustomer();
  const { t } = useLocale();
  const navigate = useNavigate();

  const subtotalPaise = hydratedCart.reduce(
    (acc, line) => acc + (line.detail?.selling_price_paise || 0) * line.qty,
    0
  );

  return (
    <div className="mx-auto max-w-[1440px] px-4 md:px-8 lg:px-12 py-10 space-y-6">
      <h1 className="font-display text-4xl md:text-5xl font-bold uppercase">{t("bag")}</h1>

      {mergeNotice ? (
        <p className="rounded-xl border border-amber-500/30 bg-amber-500/10 p-3 text-xs font-medium text-[var(--warning)]">
          {mergeNotice}
        </p>
      ) : null}

      {cartLoading ? (
        <p className="text-sm text-[var(--muted-text)]">Refreshing live prices and stock...</p>
      ) : hydratedCart.length === 0 ? (
        <EmptyState
          title={t("emptyBag")}
          description="Explore sneakers, running shoes, sandals, t-shirts, and accessories."
          action={<Button onClick={() => navigate("/shop")}>{t("continueShopping")}</Button>}
        />
      ) : (
        <div className="grid grid-cols-1 lg:grid-cols-12 gap-8 items-start">
          <div className="lg:col-span-8 space-y-3">
            {hydratedCart.map((line) => {
              const d = line.detail;
              if (!d) return null;
              const maxStock = Math.max(0, d.available_qty || 0);
              const lowOrOos = !d.is_available || maxStock < line.qty;
              return (
                <div
                  key={line.variant_id}
                  className="flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4 rounded-2xl border border-[var(--subtle-border)] bg-[var(--surface)] p-4"
                >
                  <div className="flex items-center gap-4 min-w-0">
                    <CatalogueImage
                      src={resolveProductImage(d.image_path)}
                      alt={d.product_title}
                      className="h-20 w-20 shrink-0 rounded-xl bg-[var(--soft-surface)] object-contain p-1"
                    />
                    <div className="min-w-0 space-y-1">
                      <Link to={`/product/${d.product_slug}`} className="font-semibold hover:underline block truncate">
                        {d.product_title}
                      </Link>
                      <p className="text-xs text-[var(--muted-text)]">
                        {d.brand_name} • {d.size_label || "ONE SIZE"} / {d.color_name}
                      </p>
                      <p className="text-xs font-mono text-[var(--muted-text)]">{d.sku}</p>
                      {lowOrOos ? (
                        <Badge tone="danger">
                          {maxStock === 0 ? "Out of stock — remove item" : `Only ${maxStock} available`}
                        </Badge>
                      ) : null}
                    </div>
                  </div>

                  <div className="flex items-center gap-4 self-end sm:self-center">
                    <div className="inline-flex items-center rounded-lg border border-[var(--control-border)]">
                      <button
                        type="button"
                        aria-label={`Decrease quantity for ${d.product_title}`}
                        onClick={() => updateBagQty(line.variant_id, line.qty - 1, maxStock || 50)}
                        className="inline-flex h-11 w-10 items-center justify-center cursor-pointer"
                      >
                        <Minus className="h-3.5 w-3.5" />
                      </button>
                      <span className="px-2.5 text-sm font-semibold tabular-nums">{line.qty}</span>
                      <button
                        type="button"
                        aria-label={`Increase quantity for ${d.product_title}`}
                        disabled={line.qty >= Math.min(maxStock, RETAIL_MAX_LINE_QTY)}
                        onClick={() => updateBagQty(line.variant_id, line.qty + 1, maxStock)}
                        className="inline-flex h-11 w-10 items-center justify-center disabled:opacity-40 cursor-pointer"
                      >
                        <Plus className="h-3.5 w-3.5" />
                      </button>
                    </div>

                    <div className="text-right tabular-nums min-w-[90px]">
                      <p className="font-bold">{formatInrFromPaise(d.selling_price_paise * line.qty)}</p>
                      <p className="text-xs text-[var(--muted-text)]">{formatInrFromPaise(d.selling_price_paise)} each</p>
                    </div>

                    <button
                      type="button"
                      aria-label={`Remove ${d.product_title}`}
                      onClick={() => removeFromBag(line.variant_id)}
                      className="inline-flex h-11 w-10 items-center justify-center text-[var(--error)] cursor-pointer"
                    >
                      <Trash2 className="h-4 w-4" />
                    </button>
                  </div>
                </div>
              );
            })}
          </div>

          <Card title="Order Estimate" className="lg:col-span-4 space-y-4">
            <div className="flex justify-between text-sm">
              <span className="text-[var(--muted-text)]">Items Subtotal</span>
              <span className="font-bold tabular-nums">{formatInrFromPaise(subtotalPaise)}</span>
            </div>
            <p className="text-xs text-[var(--muted-text)]">
              Delivery shipping & promotional discounts are calculated at checkout.
            </p>
            <Button size="lg" className="w-full" onClick={() => navigate("/checkout")}>
              {t("checkout")}
            </Button>
          </Card>
        </div>
      )}
    </div>
  );
}

export function WishlistPage() {
  const auth = useAuth();
  const { wishlistItems, toggleWishlist } = useCustomer();
  const { t } = useLocale();
  const navigate = useNavigate();

  const signedWishlistQuery = useQuery({
    queryKey: ["customer-wishlist", auth.session?.user?.id],
    queryFn: () => syncServerWishlist([], "merge"),
    enabled: Boolean(auth.session),
  });

  const guestBrowseQuery = useQuery({
    queryKey: ["storefront-wishlist-fallback", wishlistItems.map((w) => w.product_id)],
    queryFn: () => browseProducts({ page_size: 48 }),
    enabled: !auth.session && wishlistItems.length > 0,
  });

  const items = auth.session
    ? signedWishlistQuery.data?.items || []
    : (guestBrowseQuery.data?.items || []).filter((p) =>
        wishlistItems.some((w) => w.product_id === p.id)
      );

  return (
    <div className="mx-auto max-w-[1440px] px-4 md:px-8 lg:px-12 py-10 space-y-6">
      <h1 className="font-display text-4xl md:text-5xl font-bold uppercase">{t("wishlist")}</h1>

      {wishlistItems.length === 0 ? (
        <EmptyState
          title={t("emptyWishlist")}
          description="Tap the heart icon on any sneaker, tee, or accessory to save it here."
          action={<Button onClick={() => navigate("/shop")}>{t("continueShopping")}</Button>}
        />
      ) : (
        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-5">
          {items.map((item) => {
            const pid = item.product_id || item.id;
            return (
              <div key={pid} className="rounded-2xl border border-[var(--subtle-border)] p-4 flex flex-col justify-between gap-3">
                <Link to={`/product/${item.slug}`} className="space-y-3">
                  <div className="aspect-[4/5] rounded-xl bg-[var(--soft-surface)] p-3 flex items-center justify-center">
                    <CatalogueImage
                      src={resolveProductImage(item.image_path)}
                      alt={item.title}
                      className="h-full w-full object-contain"
                    />
                  </div>
                  <div>
                    <p className="text-xs font-semibold uppercase text-[var(--muted-text)]">{item.brand_name}</p>
                    <p className="font-semibold text-sm">{item.title}</p>
                    <p className="text-sm font-bold tabular-nums mt-1">{formatInrFromPaise(item.min_price_paise)}</p>
                  </div>
                </Link>

                <div className="flex gap-2">
                  <Button size="sm" className="flex-1" onClick={() => navigate(`/product/${item.slug}`)}>
                    Select Size
                  </Button>
                  <Button size="sm" variant="ghost" aria-label="Remove from wishlist" onClick={() => toggleWishlist(pid)}>
                    <Trash2 className="h-4 w-4 text-[var(--error)]" />
                  </Button>
                </div>
              </div>
            );
          })}
        </div>
      )}
    </div>
  );
}
