import { useCallback, useState } from "react";
import { useParams, useSearchParams } from "react-router-dom";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { SlidersHorizontal, X } from "lucide-react";
import { Button, EmptyState, ErrorState, Input, Modal } from "../../../components/ui/Primitives.jsx";
import { ProductCard } from "../../../components/storefront/ProductCard.jsx";
import { browseProducts, fetchProductDetail } from "../../../services/storefrontApi.js";
import { catalogueFacets, filterCatalogue, getCatalogueOptions, matchesProductFacet, needsVariantDetails, rangeFields, readCatalogueFilters } from "../../../lib/catalogueFilters.js";

const pageSize = 16;
const batchSize = 48;
const routes = { department: "department", category: "category", activity: "activity", brand: "brand", collection: "type" };
const sortOptions = [["newest", "Newest"], ["price_asc", "Price: Low to High"], ["price_desc", "Price: High to Low"], ["popular", "Most Ordered"], ["discount", "Highest discount"]];
const toggle = (selected, value) => selected.includes(value) ? selected.filter((item) => item !== value) : [...selected, value];

async function fetchCatalogue(q, signal) {
  const base = { q: q || null, page_size: batchSize, sort: "newest" };
  const first = await browseProducts({ ...base, page: 1 });
  const items = [...(first?.items || [])];
  const totalCount = Number(first?.total ?? first?.total_count ?? 0);
  for (let page = 2; page <= Math.ceil(totalCount / batchSize); page += 1) {
    signal.throwIfAborted();
    const data = await browseProducts({ ...base, page });
    items.push(...(data?.items || []));
  }
  return { items: [...new Map(items.map((item) => [item.id, item])).values()], facets: first?.facets || {} };
}

async function fetchDetails(items, client, signal) {
  const details = new Map();
  for (let index = 0; index < items.length; index += 6) {
    signal.throwIfAborted();
    await Promise.all(items.slice(index, index + 6).map(async (item) => {
      const data = await client.fetchQuery({
        queryKey: ["storefront-pdp", item.slug],
        queryFn: () => fetchProductDetail(item.slug),
        staleTime: 30_000,
      });
      details.set(item.id, data);
    }));
  }
  return details;
}

function FilterControls({ options, filters, locked, onChange }) {
  return (
    <div className="space-y-5">
      {catalogueFacets.map(([key, label]) => {
        const values = new Map(options[key]);
        for (const selected of filters[key]) if (!values.has(selected)) values.set(selected, selected);
        if (key === locked || values.size === 0) return null;
        return <fieldset key={key} className="grid gap-1">
          <legend className="mb-1 text-xs font-bold uppercase tracking-wide">{label}</legend>
          <div className="max-h-40 overflow-auto pr-2 sneakin-scroll-thin">
            {[...values].map(([value, name]) => <label key={value} className="flex min-h-11 items-center gap-2 text-sm">
              <input type="checkbox" checked={filters[key].includes(value)} onChange={() => onChange({ ...filters, [key]: toggle(filters[key], value), page: 1 })} />
              <span className="capitalize">{name}</span>
            </label>)}
          </div>
        </fieldset>;
      })}
      <div className="grid grid-cols-2 gap-2">
        {rangeFields.map(([key, label]) => <Input key={key} label={label} type="number" min="0"
          max={key.includes("Discount") ? 100 : undefined} value={filters[key]}
          onChange={(event) => onChange({ ...filters, [key]: event.target.value, page: 1 })} />)}
      </div>
      <label className="flex min-h-11 items-center gap-2 text-sm">
        <input type="checkbox" checked={filters.in_stock} onChange={(event) => onChange({ ...filters, in_stock: event.target.checked, page: 1 })} />In stock only
      </label>
    </div>
  );
}

