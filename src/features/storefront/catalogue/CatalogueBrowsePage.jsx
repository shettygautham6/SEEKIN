import { useState } from "react";
import { Link, useParams, useSearchParams } from "react-router-dom";
import { useQuery } from "@tanstack/react-query";
import { SlidersHorizontal, X } from "lucide-react";
import { Badge, Button, EmptyState, ErrorState } from "../../../components/ui/Primitives.jsx";
import { ProductCard } from "../../../components/storefront/ProductCard.jsx";
import { browseProducts } from "../../../services/storefrontApi.js";
import { inrToPaise } from "../../../lib/money.js";
import { useLocale } from "../../../lib/i18n.js";

function FilterControls({ facets, state, onChange, onClear }) {
  return (
    <div className="space-y-5 text-sm">
      <div>
        <h3 className="text-xs font-semibold uppercase tracking-[0.06em] text-[var(--muted-text)] mb-2">Department</h3>
        <div className="flex flex-wrap gap-1.5">
          {["", "men", "women", "kids", "accessories", "unisex"].map((d) => (
            <button
              key={d || "all"}
              type="button"
              onClick={() => onChange({ ...state, department: d, page: 1 })}
              className={`min-h-[36px] rounded-lg border px-2.5 text-xs font-semibold capitalize cursor-pointer ${
                state.department === d
                  ? "border-[var(--ink)] bg-[var(--ink)] text-[var(--ink-inverse)]"
                  : "border-[var(--subtle-border)] hover:bg-[var(--soft-surface)]"
              }`}
            >
              {d || "All"}
            </button>
          ))}
        </div>
      </div>

      <div>
        <h3 className="text-xs font-semibold uppercase tracking-[0.06em] text-[var(--muted-text)] mb-2">Product Type</h3>
        <select
          aria-label="Product Type"
          value={state.type}
          onChange={(e) => onChange({ ...state, type: e.target.value, page: 1 })}
          className="min-h-[44px] w-full rounded-lg border border-[var(--control-border)] bg-[var(--surface)] px-3 text-sm"
        >
          <option value="">All Types</option>
          {(facets?.product_types || []).map((pt) => (
            <option key={pt.slug} value={pt.slug}>{pt.name}</option>
          ))}
        </select>
      </div>

      <div>
        <h3 className="text-xs font-semibold uppercase tracking-[0.06em] text-[var(--muted-text)] mb-2">Brand</h3>
        <select
          aria-label="Brand"
          value={state.brand}
          onChange={(e) => onChange({ ...state, brand: e.target.value, page: 1 })}
          className="min-h-[44px] w-full rounded-lg border border-[var(--control-border)] bg-[var(--surface)] px-3 text-sm"
        >
          <option value="">All Brands</option>
          {(facets?.brands || []).map((b) => (
            <option key={b.slug} value={b.slug}>{b.name}</option>
          ))}
        </select>
      </div>

      <div>
        <h3 className="text-xs font-semibold uppercase tracking-[0.06em] text-[var(--muted-text)] mb-2">Activity</h3>
        <select
          aria-label="Activity"
          value={state.activity}
          onChange={(e) => onChange({ ...state, activity: e.target.value, page: 1 })}
          className="min-h-[44px] w-full rounded-lg border border-[var(--control-border)] bg-[var(--surface)] px-3 text-sm"
        >
          <option value="">All Activities</option>
          {(facets?.activities || []).map((a) => (
            <option key={a.slug} value={a.slug}>{a.name}</option>
          ))}
        </select>
      </div>

      {(facets?.sizes || []).length > 0 ? (
        <div>
          <h3 className="text-xs font-semibold uppercase tracking-[0.06em] text-[var(--muted-text)] mb-2">Size</h3>
          <div className="flex flex-wrap gap-1.5">
            {facets.sizes.map((sz) => (
              <button
                key={sz}
                type="button"
                onClick={() => onChange({ ...state, size: state.size === sz ? "" : sz, page: 1 })}
                className={`min-h-[38px] min-w-[44px] rounded-lg border px-2 text-xs font-semibold cursor-pointer ${
                  state.size === sz
                    ? "border-[var(--ink)] bg-[var(--ink)] text-[var(--ink-inverse)]"
                    : "border-[var(--subtle-border)] hover:bg-[var(--soft-surface)]"
                }`}
              >
                {sz}
              </button>
            ))}
          </div>
        </div>
      ) : null}

      {(facets?.colors || []).length > 0 ? (
        <div>
          <h3 className="text-xs font-semibold uppercase tracking-[0.06em] text-[var(--muted-text)] mb-2">Colour</h3>
          <div className="flex flex-wrap gap-2">
            {facets.colors.map((c) => (
              <button
                key={c.name}
                type="button"
                onClick={() => onChange({ ...state, color: state.color === c.name ? "" : c.name, page: 1 })}
                aria-label={`Filter by ${c.name}`}
                aria-pressed={state.color === c.name}
                className={`inline-flex min-h-[38px] items-center gap-1.5 rounded-full border px-2.5 text-xs font-medium cursor-pointer ${
                  state.color === c.name ? "border-[var(--ink)] ring-1 ring-[var(--ink)]" : "border-[var(--subtle-border)]"
                }`}
              >
                <span className="h-3.5 w-3.5 rounded-full border border-black/15" style={{ backgroundColor: c.hex }} />
                <span>{c.name}</span>
              </button>
            ))}
          </div>
        </div>
      ) : null}

      <div className="grid grid-cols-2 gap-2">
        <div>
          <label htmlFor="min-inr" className="block text-xs font-semibold text-[var(--muted-text)] mb-1">Min ₹</label>
          <input
            id="min-inr"
            type="number"
            min="0"
            value={state.min}
            onChange={(e) => onChange({ ...state, min: e.target.value, page: 1 })}
            placeholder="0"
            className="min-h-[42px] w-full rounded-lg border border-[var(--control-border)] bg-[var(--surface)] px-2.5 text-sm"
          />
        </div>
        <div>
          <label htmlFor="max-inr" className="block text-xs font-semibold text-[var(--muted-text)] mb-1">Max ₹</label>
          <input
            id="max-inr"
            type="number"
            min="0"
            value={state.max}
            onChange={(e) => onChange({ ...state, max: e.target.value, page: 1 })}
            placeholder="20000"
            className="min-h-[42px] w-full rounded-lg border border-[var(--control-border)] bg-[var(--surface)] px-2.5 text-sm"
          />
        </div>
      </div>

      <label className="flex min-h-[44px] items-center gap-2 text-sm font-medium cursor-pointer">
        <input
          type="checkbox"
          checked={state.in_stock}
          onChange={(e) => onChange({ ...state, in_stock: e.target.checked, page: 1 })}
          className="h-4 w-4"
        />
        <span>In stock only</span>
      </label>

      <Button variant="secondary" size="sm" onClick={onClear} className="w-full">
        Reset Filters
      </Button>
    </div>
  );
}

