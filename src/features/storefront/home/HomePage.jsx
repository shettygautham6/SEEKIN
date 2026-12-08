import { lazy, Suspense, useEffect, useState } from "react";
import { ArrowUpRight, Compass, Flame, Layers, Sparkles, Tag } from "lucide-react";
import { Link } from "react-router-dom";
import { useQuery } from "@tanstack/react-query";
import { Badge } from "../../../components/ui/Primitives.jsx";
import { ProductCard } from "../../../components/storefront/ProductCard.jsx";
import { browseProducts, fetchHomePayload } from "../../../services/storefrontApi.js";
import { useLocale } from "../../../lib/i18n.js";
import { formatInrFromPaise } from "../../../lib/money.js";
import { FeaturedProduct } from "./FeaturedProduct.jsx";
import { RecentlyViewed } from "../product/RecentlyViewed.jsx";

const Hero3DShowcase = lazy(() =>
  import("../../../components/storefront/Hero3DShowcase.jsx").then((m) => ({
    default: m.Hero3DShowcase,
  }))
);

const browseLinks = [
  ["Sneakers", "/collections/sneakers", "All daily & performance pairs"],
  ["Men", "/departments/men", "Men's footwear rotation"],
  ["Women", "/departments/women", "Women's silhouettes"],
  ["Unisex", "/departments/unisex", "All-gender sizing"],
];

const budgetCollections = [
  {
    title: "Under ₹2,999",
    subtitle: "Essential daily runners & minimalist low-tops",
    tag: "Value Edit",
    to: "/shop?max=2999",
  },
  {
    title: "₹3,000 – ₹5,999",
    subtitle: "Engineered cushioning & breathable knit trainers",
    tag: "Core Rotation",
    to: "/shop?min=3000&max=5999",
  },
  {
    title: "₹6,000+ Flagship",
    subtitle: "Premium multi-layer builds & flagship silhouettes",
    tag: "Signature Tier",
    to: "/shop?min=6000",
  },
];

const defaultLifestyleLinks = [
  { label: "Running & Track", slug: "running", to: "/shop?activity=running", caption: "Distance pace & road cushioning" },
  { label: "Everyday Lifestyle", slug: "casual", to: "/shop?activity=casual", caption: "Clean studio silhouettes" },
  { label: "Training & Gym", slug: "training", to: "/shop?activity=training", caption: "Stable lateral lockdown" },
  { label: "Court & Classics", slug: "court", to: "/shop?category=sneakers", caption: "Crisp suede & gum-sole pairs" },
];

function uniqueProducts(primary = [], secondary = [], excludeIds = new Set(), limit = 4) {
  const seen = new Set(excludeIds);
  const picked = [];
  for (const item of [...primary, ...secondary]) {
    if (!item?.id || !item?.slug || seen.has(item.id)) continue;
    seen.add(item.id);
    picked.push(item);
    if (picked.length >= limit) break;
  }
  return picked;
}