export function CatalogueBrowsePage({ routeMode = "shop" }) {
  const { slug } = useParams();
  const [params, setParams] = useSearchParams();
  const [draft, setDraft] = useState(null);
  const closeFilters = useCallback(() => setDraft(null), []);
  const client = useQueryClient();
  const locked = slug && slug !== "all" ? routes[routeMode] : null;
  const filters = readCatalogueFilters(params, locked ? { key: locked, value: slug } : null);
  const catalogue = useQuery({
    queryKey: ["retail-catalogue", filters.q],
    queryFn: ({ signal }) => fetchCatalogue(filters.q, signal),
    staleTime: 30_000,
  });
  const allItems = catalogue.data?.items || [];
  const candidates = allItems.filter((item) => matchesProductFacet(item, filters));
  const detail = useQuery({
    queryKey: ["catalogue-variant-facets", candidates.map((item) => item.id)],
    queryFn: ({ signal }) => fetchDetails(candidates, client, signal),
    enabled: catalogue.isSuccess && candidates.length > 0 && needsVariantDetails(filters),
    staleTime: 30_000,
  });
  const loading = catalogue.isPending || (detail.fetchStatus === "fetching" && detail.isPending);
  const problem = catalogue.error || (needsVariantDetails(filters) && detail.error);
  const options = getCatalogueOptions(allItems, catalogue.data?.facets || {});
  const filtered = filterCatalogue(candidates, detail.data || new Map(), filters);
  const pages = Math.ceil(filtered.length / pageSize);
  const page = Math.min(filters.page, Math.max(1, pages));
  const shown = filtered.slice((page - 1) * pageSize, page * pageSize);
  const chips = [
    ...catalogueFacets.filter(([key]) => key !== locked).flatMap(([key, title]) => filters[key].map((value) => ({
      key, value, label: `${title === "UK size" ? "Size" : title}: ${new Map(options[key]).get(value) || value}`,
    }))),
    ...rangeFields.filter(([key]) => filters[key]).map(([key, label]) => ({ key, label: `${label} ${filters[key]}` })),
    ...(filters.in_stock ? [{ key: "in_stock", label: "In stock" }] : []),
  ];

  function commit(next) {
    const search = new URLSearchParams();
    for (const [key] of catalogueFacets) {
      if (key !== locked) for (const value of next[key]) search.append(key, value);
    }
    for (const [key] of rangeFields) if (next[key]) search.set(key, next[key]);
    if (next.q) search.set("q", next.q);
    if (next.sort !== "newest") search.set("sort", next.sort);
    if (next.in_stock) search.set("in_stock", "1");
    if (next.page > 1) search.set("page", String(next.page));
    setParams(search);
  }

  function clear() {
    setParams(filters.q ? { q: filters.q } : {});
    setDraft(null);
  }

  return (
    <div className="premium-catalogue mx-auto max-w-[1440px] space-y-5 px-4 py-8 md:px-8 lg:px-12">
      <header className="flex flex-wrap items-end justify-between gap-4 brutalist-border-b pb-4">
        <div>
          <h1 className="font-display text-4xl font-black uppercase md:text-5xl">
            {filters.q ? `Search: “${filters.q}”` : locked ? slug.replace(/-/g, " ") : "Shop sneakers"}
          </h1>
          <p role="status" className="mt-1 text-sm text-[var(--muted-text)]">
            {loading ? "Loading products…" : problem ? "Catalogue unavailable" : `${filtered.length} published product(s)`}
          </p>
        </div>
        <div className="flex flex-wrap items-center gap-2">
          <Button className="lg:hidden" variant="secondary" onClick={() => setDraft(filters)}><SlidersHorizontal size={16} aria-hidden="true" /> Filters</Button>
          <select aria-label="Sort products" value={filters.sort}
            className="brutalist-input min-h-11 px-3 py-2 text-xs font-bold uppercase leading-tight"
            onChange={(event) => commit({ ...filters, sort: event.target.value, page: 1 })}>
            {sortOptions.map(([value, label]) => <option key={value} value={value}>{label}</option>)}
          </select>
        </div>
      </header>
      {chips.length > 0 && <div className="flex flex-wrap items-center gap-2">
        {chips.map(({ key, value, label }) => <button key={`${key}:${value || ""}`} type="button"
          aria-label={`Remove ${label}`} className="inline-flex min-h-11 items-center gap-2 border-2 border-[var(--brutalist-border-color)] bg-[var(--soft-surface)] px-3 text-xs font-bold uppercase hover:bg-[#f04485] hover:text-[#161616] cursor-pointer"
          onClick={() => commit({ ...filters, [key]: value ? toggle(filters[key], value) : "", page: 1 })}>
          {label}<X size={14} aria-hidden="true" />
        </button>)}
        <Button variant="ghost" onClick={clear}>Clear all</Button>
      </div>}
      <div className="flex items-start gap-8">
        <aside className="hidden w-64 shrink-0 brutalist-border brutalist-shadow-sm bg-[var(--surface)] p-4 lg:sticky lg:top-28 lg:block lg:max-h-[calc(100vh-8.5rem)] lg:overflow-y-auto sneakin-scroll-thin">
          <FilterControls options={options} filters={filters} locked={locked} onChange={commit} />
        </aside>
        <div className="min-w-0 flex-1 space-y-5">
          {problem ? <ErrorState message={problem.message} onRetry={() => catalogue.error ? catalogue.refetch() : detail.refetch()} /> :
            loading ? <div aria-hidden="true" className="grid grid-cols-2 gap-3 md:grid-cols-3 xl:grid-cols-4">
              {Array.from({ length: 8 }, (_, index) => <div key={index} className="aspect-square animate-pulse brutalist-border bg-[var(--soft-surface)]" />)}
            </div> : shown.length === 0 ? <EmptyState title="No matching sneakers" description="Try another combination of filters." action={<Button onClick={clear}>Clear all</Button>} /> :
              <div className="grid grid-cols-2 gap-3 md:grid-cols-3 xl:grid-cols-4">
                {shown.map((item) => <ProductCard key={item.id} product={item} />)}
              </div>}
          {!problem && !loading && pages > 1 && <div className="flex items-center justify-center gap-3">
            <Button variant="secondary" disabled={page <= 1} onClick={() => commit({ ...filters, page: page - 1 })}>Previous</Button>
            <span>Page {page} of {pages}</span>
            <Button variant="secondary" disabled={page >= pages} onClick={() => commit({ ...filters, page: page + 1 })}>Next</Button>
          </div>}
        </div>
      </div>
      <Modal open={Boolean(draft)} onClose={closeFilters} title="Product filters" footer={draft && (
        <div className="flex flex-wrap justify-end gap-2">
          <Button variant="secondary" onClick={clear}>Clear all</Button>
          <Button onClick={() => { commit(draft); closeFilters(); }}>Apply filters</Button>
        </div>
      )}>
        {draft && <FilterControls options={options} filters={draft} locked={locked} onChange={setDraft} />}
      </Modal>
    </div>
  );
}
