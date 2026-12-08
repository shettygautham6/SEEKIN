import { Link } from "react-router-dom";
import { useQueries } from "@tanstack/react-query";
import { GitCompareArrows, Heart, ShoppingBag, Trash2 } from "lucide-react";
import { Badge, Button, Card, EmptyState } from "../../../components/ui/Primitives.jsx";
import { CatalogueImage } from "../../../components/storefront/CatalogueImage.jsx";
import { fetchProductDetail, browseProducts } from "../../../services/storefrontApi.js";
import { formatInrFromPaise } from "../../../lib/money.js";
import { getDiscountPercent, resolveProductImage } from "../../../lib/storefrontHelpers.js";
import { resolveCardMediaPaths } from "../../../lib/localProductMedia.js";
import { useCustomer } from "../../../app/CustomerContext.jsx";
import { useQuery } from "@tanstack/react-query";

export function ComparePage() {
  const { compareIds, toggleCompare, clearCompare, addToBag, isWishlisted, toggleWishlist } = useCustomer();

  const poolQuery = useQuery({
    queryKey: ["compare-pool"],
    queryFn: () => browseProducts({ page_size: 40 }),
    enabled: compareIds.length > 0,
  });

  const matchedSummaries = (poolQuery.data?.items || []).filter((item) => compareIds.includes(item.id));

  const detailQueries = useQueries({
    queries: matchedSummaries.map((item) => ({
      queryKey: ["storefront-pdp", item.slug],
      queryFn: () => fetchProductDetail(item.slug),
      enabled: Boolean(item.slug),
    })),
  });

  const entries = matchedSummaries.map((summary, idx) => {
    const detail = detailQueries[idx]?.data;
    const product = detail?.product || summary;
    const variants = detail?.variants || [];
    const totalAvail = variants.length
      ? variants.reduce((s, v) => s + Number(v.available_qty || 0), 0)
      : Number(summary.total_available_qty || 0);
    const minSell = variants.length
      ? Math.min(...variants.map((v) => Number(v.selling_price_paise || 0)))
      : Number(summary.min_price_paise || 0);
    const maxMrp = variants.length
      ? Math.max(...variants.map((v) => Number(v.mrp_paise || minSell)))
      : Number(summary.max_mrp_paise || minSell);
    const firstInStock = variants.find((v) => Number(v.available_qty || 0) > 0) || null;
    const sizes = [...new Set(variants.filter((v) => Number(v.available_qty || 0) > 0).map((v) => v.size_label || "ONE SIZE"))];
    const colors = [...new Set(variants.map((v) => v.color_name).filter(Boolean))];
    const activities = (detail?.activities || []).map((a) => a.name);

    return {
      summary,
      product,
      totalAvail,
      minSell,
      maxMrp,
      discountPct: getDiscountPercent(maxMrp, minSell),
      firstInStock,
      sizes,
      colors,
      activities,
      image: resolveProductImage(resolveCardMediaPaths(summary).imagePath || detail?.media?.find((media) => !String(media.storage_path || "").startsWith("/demo-assets/"))?.storage_path),
    };
  });

  return (
    <div className="mx-auto max-w-[1440px] px-4 md:px-8 lg:px-12 py-10 space-y-6">
      <div className="flex flex-wrap items-end justify-between gap-4 border-b border-[var(--subtle-border)] pb-4">
        <div>
          <h1 className="font-display text-4xl md:text-5xl font-bold uppercase flex items-center gap-2">
            <GitCompareArrows className="h-8 w-8 text-[var(--strong-accent)]" aria-hidden="true" />
            Compare Sneakers ({compareIds.length}/3)
          </h1>
          <p className="text-xs text-[var(--muted-text)] mt-1">
            Side-by-side comparison using verified catalogue pricing, stock, sizes, materials, and specifications.
          </p>
        </div>
        {compareIds.length > 0 ? (
          <Button variant="secondary" size="sm" onClick={clearCompare}>
            Clear Comparison
          </Button>
        ) : null}
      </div>

      {compareIds.length === 0 ? (
        <EmptyState
          title="No products selected to compare"
          description="Tap the Compare icon on up to 3 sneakers in the shop or product page to inspect specifications side-by-side."
          action={<Link to="/shop" className="inline-flex min-h-[44px] items-center rounded-lg bg-[var(--ink)] px-5 text-xs font-semibold text-[var(--ink-inverse)]">Browse Catalogue</Link>}
        />
      ) : poolQuery.isLoading ? (
        <p className="text-sm text-[var(--muted-text)]">Loading selected comparison specs...</p>
      ) : (
        <div className="overflow-x-auto rounded-2xl border border-[var(--subtle-border)] bg-[var(--surface)]">
          <table className="w-full min-w-[640px] text-left text-xs">
            <thead>
              <tr className="border-b border-[var(--subtle-border)] bg-[var(--soft-surface)]">
                <th className="p-4 w-44 uppercase tracking-[0.05em] text-[var(--muted-text)]">Specification</th>
                {entries.map((e) => (
                  <th key={e.product.id} className="p-4 align-top">
                    <div className="space-y-2">
                      <Link to={`/product/${e.product.slug}`} className="block aspect-[4/3] rounded-xl bg-[var(--surface)] border border-[var(--subtle-border)] p-3">
                        <CatalogueImage src={e.image} alt={e.product.title} className="h-full w-full object-contain" />
                      </Link>
                      <div className="flex items-start justify-between gap-2">
                        <Link to={`/product/${e.product.slug}`} className="font-display text-xl font-bold uppercase hover:underline">
                          {e.product.title}
                        </Link>
                        <button
                          type="button"
                          aria-label={`Remove ${e.product.title} from compare`}
                          onClick={() => toggleCompare(e.product.id)}
                          className="p-1.5 rounded-md hover:bg-[var(--surface)] text-[var(--muted-text)] cursor-pointer"
                        >
                          <Trash2 className="h-4 w-4" />
                        </button>
                      </div>
                    </div>
                  </th>
                ))}
              </tr>
            </thead>
            <tbody className="divide-y divide-[var(--subtle-border)]">
              <tr>
                <td className="p-3 font-semibold text-[var(--muted-text)]">Brand</td>
                {entries.map((e) => (
                  <td key={e.product.id} className="p-3 font-semibold">
                    {e.product.is_demo_data ? "SNEAKIN Demonstration" : e.product.brand_name || "—"}
                  </td>
                ))}
              </tr>
              <tr>
                <td className="p-3 font-semibold text-[var(--muted-text)]">Price & Discount</td>
                {entries.map((e) => (
                  <td key={e.product.id} className="p-3 tabular-nums">
                    <span className="font-bold text-sm">{formatInrFromPaise(e.minSell)}</span>{" "}
                    {e.discountPct > 0 ? <Badge tone="accent">{e.discountPct}% OFF</Badge> : null}
                  </td>
                ))}
              </tr>
              <tr>
                <td className="p-3 font-semibold text-[var(--muted-text)]">Type & Intended Usage</td>
                {entries.map((e) => (
                  <td key={e.product.id} className="p-3 capitalize">
                    {e.product.product_type_name || e.summary.product_type_slug || "Footwear"}
                    {e.activities.length > 0 ? ` • ${e.activities.join(", ")}` : ""}
                  </td>
                ))}
              </tr>
              <tr>
                <td className="p-3 font-semibold text-[var(--muted-text)]">Available Sizes</td>
                {entries.map((e) => (
                  <td key={e.product.id} className="p-3">
                    {e.sizes.length > 0 ? e.sizes.join(", ") : <span className="text-[var(--error)]">Out of stock</span>}
                  </td>
                ))}
              </tr>
              <tr>
                <td className="p-3 font-semibold text-[var(--muted-text)]">Colourways</td>
                {entries.map((e) => <td key={e.product.id} className="p-3">{e.colors.join(", ") || "Standard"}</td>)}
              </tr>
              <tr>
                <td className="p-3 font-semibold text-[var(--muted-text)]">Material & Style Code</td>
                {entries.map((e) => (
                  <td key={e.product.id} className="p-3">
                    {e.product.material || "Not specified"}
                    {e.product.style_code ? <span className="block font-mono text-[11px] text-[var(--muted-text)]">Code: {e.product.style_code}</span> : null}
                  </td>
                ))}
              </tr>
              <tr>
                <td className="p-3 font-semibold text-[var(--muted-text)]">Stock Status</td>
                {entries.map((e) => (
                  <td key={e.product.id} className="p-3 tabular-nums">
                    <Badge tone={e.totalAvail > 0 ? "success" : "danger"}>
                      {e.totalAvail > 0 ? `${e.totalAvail} units available` : "Sold Out"}
                    </Badge>
                  </td>
                ))}
              </tr>
              <tr>
                <td className="p-3 font-semibold text-[var(--muted-text)]">Quick Actions</td>
                {entries.map((e) => {
                  const wished = isWishlisted(e.product.id);
                  return (
                    <td key={e.product.id} className="p-3">
                      <div className="flex flex-wrap gap-2">
                        <Button
                          size="sm"
                          disabled={!e.firstInStock}
                          onClick={() => e.firstInStock && addToBag(e.firstInStock.id, 1, e.firstInStock.available_qty, true)}
                        >
                          <ShoppingBag className="h-3.5 w-3.5 mr-1" /> Add to Bag
                        </Button>
                        <Button
                          size="sm"
                          variant="secondary"
                          aria-label={wished ? "Remove from wishlist" : "Add to wishlist"}
                          onClick={() => toggleWishlist(e.product.id)}
                        >
                          <Heart className={`h-3.5 w-3.5 ${wished ? "fill-[var(--energy-pink)] text-[var(--energy-pink)]" : ""}`} />
                        </Button>
                      </div>
                    </td>
                  );
                })}
              </tr>
            </tbody>
          </table>
        </div>
      )}

      {compareIds.length > 0 && matchedSummaries.length === 0 && !poolQuery.isLoading ? (
        <Card title="Selected Items Not Loaded">
          <p className="text-xs text-[var(--muted-text)]">
            Clear stale compare entries or open <Link to="/shop" className="underline">Browse Shop</Link> to pick products.
          </p>
        </Card>
      ) : null}
    </div>
  );
}
