import { GitCompareArrows, Heart, Star } from "lucide-react";
import { Link } from "react-router-dom";
import { Badge } from "../ui/Primitives.jsx";
import { formatInrFromPaise } from "../../lib/money.js";
import { getPublicMediaUrl } from "../../services/adminApi.js";
import { resolveCardMediaPaths } from "../../lib/localProductMedia.js";
import { CatalogueImage } from "./CatalogueImage.jsx";
import { useCustomer } from "../../app/CustomerContext.jsx";

export function ProductCard({ product, wholesale = false }) {
  const { isWishlisted, toggleWishlist, isCompared, toggleCompare } = useCustomer();
  const saved = isWishlisted(product.id);
  const compared = isCompared ? isCompared(product.id) : false;
  const productUrl = `/product/${product.slug}${wholesale ? "?mode=wholesale" : ""}`;
  const cardMedia = resolveCardMediaPaths(product);
  const resolved = getPublicMediaUrl(cardMedia.imagePath);
  const imgSrc = resolved || "";
  const hoverResolved = getPublicMediaUrl(cardMedia.hoverPath);
  const hoverSrc = hoverResolved && hoverResolved !== imgSrc ? hoverResolved : "";
  const minPrice = Number(product.min_price_paise || 0);
  const maxPrice = Number(product.max_price_paise || minPrice);
  const isAiDemo = cardMedia.isAiDemo;
  const demo = Boolean(product.is_demo_data || imgSrc.startsWith("/demo-assets/") || isAiDemo);
  const soldOut = product.total_available_qty != null && Number(product.total_available_qty) <= 0;

  return (
    <article className="group relative flex h-full flex-col brutalist-border brutalist-shadow bg-[var(--surface)] p-2.5 sm:p-3 transition-transform duration-150 hover:-translate-x-0.5 hover:-translate-y-0.5">
      <div className="relative aspect-square w-full overflow-hidden brutalist-border bg-[var(--soft-surface)] flex items-center justify-center p-2 sm:p-4">
        <Link to={productUrl} className="relative block h-full w-full">
          <CatalogueImage
            src={imgSrc}
            alt={cardMedia.imageAlt || product.title}
            fallbackLabel="Photo unavailable"
            sizes="(max-width: 640px) 50vw, (max-width: 1024px) 33vw, 25vw"
            className={`h-full w-full object-contain transition-all duration-300 ease-out grayscale-[30%] group-hover:grayscale-0 ${
              hoverSrc ? "group-hover:opacity-0 group-focus-within:opacity-0" : "group-hover:scale-[1.03]"
            }`}
          />
          {hoverSrc ? (
            <CatalogueImage
              src={hoverSrc}
              alt={cardMedia.hoverAlt || `${product.title} alternate view`}
              sizes="(max-width: 640px) 50vw, (max-width: 1024px) 33vw, 25vw"
              className="pointer-events-none absolute inset-0 h-full w-full object-contain opacity-0 transition-opacity duration-300 ease-out group-hover:opacity-100 group-focus-within:opacity-100"
            />
          ) : null}
        </Link>

        <div className="absolute top-2.5 left-2.5 right-14 flex flex-wrap gap-1.5 pointer-events-none">
          {soldOut ? (
            <Badge tone="neutral">Sold out</Badge>
          ) : demo ? (
            <Badge tone="neutral">Demo</Badge>
          ) : product.matched_discount > 0 ? (
            <Badge tone="accent">Up to {product.matched_discount}% off</Badge>
          ) : null}
          {isAiDemo ? (
            <Badge tone="neutral">
              <span className="sm:hidden">AI Demo</span>
              <span className="hidden sm:inline">AI demonstration image</span>
            </Badge>
          ) : null}
        </div>

        <div className="absolute top-2 right-2 flex flex-col gap-1.5">
          <button
            type="button"
            onClick={() => toggleWishlist(product.id)}
            aria-label={saved ? `Remove ${product.title} from wishlist` : `Save ${product.title} to wishlist`}
            aria-pressed={saved}
            className="inline-flex h-11 w-11 items-center justify-center brutalist-border bg-[var(--surface)] text-[var(--ink)] transition-colors hover:bg-[var(--pink)] hover:text-[#161616] cursor-pointer"
          >
            <Heart
              className={`h-4 w-4 ${saved ? "fill-[var(--energy-pink)] text-[var(--energy-pink)]" : ""}`}
              aria-hidden="true"
            />
          </button>
          <button
            type="button"
            onClick={() => toggleCompare && toggleCompare(product.id)}
            aria-label={compared ? `Remove ${product.title} from compare` : `Compare ${product.title}`}
            aria-pressed={compared}
            className={`inline-flex h-11 w-11 items-center justify-center brutalist-border transition-colors cursor-pointer ${
              compared
                ? "bg-[var(--ink)] text-[var(--ink-inverse)]"
                : "bg-[var(--surface)] text-[var(--ink)] hover:bg-[var(--blue)] hover:text-[#161616]"
            }`}
          >
            <GitCompareArrows className="h-4 w-4" aria-hidden="true" />
          </button>
        </div>
      </div>

      <div className="mt-3 flex flex-1 flex-col justify-between gap-2 px-1 uppercase">
        <div>
          <p className="text-[11px] font-semibold uppercase tracking-[0.06em] text-[var(--muted-text)] truncate">
            {product.brand_name || (demo ? "SNEAKIN Demo" : "SNEAKIN")} • {product.department}
          </p>
          <Link
            to={productUrl}
            data-testid="product-title-link"
            className="mt-0.5 block text-base font-semibold leading-snug text-[var(--ink)] hover:underline line-clamp-2"
          >
            {product.title}
          </Link>
        </div>

        <div className="flex items-baseline justify-between gap-2 pt-1">
          <div className="flex flex-wrap items-baseline gap-1.5 tabular-nums">
            <span className="text-base font-bold text-[var(--ink)]">
              {formatInrFromPaise(minPrice)}
            </span>
            {maxPrice > minPrice ? (
              <span className="text-xs text-[var(--muted-text)]">– {formatInrFromPaise(maxPrice)}</span>
            ) : null}
          </div>

          {!demo && Number(product.review_count || 0) > 0 ? (
            <span className="inline-flex items-center gap-1 text-xs font-medium text-[var(--muted-text)] tabular-nums">
              <Star className="h-3.5 w-3.5 fill-amber-400 text-amber-400" aria-hidden="true" />
              {product.avg_rating} ({product.review_count})
            </span>
          ) : null}
        </div>
        {demo && <p className="text-xs text-[var(--muted-text)]">Demo price, offers, and stock</p>}
      </div>
    </article>
  );
}
