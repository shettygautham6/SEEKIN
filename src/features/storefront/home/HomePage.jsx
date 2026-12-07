import { ArrowUpRight } from "lucide-react";
import { Link } from "react-router-dom";
import { useQuery } from "@tanstack/react-query";
import { ErrorState } from "../../../components/ui/Primitives.jsx";
import { CatalogueImage } from "../../../components/storefront/CatalogueImage.jsx";
import { ProductCard } from "../../../components/storefront/ProductCard.jsx";
import { fetchHomePayload } from "../../../services/storefrontApi.js";
import { getPublicMediaUrl } from "../../../services/adminApi.js";
import { useLocale } from "../../../lib/i18n.js";
import { FeaturedProduct } from "./FeaturedProduct.jsx";

const browseLinks = [
  ["Sneakers", "/collections/sneakers"],
  ["Men", "/departments/men"],
  ["Women", "/departments/women"],
  ["Unisex", "/departments/unisex"],
];

export function HomePage() {
  const { t } = useLocale();
  const home = useQuery({ queryKey: ["storefront-home"], queryFn: fetchHomePayload });
  const data = home.data || {};
  const newArrivals = (data.new_arrivals || []).filter((item) => item.product_type_slug === "sneakers");
  const ranked = (data.bestsellers || []).filter((item) => item.product_type_slug === "sneakers");
  const bestsellers = ranked.filter((item) => !newArrivals.slice(0, 4).some((arrival) => arrival.id === item.id));
  const featured = [...new Map([...ranked, ...newArrivals].map((item) => [item.id, item])).values()]
    .filter((item) => item.id && item.slug)
    .sort((a, b) =>
      Number(Boolean(a.is_demo_data || a.image_path?.startsWith("/demo-assets/"))) - Number(Boolean(b.is_demo_data || b.image_path?.startsWith("/demo-assets/")))
      || Number(Boolean(b.image_path)) - Number(Boolean(a.image_path))
      || Number(b.product_type_slug === "sneakers") - Number(a.product_type_slug === "sneakers"))
    .slice(0, 5);
  const campaign = (data.banners || []).find((banner) => banner.image_path && /^\/(?:collections\/sneakers|shop)(?:[?#]|$)/.test(banner.target_url || ""));
  const sectionClass = "mx-auto w-full max-w-[1440px] px-4 md:px-8 lg:px-12";

  return (
    <div className="space-y-10 pb-12 md:space-y-14">
      <FeaturedProduct products={featured} shipping={data.shipping_summary} />
      <section id="shop-home" className={`${sectionClass} scroll-mt-28 space-y-4`}>
        <h2 className="font-display text-4xl font-bold uppercase">Shop SNEAKIN</h2>
        <div className="grid gap-3 sm:grid-cols-3">
          {browseLinks.map(([label, path]) => (
            <Link key={path} to={path} className="flex min-h-20 items-center justify-between rounded-xl border border-[var(--subtle-border)] bg-[var(--soft-surface)] p-4 font-display text-2xl font-bold uppercase hover:border-[var(--ink)]">
              {label}<ArrowUpRight size={20} aria-hidden="true" />
            </Link>
          ))}
        </div>
        {home.isError && <ErrorState message="Featured products are temporarily unavailable." onRetry={home.refetch} />}
        {home.isLoading && <p role="status" className="text-sm text-[var(--muted-text)]">Loading the collection…</p>}
      </section>
      {[[t("newArrivals"), newArrivals, "/shop?sort=newest"], [t("bestsellers"), bestsellers, "/shop?sort=popular"]]
        .filter(([, items]) => items.length > 0).map(([title, items, path]) => (
          <section className={`${sectionClass} space-y-4`} key={path}>
            <div className="flex flex-wrap items-center justify-between gap-2">
              <h2 className="font-display text-4xl font-bold uppercase">{title}</h2>
              <Link to={path} className="flex min-h-11 items-center text-sm font-semibold underline">{t("viewAll")}</Link>
            </div>
            <div className="grid grid-cols-2 gap-3 md:grid-cols-4 md:gap-5">
              {items.slice(0, 4).map((product) => <ProductCard key={product.id} product={product} />)}
            </div>
          </section>
        ))}
      {campaign && <section className={sectionClass}>
        <Link to={campaign.target_url} className="grid overflow-hidden rounded-xl border border-[var(--subtle-border)] bg-[var(--soft-surface)] md:grid-cols-2">
          <CatalogueImage src={getPublicMediaUrl(campaign.image_path)} alt={campaign.alt_text || ""} className="aspect-[2/1] w-full object-contain" />
          <div className="grid content-center gap-2 p-6">
            <h2 className="font-display text-4xl font-bold uppercase">{campaign.title}</h2>
            {campaign.subtitle && <p>{campaign.subtitle}</p>}
            <span className="underline">Explore collection</span>
          </div>
        </Link>
      </section>}
      <section className={`${sectionClass} space-y-4`}>
        {(data.brands || []).some((brand) => Number(brand.product_count) > 0) && <>
          <h2 className="font-display text-3xl font-bold uppercase">{t("shopByBrand")}</h2>
          <div className="flex flex-wrap gap-2">
            {data.brands.filter((brand) => Number(brand.product_count) > 0).map((brand) => (
              <Link key={brand.id} to={`/brands/${brand.slug}`} className="flex min-h-11 items-center rounded-lg border border-[var(--subtle-border)] px-4 hover:border-[var(--ink)]">{brand.name}</Link>
            ))}
          </div>
        </>}
        <div className="flex flex-wrap gap-x-6">
          <Link to="/sneaker-guide" className="flex min-h-11 items-center font-semibold underline">Sneaker reference guide</Link>
          <Link to="/help" className="flex min-h-11 items-center font-semibold underline">Customer support</Link>
          {data.active_promos?.length > 0 && <Link to="/offers" className="flex min-h-11 items-center font-semibold underline">Current offers</Link>}
        </div>
      </section>
    </div>
  );
}
