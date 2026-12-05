import { ArrowRight, ShieldCheck, Sparkles, Tag, Truck } from "lucide-react";
import { Link } from "react-router-dom";
import { useQuery } from "@tanstack/react-query";
import { Badge, ErrorState } from "../../../components/ui/Primitives.jsx";
import { ProductCard } from "../../../components/storefront/ProductCard.jsx";
import { fetchHomePayload } from "../../../services/storefrontApi.js";
import { resolveProductImage } from "../../../lib/storefrontHelpers.js";
import { useLocale } from "../../../lib/i18n.js";

export function HomePage() {
  const { t } = useLocale();

  const homeQuery = useQuery({
    queryKey: ["storefront-home"],
    queryFn: fetchHomePayload,
  });

  if (homeQuery.isLoading) {
    return (
      <div className="mx-auto max-w-[1440px] px-4 md:px-8 lg:px-12 py-12 space-y-12">
        <div className="h-[420px] rounded-3xl bg-[var(--soft-surface)] animate-pulse" />
        <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
          {Array.from({ length: 4 }).map((_, i) => (
            <div key={i} className="aspect-[4/5] rounded-2xl bg-[var(--soft-surface)] animate-pulse" />
          ))}
        </div>
      </div>
    );
  }

  if (homeQuery.isError) {
    return (
      <div className="mx-auto max-w-2xl px-4 py-16">
        <ErrorState message={homeQuery.error.message} onRetry={homeQuery.refetch} />
      </div>
    );
  }

  const data = homeQuery.data || {};
  const banners = data.banners || [];
  const heroBanner = banners[0] || null;
  const heroProduct = data.new_arrivals?.[0] || null;
  const newArrivals = data.new_arrivals || [];
  const bestsellers = data.bestsellers || [];
  const departments = data.departments || [];
  const brands = (data.brands || []).filter((b) => Number(b.product_count) > 0);
  const promos = data.active_promos || [];
  const stories = data.content_sections || [];

  return (
    <div className="space-y-16 md:space-y-24 pb-12">
      {/* Hero Section (45/55 split on desktop, no autoplay) */}
      <section className="bg-[var(--canvas)] py-6 md:py-10 px-4 md:px-8 lg:px-12">
        <div className="mx-auto max-w-[1440px] rounded-[20px] bg-[var(--surface)] shadow-[var(--shadow-elevated)] overflow-hidden grid grid-cols-1 lg:grid-cols-12 items-center">
          <div className="lg:col-span-5 p-6 sm:p-10 lg:p-12 space-y-5">
            <Badge tone="accent">SEEKIN KINETIC DROP</Badge>
            <h1 className="font-display text-5xl sm:text-6xl lg:text-7xl font-bold uppercase leading-[0.98] tracking-tight text-[var(--ink)]">
              {heroBanner?.title || "BEST OR NOTHING."}
            </h1>
            <p className="text-base text-[var(--muted-text)] max-w-md leading-relaxed">
              {heroBanner?.subtitle ||
                "Precision-engineered footwear, heavyweight streetwear, and everyday athletic essentials verified for INR checkout."}
            </p>
            <div className="flex flex-wrap gap-3 pt-2">
              <Link
                to={heroBanner?.target_url || "/shop"}
                className="inline-flex min-h-[52px] items-center justify-center gap-2 rounded-lg bg-[var(--ink)] px-6 text-sm font-semibold uppercase tracking-[0.06em] text-[var(--ink-inverse)] hover:opacity-90"
              >
                {t("shop")} <ArrowRight className="h-4 w-4" aria-hidden="true" />
              </Link>
              <Link
                to="/track-order"
                className="inline-flex min-h-[52px] items-center justify-center rounded-lg border border-[var(--control-border)] bg-[var(--surface)] px-5 text-sm font-semibold text-[var(--ink)] hover:bg-[var(--soft-surface)]"
              >
                {t("trackOrder")}
              </Link>
            </div>
          </div>

          <div className="lg:col-span-7 relative bg-[var(--soft-surface)] p-6 md:p-10 flex items-center justify-center min-h-[300px] lg:min-h-[440px]">
            <div className="absolute right-10 top-8 h-56 w-56 rounded-full bg-[var(--lavender)]/50 blur-sm pointer-events-none" />
            <img
              src={
                heroBanner?.image_path ||
                resolveProductImage(heroProduct?.image_path, heroProduct?.product_type_slug)
              }
              alt={heroBanner?.alt_text || heroProduct?.title || "SEEKIN Flagship Drop"}
              className="relative z-10 max-h-[360px] w-full object-contain drop-shadow-[var(--shadow-product)]"
            />
          </div>
        </div>
      </section>

      {/* Secondary Active Campaign Banners */}
      {banners.length > 1 ? (
        <section className="mx-auto max-w-[1440px] px-4 md:px-8 lg:px-12 space-y-5">
          <div className="flex items-baseline justify-between">
            <h2 className="font-display text-3xl md:text-4xl font-bold uppercase">Collections</h2>
            <Link to="/shop" className="text-sm font-semibold underline">{t("viewAll")}</Link>
          </div>
          <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-5">
            {banners.slice(1, 4).map((b) => (
              <Link
                key={b.id}
                to={b.target_url || "/shop"}
                className="group relative overflow-hidden rounded-2xl border border-[var(--subtle-border)] bg-[var(--soft-surface)] p-5 flex flex-col justify-between gap-4 hover:shadow-[var(--shadow-card)]"
              >
                <img
                  src={b.image_path}
                  alt={b.alt_text}
                  loading="lazy"
                  className="aspect-[5/2] w-full rounded-xl object-contain transition-transform duration-200 group-hover:scale-[1.02]"
                />
                <div>
                  <h3 className="text-lg font-bold text-[var(--ink)]">{b.title}</h3>
                  {b.subtitle ? <p className="text-sm text-[var(--muted-text)]">{b.subtitle}</p> : null}
                </div>
              </Link>
            ))}
          </div>
        </section>
      ) : null}

      {/* Departments Strip */}
      {departments.length > 0 ? (
        <section className="mx-auto max-w-[1440px] px-4 md:px-8 lg:px-12 space-y-5">
          <h2 className="font-display text-3xl md:text-4xl font-bold uppercase">{t("shopByDept")}</h2>
          <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
            {departments.slice(0, 4).map((d) => (
              <Link
                key={d.department}
                to={`/departments/${d.department}`}
                className="rounded-2xl border border-[var(--subtle-border)] bg-[var(--soft-surface)] p-5 hover:border-[var(--ink)] transition-colors"
              >
                <p className="font-display text-2xl font-bold uppercase">{d.department}</p>
                <p className="mt-1 text-xs text-[var(--muted-text)] tabular-nums">{d.count} published styles</p>
              </Link>
            ))}
          </div>
        </section>
      ) : null}

      {/* New Arrivals Grid */}
      {newArrivals.length > 0 ? (
        <section className="mx-auto max-w-[1440px] px-4 md:px-8 lg:px-12 space-y-5">
          <div className="flex items-baseline justify-between">
            <h2 className="font-display text-3xl md:text-4xl font-bold uppercase">{t("newArrivals")}</h2>
            <Link to="/shop?sort=newest" className="text-sm font-semibold underline">{t("viewAll")}</Link>
          </div>
          <div className="grid grid-cols-2 md:grid-cols-3 lg:grid-cols-4 gap-4 md:gap-6">
            {newArrivals.map((p) => (
              <ProductCard key={p.id} product={p} />
            ))}
          </div>
        </section>
      ) : null}

      {/* Genuine Bestsellers Grid (Hidden cleanly if no sales aggregate) */}
      {bestsellers.length > 0 ? (
        <section className="mx-auto max-w-[1440px] px-4 md:px-8 lg:px-12 space-y-5">
          <div className="flex items-baseline justify-between">
            <h2 className="font-display text-3xl md:text-4xl font-bold uppercase">{t("bestsellers")}</h2>
            <Link to="/shop?sort=popular" className="text-sm font-semibold underline">{t("viewAll")}</Link>
          </div>
          <div className="grid grid-cols-2 md:grid-cols-3 lg:grid-cols-4 gap-4 md:gap-6">
            {bestsellers.map((p) => (
              <ProductCard key={p.id} product={p} />
            ))}
          </div>
        </section>
      ) : null}

      {/* Active Offers */}
      {promos.length > 0 ? (
        <section className="mx-auto max-w-[1440px] px-4 md:px-8 lg:px-12">
          <div className="rounded-3xl bg-[var(--ink)] text-[var(--ink-inverse)] p-6 md:p-10 flex flex-col md:flex-row items-start md:items-center justify-between gap-6">
            <div className="space-y-2">
              <div className="inline-flex items-center gap-2 text-xs font-semibold uppercase tracking-[0.08em] text-[var(--energy-pink)]">
                <Tag className="h-4 w-4" aria-hidden="true" /> Active Storefront Offers
              </div>
              <h2 className="font-display text-3xl md:text-4xl font-bold uppercase">{promos[0].name}</h2>
              <p className="text-sm opacity-80">
                View seasonal offers and validate promo eligibility directly at server-verified checkout.
              </p>
            </div>
            <Link
              to="/offers"
              className="inline-flex min-h-[48px] items-center justify-center rounded-lg bg-[var(--surface)] px-6 text-sm font-semibold text-[var(--ink)] hover:opacity-90"
            >
              Explore Offers
            </Link>
          </div>
        </section>
      ) : null}

      {/* Brands Strip */}
      {brands.length > 0 ? (
        <section className="mx-auto max-w-[1440px] px-4 md:px-8 lg:px-12 space-y-5">
          <h2 className="font-display text-3xl md:text-4xl font-bold uppercase">{t("shopByBrand")}</h2>
          <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-5 gap-3">
            {brands.map((b) => (
              <Link
                key={b.id}
                to={`/brands/${b.slug}`}
                className="flex items-center justify-between rounded-xl border border-[var(--subtle-border)] px-4 py-3.5 text-sm font-semibold hover:bg-[var(--soft-surface)]"
              >
                <span>{b.name}</span>
                <span className="text-xs text-[var(--muted-text)] tabular-nums">{b.product_count}</span>
              </Link>
            ))}
          </div>
        </section>
      ) : null}

      {/* Editorial Stories & Trust Commitments */}
      <section className="mx-auto max-w-[1440px] px-4 md:px-8 lg:px-12 space-y-6">
        <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
          <div className="rounded-2xl border border-[var(--subtle-border)] p-5 flex gap-3">
            <Truck className="h-5 w-5 shrink-0 text-[var(--strong-accent)]" aria-hidden="true" />
            <div>
              <h3 className="text-sm font-bold">PIN Code Serviceability</h3>
              <p className="text-xs text-[var(--muted-text)] mt-1">Verify exact delivery estimates & COD support on every product.</p>
            </div>
          </div>
          <div className="rounded-2xl border border-[var(--subtle-border)] p-5 flex gap-3">
            <ShieldCheck className="h-5 w-5 shrink-0 text-[var(--strong-accent)]" aria-hidden="true" />
            <div>
              <h3 className="text-sm font-bold">7-Day Returns & Size Exchange</h3>
              <p className="text-xs text-[var(--muted-text)] mt-1">Policy details managed directly in admin content settings.</p>
            </div>
          </div>
          <div className="rounded-2xl border border-[var(--subtle-border)] p-5 flex gap-3">
            <Sparkles className="h-5 w-5 shrink-0 text-[var(--strong-accent)]" aria-hidden="true" />
            <div>
              <h3 className="text-sm font-bold">Transparent Demo Checkout</h3>
              <p className="text-xs text-[var(--muted-text)] mt-1">Atomic stock reservation, GST breakdown & DEMO invoices.</p>
            </div>
          </div>
        </div>

        {stories.length > 0 ? (
          <div className="grid grid-cols-1 md:grid-cols-2 gap-4 pt-2">
            {stories.slice(0, 4).map((s) => (
              <Link
                key={s.section_key}
                to={`/policies/${s.section_key}`}
                className="rounded-2xl border border-[var(--subtle-border)] bg-[var(--soft-surface)] p-5 hover:border-[var(--ink)]"
              >
                <h3 className="text-base font-bold">{s.title}</h3>
                <p className="mt-1 text-sm text-[var(--muted-text)] line-clamp-2">{s.body}</p>
              </Link>
            ))}
          </div>
        ) : null}
      </section>
    </div>
  );
}
