import { useQuery } from "@tanstack/react-query";
import { fetchProductDetail } from "../../services/storefrontApi.js";
import { useCustomer } from "../../app/CustomerContext.jsx";

/**
 * Reusable inline size switcher for Shopping Bag lines in both CartPage and CartDrawer.
 */
export function BagSizeChanger({ variantId, productSlug, productTitle, colorName, compact = false }) {
  const { changeBagVariant } = useCustomer();

  const detailQuery = useQuery({
    queryKey: ["storefront-pdp", productSlug],
    queryFn: () => fetchProductDetail(productSlug),
    enabled: Boolean(productSlug),
    staleTime: 60_000,
  });

  const allVariants = detailQuery.data?.variants || [];
  const sameColor = colorName ? allVariants.filter((v) => v.color_name === colorName) : allVariants;
  const options = sameColor.length > 1 ? sameColor : allVariants;

  if (options.length <= 1) return null;

  return (
    <label className={`inline-flex items-center gap-1.5 ${compact ? "text-[11px]" : "text-xs"} text-[var(--muted-text)]`}>
      <span>Size:</span>
      <select
        aria-label={`Change size for ${productTitle}`}
        value={variantId}
        onChange={(e) => {
          const nextId = e.target.value;
          const nextVar = options.find((v) => v.id === nextId);
          if (nextVar) {
            changeBagVariant(variantId, nextVar.id, Math.max(0, Number(nextVar.available_qty || 0)));
          }
        }}
        className="min-h-[34px] rounded-md border border-[var(--control-border)] bg-[var(--surface)] px-2 py-1 text-xs font-medium leading-tight text-[var(--ink)] cursor-pointer"
      >
        {options.map((v) => {
          const avail = Number(v.available_qty || 0);
          return (
            <option key={v.id} value={v.id} disabled={avail <= 0 && v.id !== variantId}>
              {v.size_label || "ONE SIZE"}{avail <= 0 ? " (Out)" : ""}
            </option>
          );
        })}
      </select>
    </label>
  );
}