export function HomePage() {
  const { t } = useLocale();
  const [catalogueWaitExpired, setCatalogueWaitExpired] = useState(false);
  const home = useQuery({ queryKey: ["storefront-home"], queryFn: fetchHomePayload, retry: 1 });
  const newestBrowse = useQuery({
    queryKey: ["storefront-home-newest"],
    queryFn: () => browseProducts({ product_type: "sneakers", page_size: 20, sort: "newest" }),
    staleTime: 60_000,
    retry: 1,
  });
  const popularBrowse = useQuery({
    queryKey: ["storefront-home-popular"],
    queryFn: () => browseProducts({ product_type: "sneakers", page_size: 20, sort: "popular" }),
    staleTime: 60_000,
    retry: 1,
  });
  const cataloguePending = home.isPending || newestBrowse.isPending || popularBrowse.isPending;
  const catalogueError = home.error || newestBrowse.error || popularBrowse.error;

  useEffect(() => {
    if (!cataloguePending) return undefined;
    const timeout = window.setTimeout(() => setCatalogueWaitExpired(true), 8000);
    return () => window.clearTimeout(timeout);
  }, [cataloguePending]);

  const data = home.data || {};
  const newestCatalog = newestBrowse.data?.items || [];
  const popularCatalog = popularBrowse.data?.items || [];

  const homeArrivals = (data.new_arrivals || []).filter((item) => item.product_type_slug === "sneakers");
  const homeRanked = (data.bestsellers || []).filter((item) => item.product_type_slug === "sneakers");

  const newArrivals = uniqueProducts(homeArrivals, newestCatalog, new Set(), 4);
  const arrivalIds = new Set(newArrivals.map((item) => item.id));
  const bestsellers = uniqueProducts(homeRanked, popularCatalog, arrivalIds, 4);
  const bestsellerIds = new Set([...arrivalIds, ...bestsellers.map((item) => item.id)]);
  const trending = uniqueProducts(popularCatalog, newestCatalog, bestsellerIds, 4);

  const featured = [...new Map([...homeRanked, ...homeArrivals, ...newestCatalog].map((item) => [item.id, item])).values()]
    .filter((item) => item.id && item.slug)
    .sort((a, b) =>
      Number(Boolean(a.is_demo_data || a.image_path?.startsWith("/demo-assets/"))) - Number(Boolean(b.is_demo_data || b.image_path?.startsWith("/demo-assets/")))
      || Number(Boolean(b.image_path)) - Number(Boolean(a.image_path))
      || Number(b.product_type_slug === "sneakers") - Number(a.product_type_slug === "sneakers"))
    .slice(0, 5);

  const facets = newestBrowse.data?.facets || popularBrowse.data?.facets || {};
  const liveCategories = (facets.categories || []).slice(0, 4).map((cat) => ({
    label: cat.name,
    to: `/shop?category=${encodeURIComponent(cat.slug)}`,
    caption: "Verified category filter",
  }));
  const liveActivities = (facets.activities || []).slice(0, 4).map((act) => ({
    label: act.name,
    to: `/shop?activity=${encodeURIComponent(act.slug)}`,
    caption: "Activity & sport edit",
  }));
  const categoryTiles = liveCategories.length >= 2 ? [...liveCategories, ...liveActivities].slice(0, 8) : defaultLifestyleLinks;

  const activeBrands = (data.brands || []).filter((brand) => Number(brand.product_count) > 0);
  const activePromos = data.active_promos || [];
  const sectionClass = "mx-auto w-full max-w-[1440px] px-4 md:px-8 lg:px-12";
  const retryCatalogue = () => {
    setCatalogueWaitExpired(false);
    return Promise.all([home.refetch(), newestBrowse.refetch(), popularBrowse.refetch()]);
  };

  return (
    <div className="space-y-12 pb-16 md:space-y-16">
      {/* Interactive 3D & Editorial Campaign Hero (Lazy WebGL + Static Artwork Fallback) */}
      <section className={sectionClass} aria-labelledby="campaign-hero-heading">
        <div className="relative overflow-hidden brutalist-border brutalist-shadow bg-[#121215] text-white">
          <picture aria-hidden="true">
            <source media="(min-width: 768px)" srcSet="/promo/hero-campaign-desktop.jpg" />
            <img
              src="/promo/hero-campaign-mobile.jpg"
              alt=""
              className="pointer-events-none absolute inset-0 h-full w-full object-cover object-center opacity-25"
              loading="eager"
              decoding="async"
            />
          </picture>
          <div
            aria-hidden="true"
            className="pointer-events-none absolute inset-0 bg-gradient-to-r from-[#121215]/95 via-[#121215]/85 to-[#121215]/70"
          />
          <div className="relative z-10 grid grid-cols-1 items-center gap-6 p-6 md:p-10 lg:grid-cols-12 lg:gap-8">
            <div className="lg:col-span-6 space-y-4 sneakin-fade-in">
              <span className="inline-flex items-center gap-1.5 border-2 border-white bg-[#161616] px-3 py-1 text-[11px] font-bold uppercase tracking-[0.08em] text-[#efaa21]">
                <Sparkles className="h-3.5 w-3.5 text-[#f04485]" aria-hidden="true" />
                SEEKIN™ // BEST OR NOTHING // LAB_01
              </span>
              <h1 id="campaign-hero-heading" className="font-display text-4xl font-black uppercase leading-[0.92] tracking-tight md:text-6xl">
                Built for pace. Styled for the street.
              </h1>
              <p className="text-xs leading-relaxed text-zinc-200 md:text-sm uppercase tracking-[0.03em]">
                High-performance footwear architecture for extreme urban durability — multi-brand silhouettes inspected in real-time 3D.
              </p>
              <div className="flex flex-wrap gap-3 pt-1">
                <Link
                  to="/shop?sort=newest"
                  className="inline-flex min-h-[48px] items-center gap-2 brutalist-border border-white bg-white px-5 text-xs font-bold uppercase tracking-[0.08em] text-[#161616] transition-all hover:bg-[#f04485] hover:border-[#f04485] hover:-translate-x-[1px] hover:-translate-y-[1px]"
                >
                  Shop Now <ArrowUpRight className="h-4 w-4" aria-hidden="true" />
                </Link>
                <Link
                  to="/shop"
                  className="inline-flex min-h-[48px] items-center gap-2 brutalist-border border-white bg-[#161616] px-5 text-xs font-bold uppercase tracking-[0.08em] text-white transition-all hover:bg-[#1eb2f8] hover:text-[#161616] hover:border-[#1eb2f8]"
                >
                  Explore Collection
                </Link>
                <Link
                  to="/product/seekin-3d-studio-demo"
                  className="inline-flex min-h-[48px] items-center gap-2 border-2 border-[#efaa21] bg-[#161616] px-4 text-xs font-bold uppercase tracking-[0.06em] text-[#efaa21] transition-colors hover:bg-[#efaa21] hover:text-[#161616]"
                >
                  Inspect 3D Lab
                </Link>
              </div>
            </div>
            <div className="lg:col-span-6">
              <Suspense
                fallback={
                  <div className="h-[340px] md:h-[420px] brutalist-border border-white/30 bg-[#1a1a1d] flex items-center justify-center">
                    <img
                      src="/product-media/products/seekin-3d-studio-demo/street/gallery/02-three-quarter.webp"
                      alt="SEEKIN Studio Runner 3D Lab preview"
                      className="max-h-72 object-contain"
                    />
                  </div>
                }
              >
                <Hero3DShowcase />
              </Suspense>
            </div>
          </div>
        </div>
      </section>

      {/* SEEKIN Brutalist Utility Manifesto & 3-Column Technical Specs */}
      <section className={sectionClass} aria-label="SEEKIN architecture manifesto">
        <div className="brutalist-border brutalist-shadow bg-[var(--surface)]">
          <div className="brutalist-border-b bg-[var(--ink)] text-[var(--ink-inverse)] px-5 py-2.5 flex flex-wrap items-center justify-between gap-2">
            <span className="text-xs font-bold uppercase tracking-[0.1em]">
              MANIFESTO // FOOTWEAR ARCHITECTURE
            </span>
            <span className="text-[11px] font-bold uppercase tracking-[0.08em] text-[#efaa21]">
              SINGLE-RETAILER VERIFIED CATALOGUE
            </span>
          </div>
          <div className="grid grid-cols-1 md:grid-cols-3 divide-y-[3px] md:divide-y-0 md:divide-x-[3px] divide-[var(--brutalist-border-color)]">
            <div className="p-4 md:p-5 space-y-1.5">
              <span className="inline-block bg-[#f04485] px-2 py-0.5 text-[11px] font-bold uppercase text-[#161616]">
                01 // CHASSIS_DURABILITY
              </span>
              <h2 className="font-display text-lg font-black uppercase">Urban Spec Uppers</h2>
              <p className="text-xs text-[var(--muted-text)]">
                Reinforced mesh, suede overlays, and high-abrasion heel counters curated across Nike, Adidas, Puma, New Balance, and ASICS.
              </p>
            </div>
            <div className="p-4 md:p-5 space-y-1.5">
              <span className="inline-block bg-[#1eb2f8] px-2 py-0.5 text-[11px] font-bold uppercase text-[#161616]">
                02 // TRACTION_GEOMETRY
              </span>
              <h2 className="font-display text-lg font-black uppercase">Verified Multi-Surface</h2>
              <p className="text-xs text-[var(--muted-text)]">
                Every size, colorway SKU, and dispatch window is backed by live single-retailer warehouse inventory.
              </p>
            </div>
            <div className="p-4 md:p-5 space-y-1.5">
              <span className="inline-block bg-[#efaa21] px-2 py-0.5 text-[11px] font-bold uppercase text-[#161616]">
                03 // TELEMETRY_3D_LAB
              </span>
              <h2 className="font-display text-lg font-black uppercase">Inspect Before Dispatch</h2>
              <p className="text-xs text-[var(--muted-text)]">
                Multi-angle 2D gallery, photographic 360° spin sequences, and true WebGL 3D inspection on supported drops.
              </p>
            </div>
          </div>
        </div>
      </section>

      {featured.length > 0 && <FeaturedProduct products={featured} shipping={data.shipping_summary} />}

      {/* Shop SNEAKIN — Balanced 4-Column Row */}
      <section id="shop-home" className={`${sectionClass} scroll-mt-28 space-y-4`}>
        <div className="flex flex-wrap items-end justify-between gap-2">
          <div>
            <p className="text-xs font-semibold uppercase tracking-[0.08em] text-[var(--strong-accent)]">Curated Departments</p>
            <h2 className="font-display text-2xl sm:text-3xl md:text-4xl font-black uppercase">Shop SNEAKIN</h2>
          </div>
          <Link to="/shop" className="flex min-h-11 items-center text-sm font-semibold underline hover:text-[var(--strong-accent)]">
            Browse all sneakers
          </Link>
        </div>

        <div className="grid grid-cols-2 gap-3 lg:grid-cols-4 md:gap-5">
          {browseLinks.map(([label, path, desc]) => (
            <Link
              key={path}
              to={path}
              className="group flex min-h-24 flex-col justify-between brutalist-border brutalist-shadow-sm bg-[var(--soft-surface)] p-5 transition-all hover:bg-[#1eb2f8] hover:text-[#161616] hover:-translate-x-[1px] hover:-translate-y-[1px]"
            >
              <div className="flex items-center justify-between gap-2">
                <span className="font-display text-2xl md:text-3xl font-black uppercase">{label}</span>
                <ArrowUpRight size={20} className="transition-transform group-hover:translate-x-0.5 group-hover:-translate-y-0.5" aria-hidden="true" />
              </div>
              <span className="mt-2 text-xs text-[var(--muted-text)] group-hover:text-[#161616]">{desc}</span>
            </Link>
          ))}
        </div>

        {catalogueError ? (
          <div role="alert" className="flex flex-wrap items-center justify-between gap-4 brutalist-border border-[var(--error)] bg-[var(--error)]/5 p-5">
            <div>
              <p className="text-sm font-semibold text-[var(--error)]">Featured collections unavailable</p>
              <p className="mt-1 text-sm text-[var(--ink)]">We could not load product collections right now. You can retry or browse the full catalogue.</p>
            </div>
            <div className="flex flex-wrap items-center gap-3">
              <button type="button" className="brutalist-btn min-h-11 bg-[var(--surface)] px-4 text-sm" onClick={retryCatalogue}>Try again</button>
              <Link to="/shop" className="brutalist-btn min-h-11 inline-flex items-center bg-[var(--ink)] px-4 text-sm text-[var(--ink-inverse)]">Browse all sneakers</Link>
            </div>
          </div>
        ) : cataloguePending && catalogueWaitExpired ? (
          <div role="status" className="flex flex-wrap items-center justify-between gap-3 brutalist-border bg-[var(--soft-surface)] p-5">
            <p className="text-sm text-[var(--muted-text)]">Product collections are taking longer than expected to load.</p>
            <div className="flex items-center gap-4">
              <button type="button" className="min-h-11 font-semibold underline" onClick={retryCatalogue}>Try again</button>
              <Link to="/shop" className="min-h-11 inline-flex items-center font-semibold underline">Browse all sneakers</Link>
            </div>
          </div>
        ) : cataloguePending ? (
          <div aria-label="Loading storefront collections" role="status" className="grid grid-cols-2 gap-3 md:grid-cols-4 md:gap-5">
            {Array.from({ length: 4 }, (_, idx) => (
              <div key={idx} className="aspect-square animate-pulse brutalist-border bg-[var(--soft-surface)]" />
            ))}
          </div>
        ) : null}
      </section>

      {/* New Arrivals */}
      {newArrivals.length > 0 && (
        <section className={`${sectionClass} space-y-4`}>
          <div className="flex flex-wrap items-center justify-between gap-2">
            <div>
              <p className="text-xs font-semibold uppercase tracking-[0.08em] text-[var(--strong-accent)]">Fresh Drops</p>
              <h2 className="font-display text-2xl sm:text-3xl md:text-4xl font-black uppercase">{t("newArrivals")}</h2>
            </div>
            <Link to="/shop?sort=newest" className="flex min-h-11 items-center text-sm font-semibold underline hover:text-[var(--strong-accent)]">
              {t("viewAll")}
            </Link>
          </div>
          <div className="grid grid-cols-2 gap-3 md:grid-cols-4 md:gap-5">
            {newArrivals.map((product) => (
              <ProductCard key={product.id} product={product} />
            ))}
          </div>
        </section>
      )}

      {/* Dual Editorial Campaign Banners (Photorealistic Generic Lifestyle & Studio) */}
      <section className={sectionClass} aria-label="Promotional collections">
        <div className="grid grid-cols-1 gap-5 md:grid-cols-2">
          <Link
            to="/shop?activity=running"
            className="group relative overflow-hidden brutalist-border brutalist-shadow bg-[#161616] text-white"
          >
            <img
              src="/promo/promo-running-track.jpg"
              alt="Unbranded performance running footwear on dark concrete steps"
              className="aspect-[16/10] w-full object-cover grayscale-[20%] transition-all duration-300 group-hover:grayscale-0 group-hover:scale-[1.03]"
              loading="lazy"
            />
            <div aria-hidden="true" className="absolute inset-0 bg-gradient-to-t from-black/85 via-black/35 to-transparent" />
            <div className="absolute inset-x-0 bottom-0 p-6 space-y-1.5">
              <span className="inline-block bg-[#1eb2f8] px-2 py-0.5 text-[11px] font-bold uppercase tracking-[0.08em] text-[#161616]">Performance & Track</span>
              <h2 className="font-display text-3xl font-black uppercase">Distance Runners</h2>
              <p className="text-xs text-zinc-200 max-w-sm">Lightweight mesh uppers and responsive foam geometry built for road mileage.</p>
              <span className="inline-flex items-center gap-1 pt-1 text-xs font-bold uppercase underline">
                Shop Running Collection <ArrowUpRight className="h-3.5 w-3.5" aria-hidden="true" />
              </span>
            </div>
          </Link>

          <Link
            to="/shop?sort=discount"
            className="group relative overflow-hidden brutalist-border brutalist-shadow bg-[#23201c] text-white"
          >
            <img
              src="/promo/promo-court-cream.jpg"
              alt="Neutral cream leather and gum-sole court sneakers on stone blocks"
              className="aspect-[16/10] w-full object-cover grayscale-[20%] transition-all duration-300 group-hover:grayscale-0 group-hover:scale-[1.03]"
              loading="lazy"
            />
            <div aria-hidden="true" className="absolute inset-0 bg-gradient-to-r from-[#161616]/85 via-[#161616]/45 to-transparent" />
            <div className="absolute inset-y-0 left-0 flex flex-col justify-end p-6 space-y-1.5 max-w-sm">
              <span className="inline-block w-fit bg-[#f04485] px-2 py-0.5 text-[11px] font-bold uppercase tracking-[0.08em] text-[#161616]">Studio Edit</span>
              <h2 className="font-display text-3xl font-black uppercase">Minimalist Court</h2>
              <p className="text-xs text-zinc-200">Tonal leather, suede overlays, and everyday neutral staples.</p>
              <span className="inline-flex items-center gap-1 pt-1 text-xs font-bold uppercase underline">
                Explore Curated Deals <ArrowUpRight className="h-3.5 w-3.5" aria-hidden="true" />
              </span>
            </div>
          </Link>
        </div>
      </section>

      {/* Bestsellers */}
      {bestsellers.length > 0 && (
        <section className={`${sectionClass} space-y-4`}>
          <div className="flex flex-wrap items-center justify-between gap-2">
            <div>
              <p className="text-xs font-semibold uppercase tracking-[0.08em] text-[var(--strong-accent)]">Most Ordered</p>
              <h2 className="font-display text-2xl sm:text-3xl md:text-4xl font-black uppercase">{t("bestsellers")}</h2>
            </div>
            <Link to="/shop?sort=popular" className="flex min-h-11 items-center text-sm font-semibold underline hover:text-[var(--strong-accent)]">
              {t("viewAll")}
            </Link>
          </div>
          <div className="grid grid-cols-2 gap-3 md:grid-cols-4 md:gap-5">
            {bestsellers.map((product) => (
              <ProductCard key={product.id} product={product} />
            ))}
          </div>
        </section>
      )}

      {/* Trending Sneakers */}
      {trending.length > 0 && (
        <section className={`${sectionClass} space-y-4`}>
          <div className="flex flex-wrap items-center justify-between gap-2">
            <div className="flex items-center gap-2 min-w-0">
              <Flame className="h-6 w-6 shrink-0 text-[var(--strong-accent)]" aria-hidden="true" />
              <h2 className="font-display text-2xl sm:text-3xl md:text-4xl font-black uppercase">Trending Sneakers</h2>
            </div>
            <Link to="/shop?sort=popular" className="flex min-h-11 items-center text-sm font-semibold underline hover:text-[var(--strong-accent)]">
              Explore trending
            </Link>
          </div>
          <div className="grid grid-cols-2 gap-3 md:grid-cols-4 md:gap-5">
            {trending.map((product) => (
              <ProductCard key={product.id} product={product} />
            ))}
          </div>
        </section>
      )}

      {/* Shop by Category & Lifestyle / Sports Categories */}
      <section className={`${sectionClass} space-y-4`} aria-labelledby="categories-heading">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <div className="flex items-center gap-2 min-w-0">
            <Compass className="h-6 w-6 shrink-0 text-[var(--strong-accent)]" aria-hidden="true" />
            <h2 id="categories-heading" className="font-display text-2xl sm:text-3xl md:text-4xl font-black uppercase">Shop by Category & Lifestyle</h2>
          </div>
          <Link to="/shop" className="flex min-h-11 items-center text-sm font-semibold underline">Full catalogue</Link>
        </div>
        <div className="grid grid-cols-2 gap-3 md:grid-cols-4 md:gap-4">
          {categoryTiles.map((tile) => (
            <Link
              key={tile.to}
              to={tile.to}
              className="group flex flex-col justify-between brutalist-border brutalist-shadow-sm bg-[var(--soft-surface)] p-4 transition-all hover:bg-[#efaa21] hover:text-[#161616]"
            >
              <div className="flex items-center justify-between gap-2">
                <span className="text-sm font-bold uppercase text-[var(--ink)] group-hover:text-[#161616]">{tile.label}</span>
                <ArrowUpRight className="h-4 w-4 text-[var(--muted-text)] group-hover:text-[#161616]" aria-hidden="true" />
              </div>
              <span className="mt-2 text-xs text-[var(--muted-text)] group-hover:text-[#161616]">{tile.caption}</span>
            </Link>
          ))}
        </div>
      </section>

      {/* Budget-Based Collections & Featured Collections */}
      <section className={`${sectionClass} space-y-4`} aria-labelledby="budget-heading">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <div className="flex items-center gap-2 min-w-0">
            <Layers className="h-6 w-6 shrink-0 text-[var(--strong-accent)]" aria-hidden="true" />
            <h2 id="budget-heading" className="font-display text-2xl sm:text-3xl md:text-4xl font-black uppercase">Featured & Budget Collections</h2>
          </div>
          <Link to="/compare" className="flex min-h-11 items-center text-sm font-semibold underline">Compare up to 3 pairs</Link>
        </div>
        <div className="grid grid-cols-1 gap-4 md:grid-cols-3">
          {budgetCollections.map((col) => (
            <Link
              key={col.to}
              to={col.to}
              className="group flex flex-col justify-between brutalist-border brutalist-shadow bg-[var(--surface)] p-6 transition-all hover:-translate-x-[1px] hover:-translate-y-[1px] hover:border-[var(--strong-accent)]"
            >
              <div className="space-y-2">
                <Badge tone="neutral">{col.tag}</Badge>
                <h3 className="font-display text-3xl font-black uppercase">{col.title}</h3>
                <p className="text-sm text-[var(--muted-text)]">{col.subtitle}</p>
              </div>
              <span className="mt-4 inline-flex items-center gap-1.5 text-sm font-bold uppercase text-[var(--strong-accent)] group-hover:underline">
                Shop price tier <ArrowUpRight className="h-4 w-4" aria-hidden="true" />
              </span>
            </Link>
          ))}
        </div>
      </section>

      {/* Seasonal Offers */}
      <section className={sectionClass} aria-labelledby="seasonal-offers-heading">
        <div className="brutalist-border brutalist-shadow bg-[var(--soft-surface)] p-6 md:p-8 flex flex-col gap-5 lg:flex-row lg:items-center lg:justify-between">
          <div className="space-y-2 max-w-2xl">
            <span className="inline-flex items-center gap-1.5 text-xs font-semibold uppercase tracking-[0.08em] text-[var(--strong-accent)]">
              <Tag className="h-4 w-4" aria-hidden="true" /> Seasonal Offers & Markdowns
            </span>
            <h2 id="seasonal-offers-heading" className="font-display text-3xl md:text-4xl font-black uppercase">
              {activePromos.length > 0 ? `${activePromos[0].name} & Active Drops` : "Curated Offers & Verified Drops"}
            </h2>
            <p className="text-sm text-[var(--muted-text)]">
              {activePromos.length > 0
                ? activePromos
                    .slice(0, 2)
                    .map((p) =>
                      `${p.name}: ${
                        p.discount_type === "percentage"
                          ? `${(Number(p.discount_value || 0) / 100).toFixed(0)}% OFF`
                          : `${formatInrFromPaise(p.discount_value)} OFF`
                      }`
                    )
                    .join(" • ")
                : "Browse discounted footwear silhouettes and public seasonal offers verified at checkout."}
            </p>
          </div>
          <div className="flex flex-wrap gap-3 shrink-0">
            <Link
              to="/offers"
              className="brutalist-btn inline-flex min-h-[44px] items-center gap-2 bg-[var(--ink)] px-5 text-xs text-[var(--ink-inverse)] hover:bg-[#f04485] hover:text-[#161616]"
            >
              View All Offers <ArrowUpRight className="h-4 w-4" aria-hidden="true" />
            </Link>
            <Link
              to="/shop?minDiscount=5"
              className="brutalist-btn inline-flex min-h-[44px] items-center gap-2 bg-[var(--surface)] px-5 text-xs text-[var(--ink)] hover:bg-[#1eb2f8] hover:text-[#161616]"
            >
              Shop Discounted Pairs
            </Link>
          </div>
        </div>
      </section>

      {/* Shop by Brand */}
      <section className={`${sectionClass} space-y-4`}>
        {activeBrands.length > 0 && (
          <>
            <div className="flex flex-wrap items-center justify-between gap-2">
              <h2 className="font-display text-3xl font-black uppercase">{t("shopByBrand")}</h2>
              <Link to="/sneaker-guide" className="text-sm font-semibold underline hover:text-[var(--strong-accent)]">
                Manufacturer sneaker guide
              </Link>
            </div>
            <div className="grid grid-cols-2 gap-3 sm:grid-cols-3 lg:grid-cols-5">
              {activeBrands.map((brand) => (
                <Link
                  key={brand.id}
                  to={`/brands/${brand.slug}`}
                  className="flex min-h-14 items-center justify-between brutalist-border brutalist-shadow-sm bg-[var(--surface)] px-4 py-3 text-sm font-bold uppercase hover:bg-[#f04485] hover:text-[#161616] transition-colors"
                >
                  <span>{brand.name}</span>
                  <span className="text-xs font-normal tabular-nums">{brand.product_count} styles</span>
                </Link>
              ))}
            </div>
          </>
        )}

        {/* Recently Viewed Products (Populated from Customer Browser History) */}
        <div className="pt-4">
          <RecentlyViewed />
        </div>

        <div className="flex flex-wrap gap-x-6 pt-2 border-t border-[var(--subtle-border)]">
          <Link to="/sneaker-guide" className="flex min-h-11 items-center text-sm font-semibold underline">Sneaker reference guide</Link>
          <Link to="/help" className="flex min-h-11 items-center text-sm font-semibold underline">Customer support</Link>
          <Link to="/track-order" className="flex min-h-11 items-center text-sm font-semibold underline">Track guest order</Link>
          <Link to="/offers" className="flex min-h-11 items-center text-sm font-semibold underline">Current offers</Link>
        </div>
      </section>
    </div>
  );
}