export function CatalogueBrowsePage({ routeMode = "shop" }) {
  const { slug } = useParams();
  const [searchParams, setSearchParams] = useSearchParams();
  const { t } = useLocale();
  const [mobileSheetOpen, setMobileSheetOpen] = useState(false);

  const filterState = {
    q: searchParams.get("q") || "",
    department: routeMode === "department" ? (slug || "") : searchParams.get("department") || "",
    category: routeMode === "category" ? (slug || "") : searchParams.get("category") || "",
    brand: routeMode === "brand" ? (slug || "") : searchParams.get("brand") || "",
    type: routeMode === "collection" && slug !== "all" ? (slug || "") : searchParams.get("type") || "",
    activity: routeMode === "activity" ? (slug || "") : searchParams.get("activity") || "",
    size: searchParams.get("size") || "",
    color: searchParams.get("color") || "",
    min: searchParams.get("min") || "",
    max: searchParams.get("max") || "",
    in_stock: searchParams.get("in_stock") === "1",
    sort: searchParams.get("sort") || "newest",
    page: Math.max(1, Number(searchParams.get("page") || 1)),
  };

  const [draftMobile, setDraftMobile] = useState(filterState);

  function commitFilters(next) {
    const sp = new URLSearchParams();
    if (next.q) sp.set("q", next.q);
    if (routeMode !== "department" && next.department) sp.set("department", next.department);
    if (routeMode !== "category" && next.category) sp.set("category", next.category);
    if (routeMode !== "brand" && next.brand) sp.set("brand", next.brand);
    if (routeMode !== "collection" && next.type) sp.set("type", next.type);
    if (routeMode !== "activity" && next.activity) sp.set("activity", next.activity);
    if (next.size) sp.set("size", next.size);
    if (next.color) sp.set("color", next.color);
    if (next.min) sp.set("min", next.min);
    if (next.max) sp.set("max", next.max);
    if (next.in_stock) sp.set("in_stock", "1");
    if (next.sort && next.sort !== "newest") sp.set("sort", next.sort);
    if (next.page > 1) sp.set("page", String(next.page));
    setSearchParams(sp);
  }

  function clearAll() {
    setSearchParams(new URLSearchParams());
  }

  const rpcParams = {
    q: filterState.q || null,
    department: filterState.department || null,
    category: filterState.category || null,
    brand: filterState.brand || null,
    product_type: filterState.type || null,
    activity: filterState.activity || null,
    size: filterState.size || null,
    color: filterState.color || null,
    min_price_paise: filterState.min ? inrToPaise(filterState.min) : null,
    max_price_paise: filterState.max ? inrToPaise(filterState.max) : null,
    in_stock: filterState.in_stock,
    sort: filterState.sort,
    page: filterState.page,
    page_size: 16,
  };

  const browseQuery = useQuery({
    queryKey: ["storefront-browse", rpcParams],
    queryFn: () => browseProducts(rpcParams),
  });

  const data = browseQuery.data || {};
  const items = data.items || [];
  const totalCount = Number(data.total_count || 0);
  const totalPages = Math.max(1, Math.ceil(totalCount / 16));
  const facets = data.facets || {};

  const heading =
    routeMode === "b2b"
      ? "Wholesale B2B Catalogue"
      : routeMode === "search" && filterState.q
      ? `Search: "${filterState.q}"`
      : slug
      ? slug.replace(/-/g, " ")
      : "All Footwear, Apparel & Accessories";

  const activeChips = [
    filterState.q && { key: "q", label: `"${filterState.q}"` },
    filterState.department && routeMode !== "department" && { key: "department", label: filterState.department },
    filterState.type && routeMode !== "collection" && { key: "type", label: filterState.type },
    filterState.brand && routeMode !== "brand" && { key: "brand", label: filterState.brand },
    filterState.activity && routeMode !== "activity" && { key: "activity", label: filterState.activity },
    filterState.size && { key: "size", label: `Size: ${filterState.size}` },
    filterState.color && { key: "color", label: `Colour: ${filterState.color}` },
    filterState.in_stock && { key: "in_stock", label: "In stock" },
  ].filter(Boolean);

  return (
    <div className="mx-auto max-w-[1440px] px-4 md:px-8 lg:px-12 py-8 space-y-6">
      {routeMode === "b2b" ? (
        <div className="rounded-2xl border border-[var(--subtle-border)] bg-[var(--soft-surface)] p-5 flex flex-wrap items-center justify-between gap-4">
          <div className="space-y-1">
            <Badge tone="accent">Wholesale Business Store • Min 20 Total Units</Badge>
            <p className="text-sm text-[var(--ink)] font-semibold pt-1">
              Dedicated business ordering at wholesale tier prices (minimum 20 total units per business order, separated from personal consumer checkout).
            </p>
          </div>
          <Link
            to="/b2b/checkout"
            className="inline-flex min-h-[44px] items-center rounded-lg bg-[var(--ink)] px-4 text-xs font-semibold uppercase tracking-[0.05em] text-[var(--ink-inverse)] hover:opacity-90"
          >
            Open Business Checkout (/b2b/checkout)
          </Link>
        </div>
      ) : null}

      <div className="flex flex-wrap items-end justify-between gap-4 border-b border-[var(--subtle-border)] pb-4">
        <div>
          <h1 className="font-display text-4xl md:text-5xl font-bold uppercase tracking-tight capitalize">
            {heading}
          </h1>
          <p className="text-sm text-[var(--muted-text)] mt-1 tabular-nums">
            {browseQuery.isLoading ? "Loading products..." : `${totalCount} published product(s)`}
          </p>
        </div>

        <div className="flex items-center gap-2">
          <Button
            variant="secondary"
            size="sm"
            onClick={() => {
              setDraftMobile(filterState);
              setMobileSheetOpen(true);
            }}
            className="lg:hidden"
          >
            <SlidersHorizontal className="h-4 w-4" aria-hidden="true" />
            {t("filters")}
          </Button>

          <select
            aria-label="Sort products"
            value={filterState.sort}
            onChange={(e) => commitFilters({ ...filterState, sort: e.target.value, page: 1 })}
            className="min-h-[44px] rounded-lg border border-[var(--control-border)] bg-[var(--surface)] px-3 text-sm font-medium"
          >
            <option value="newest">Sort: Newest</option>
            <option value="price_asc">Price: Low to High</option>
            <option value="price_desc">Price: High to Low</option>
            <option value="popular">Most Ordered</option>
          </select>
        </div>
      </div>

      {activeChips.length > 0 ? (
        <div className="flex flex-wrap items-center gap-2">
          {activeChips.map((chip) => (
            <button
              key={chip.key}
              type="button"
              onClick={() => commitFilters({ ...filterState, [chip.key]: chip.key === "in_stock" ? false : "", page: 1 })}
              className="inline-flex min-h-[34px] items-center gap-1.5 rounded-full border border-[var(--subtle-border)] bg-[var(--soft-surface)] px-3 text-xs font-semibold cursor-pointer"
            >
              <span>{chip.label}</span>
              <X className="h-3.5 w-3.5" aria-hidden="true" />
            </button>
          ))}
          <button type="button" onClick={clearAll} className="text-xs font-semibold underline px-2 cursor-pointer">
            {t("clearAll")}
          </button>
        </div>
      ) : null}

      <div className="flex gap-8 items-start">
        <aside className="hidden lg:block w-[260px] shrink-0 rounded-2xl border border-[var(--subtle-border)] bg-[var(--surface)] p-5">
          <FilterControls
            facets={facets}
            state={filterState}
            onChange={commitFilters}
            onClear={clearAll}
          />
        </aside>

        <div className="flex-1 min-w-0 space-y-6">
          {browseQuery.isError ? (
            <ErrorState message={browseQuery.error.message} onRetry={browseQuery.refetch} />
          ) : browseQuery.isLoading ? (
            <div className="grid grid-cols-2 md:grid-cols-3 lg:grid-cols-4 gap-4">
              {Array.from({ length: 8 }).map((_, idx) => (
                <div key={idx} className="aspect-[4/5] rounded-2xl bg-[var(--soft-surface)] animate-pulse" />
              ))}
            </div>
          ) : items.length === 0 ? (
            <EmptyState
              title={t("noProducts")}
              description="Try removing a size/colour constraint or resetting all filters."
              action={<Button onClick={clearAll}>{t("clearAll")}</Button>}
            />
          ) : (
            <>
              <div className="grid grid-cols-2 md:grid-cols-3 xl:grid-cols-4 gap-4 md:gap-6">
                {items.map((prod) => (
                  <ProductCard key={prod.id} product={prod} wholesale={routeMode === "b2b"} />
                ))}
              </div>

              {totalPages > 1 ? (
                <div className="flex items-center justify-center gap-3 pt-4">
                  <Button
                    variant="secondary"
                    size="sm"
                    disabled={filterState.page <= 1}
                    onClick={() => commitFilters({ ...filterState, page: filterState.page - 1 })}
                  >
                    Previous
                  </Button>
                  <span className="text-xs font-semibold tabular-nums text-[var(--muted-text)]">
                    Page {filterState.page} of {totalPages}
                  </span>
                  <Button
                    variant="secondary"
                    size="sm"
                    disabled={filterState.page >= totalPages}
                    onClick={() => commitFilters({ ...filterState, page: filterState.page + 1 })}
                  >
                    Next
                  </Button>
                </div>
              ) : null}
            </>
          )}
        </div>
      </div>

      {/* Mobile Full-Height Filter Sheet */}
      {mobileSheetOpen ? (
        <div className="fixed inset-0 z-50 lg:hidden flex flex-col bg-[var(--surface)]" role="dialog" aria-modal="true" aria-label="Product Filters">
          <div className="flex h-16 items-center justify-between border-b border-[var(--subtle-border)] px-4">
            <h2 className="font-display text-2xl font-bold uppercase">{t("filters")}</h2>
            <button
              type="button"
              aria-label="Close filters"
              onClick={() => setMobileSheetOpen(false)}
              className="inline-flex h-11 w-11 items-center justify-center rounded-lg cursor-pointer"
            >
              <X className="h-5 w-5" />
            </button>
          </div>
          <div className="flex-1 overflow-y-auto p-5">
            <FilterControls
              facets={facets}
              state={draftMobile}
              onChange={setDraftMobile}
              onClear={() => {
                clearAll();
                setMobileSheetOpen(false);
              }}
            />
          </div>
          <div className="border-t border-[var(--subtle-border)] p-4 grid grid-cols-2 gap-3">
            <Button
              variant="secondary"
              onClick={() => {
                clearAll();
                setMobileSheetOpen(false);
              }}
            >
              {t("clearAll")}
            </Button>
            <Button
              onClick={() => {
                commitFilters(draftMobile);
                setMobileSheetOpen(false);
              }}
            >
              Apply Filters
            </Button>
          </div>
        </div>
      ) : null}
    </div>
  );
}
