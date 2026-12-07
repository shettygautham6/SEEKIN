import { lazy, Suspense, useEffect, useMemo, useRef, useState } from "react";
import { Link, useNavigate, useParams } from "react-router-dom";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import {
  Bell,
  ChevronLeft,
  ChevronRight,
  GitCompareArrows,
  Heart,
  Ruler,
  Share2,
  ShieldCheck,
  Star,
  Tag,
  Truck,
  ZoomIn,
} from "lucide-react";
import {
  Badge,
  Button,
  ErrorState,
  Input,
  Modal,
} from "../../../components/ui/Primitives.jsx";
import { ProductCard } from "../../../components/storefront/ProductCard.jsx";
import { CatalogueImage } from "../../../components/storefront/CatalogueImage.jsx";
import { getPublicMediaUrl } from "../../../services/adminApi.js";
import {
  browseProducts,
  checkPincode,
  fetchProductDetail,
  fetchPublicOffers,
  submitCustomerReview,
} from "../../../services/storefrontApi.js";
import { formatInrFromPaise } from "../../../lib/money.js";
import { getDiscountPercent, resolveMatchingVariant, WHOLESALE_MAX_LINE_QTY, WHOLESALE_MIN_ORDER_QTY } from "../../../lib/storefrontHelpers.js";
import { mergeLocalHybridGallery } from "../../../lib/localProductMedia.js";
import {
  FOOTWEAR_SIZE_CHART,
  convertFootwearSize,
  getDisplaySizeLabel,
} from "../../../lib/sizeConversion.js";
import {
  buildRuleBasedRecommendations,
  getStockAlerts,
  saveStockAlert,
} from "../../../lib/storefrontDiscovery.js";
import { useAuth } from "../../../app/AuthContext.jsx";
import { useCustomer } from "../../../app/CustomerContext.jsx";
import { RecentlyViewed } from "./RecentlyViewed.jsx";

const Product3DAnd360Viewer = lazy(() =>
  import("../../../components/storefront/Product3DAnd360Viewer.jsx").then((m) => ({
    default: m.Product3DAnd360Viewer,
  }))
);

export function ProductDetailPage() {
  const { slug } = useParams();
  const isWholesalePdp = false;
  const navigate = useNavigate();
  const auth = useAuth();
  const qc = useQueryClient();
  const { addToBag, isWishlisted, toggleWishlist, isCompared, toggleCompare } = useCustomer();

  const [colorDraft, setColorDraft] = useState({ slug: "", value: "" });
  const [sizeDraft, setSizeDraft] = useState({ slug: "", value: "" });
  const [mediaIdxDraft, setMediaIdxDraft] = useState({ slug: "", value: 0 });
  const [viewerMode, setViewerMode] = useState("photos");
  const [sizeSystem, setSizeSystem] = useState("UK");
  const [shareMsg, setShareMsg] = useState("");
  const [stockAlertNotice, setStockAlertNotice] = useState("");
  const [savedAlerts, setSavedAlerts] = useState(() => getStockAlerts());
  const [reviewSort, setReviewSort] = useState("newest");
  const [bulkQty, setBulkQty] = useState(WHOLESALE_MIN_ORDER_QTY);
  const [zoomOpen, setZoomOpen] = useState(false);
  const [zoomMagnified, setZoomMagnified] = useState(false);
  const [sizeChartOpen, setSizeChartOpen] = useState(false);
  const [selectionError, setSelectionError] = useState("");
  const [addedBanner, setAddedBanner] = useState("");
  const [showStickyBar, setShowStickyBar] = useState(false);

  const selectedColorRaw = colorDraft.slug === slug ? colorDraft.value : "";
  const selectedSize = sizeDraft.slug === slug ? sizeDraft.value : "";
  const activeMediaIdx = mediaIdxDraft.slug === slug ? mediaIdxDraft.value : 0;
  const setSelectedColor = (value) => setColorDraft({ slug, value });
  const setSelectedSize = (value) => setSizeDraft({ slug, value });
  const setActiveMediaIdx = (valOrFn) =>
    setMediaIdxDraft((prev) => {
      const cur = prev.slug === slug ? prev.value : 0;
      return { slug, value: typeof valOrFn === "function" ? valOrFn(cur) : valOrFn };
    });

  const [pinInput, setPinInput] = useState("");
  const [pinResult, setPinResult] = useState(null);

  const [revRating, setRevRating] = useState(5);
  const [revTitle, setRevTitle] = useState("");
  const [revBody, setRevBody] = useState("");
  const [revFeedback, setRevFeedback] = useState("");

  const primaryCtaRef = useRef(null);
  const sizeSectionRef = useRef(null);
  const galleryTouchStart = useRef(null);

  const pdpQuery = useQuery({
    queryKey: ["storefront-pdp", slug],
    queryFn: () => fetchProductDetail(slug),
  });

  const offersQuery = useQuery({
    queryKey: ["storefront-offers"],
    queryFn: fetchPublicOffers,
  });

  const discoveryPoolQuery = useQuery({
    queryKey: ["storefront-pdp-discovery-pool", pdpQuery.data?.product?.product_type_slug],
    queryFn: () => browseProducts({ page_size: 20 }),
    enabled: Boolean(pdpQuery.data?.product?.id),
  });

  const data = pdpQuery.data;
  const product = data?.product || null;
  const variants = useMemo(() => data?.variants || [], [data]);
  const media = useMemo(() => mergeLocalHybridGallery(product, data?.media || [], variants), [product, data, variants]);

  const colors = useMemo(() => {
    const map = new Map();
    for (const v of variants) {
      if (!map.has(v.color_name)) map.set(v.color_name, v.color_hex);
    }
    return [...map.entries()].map(([name, hex]) => ({ name, hex }));
  }, [variants]);

  const defaultMatchedColor = useMemo(() => {
    const matched = colors.find((c) =>
      media.some(
        (m) =>
          (m.color_name && m.color_name.toLowerCase() === c.name.toLowerCase()) ||
          variants.some((v) => v.color_name === c.name && v.id === m.variant_id && m.asset_classification === "ai_demonstration")
      )
    );
    return matched?.name || colors[0]?.name || "";
  }, [colors, media, variants]);

  const selectedColor =
    selectedColorRaw && colors.some((c) => c.name === selectedColorRaw)
      ? selectedColorRaw
      : defaultMatchedColor;

  const sizesForColor = useMemo(() => {
    const scoped = selectedColor ? variants.filter((v) => v.color_name === selectedColor) : variants;
    const seen = new Map();
    for (const v of scoped) {
      const lbl = v.size_label || "ONE_SIZE";
      const prev = seen.get(lbl);
      seen.set(lbl, {
        label: lbl,
        system: v.size_system,
        availableQty: Math.max(prev?.availableQty || 0, Number(v.available_qty || 0)),
      });
    }
    return [...seen.values()];
  }, [variants, selectedColor]);

  // Auto-select ONLY if product has single non-sized ONE_SIZE option for the colour
  const activeVariant = useMemo(() => {
    return resolveMatchingVariant(variants, selectedColor, selectedSize);
  }, [variants, selectedColor, selectedSize]);

  useEffect(() => {
    const el = primaryCtaRef.current;
    if (!el || typeof IntersectionObserver === "undefined") return;
    const io = new IntersectionObserver(
      (entries) => setShowStickyBar(!entries[0].isIntersecting),
      { threshold: 0.1 }
    );
    io.observe(el);
    return () => io.disconnect();
  }, [product?.id]);

  const pinMutation = useMutation({
    mutationFn: (pin) => checkPincode(pin),
    onSuccess: (res) => setPinResult(res),
  });

  const reviewMutation = useMutation({
    mutationFn: () =>
      submitCustomerReview({
        productId: product.id,
        rating: Number(revRating),
        title: revTitle,
        body: revBody,
      }),
    onSuccess: () => {
      setRevTitle("");
      setRevBody("");
      setRevFeedback("Thank you! Your review was submitted and is awaiting admin moderation.");
      qc.invalidateQueries({ queryKey: ["storefront-pdp", slug] });
    },
    onError: (err) => setRevFeedback(err.message),
  });

  if (pdpQuery.isLoading) {
    return (
      <div className="mx-auto max-w-[1440px] px-4 md:px-8 lg:px-12 py-12">
        <div className="h-[480px] rounded-3xl bg-[var(--soft-surface)] animate-pulse" />
      </div>
    );
  }

  if (pdpQuery.isError) {
    return (
      <div className="mx-auto max-w-2xl px-4 py-16">
        <ErrorState message={pdpQuery.error.message} onRetry={pdpQuery.refetch} />
      </div>
    );
  }

  if (!product) {
    return (
      <div className="mx-auto max-w-xl px-4 py-20 text-center space-y-4">
        <h1 className="font-display text-4xl font-bold uppercase">Product Unavailable</h1>
        <p className="text-sm text-[var(--muted-text)]">
          This listing is either draft, archived, or does not exist.
        </p>
        <Link to="/shop" className="inline-flex min-h-[44px] items-center rounded-lg bg-[var(--ink)] px-5 text-sm font-semibold text-[var(--ink-inverse)]">
          Browse Shop
        </Link>
      </div>
    );
  }

  const colourIds = new Set(variants.filter((variant) => variant.color_name === selectedColor).map((variant) => variant.id));
  const supportedMedia = media.filter((item) => ["image", "video"].includes(item.media_type));
  const model3dMedia = media.find((item) => item.media_type === "model_3d" && (!item.variant_id || colourIds.has(item.variant_id)));
  const spin360Media = media.filter((item) => item.media_type === "spin_360" && (!item.variant_id || colourIds.has(item.variant_id)));
  const colourSpecificMedia = supportedMedia.filter((item) => colourIds.has(item.variant_id));
  const colorExcluded = (item) =>
    item.color_name && selectedColor && item.color_name.toLowerCase() !== selectedColor.toLowerCase();
  const generalProductMedia = supportedMedia.filter((item) => !item.variant_id && !colorExcluded(item));
  const otherAllowedMedia = supportedMedia.filter((item) => !colorExcluded(item));
  const orderedPhotos =
    colourSpecificMedia.length >= 2
      ? [...colourSpecificMedia, ...generalProductMedia]
      : [...colourSpecificMedia, ...generalProductMedia, ...otherAllowedMedia];
  const photos = [
    ...new Map(orderedPhotos.map((item) => [item.id || item.storage_path, item])).values(),
  ];
  const gallery = photos.length > 0
    ? photos.map((m) => ({
        src: getPublicMediaUrl(m.storage_path),
        alt: m.alt_text || `${product.title}${selectedColor ? ` - ${selectedColor}` : ""}${m.angle ? ` (${m.angle})` : ""}`,
        video: m.media_type === "video",
        angle: m.angle || m.metadata_json?.angle || "",
        isAiDemo:
          m.asset_classification === "ai_demonstration" ||
          m.metadata_json?.asset_classification === "ai_demonstration",
      }))
    : [{ src: "", alt: product.title, video: false, angle: "", isAiDemo: false }];

  const spinFrames =
    spin360Media.length > 0
      ? spin360Media.map((m) => ({ src: getPublicMediaUrl(m.storage_path), alt: m.alt_text || product.title }))
      : gallery.filter((g) => !g.video && g.src);

  const currentSlide = gallery[activeMediaIdx] || gallery[0];
  const displaySellPaise = activeVariant?.selling_price_paise || variants[0]?.selling_price_paise || 0;
  const displayMrpPaise = activeVariant?.mrp_paise || variants[0]?.mrp_paise || displaySellPaise;
  const discountPct = getDiscountPercent(displayMrpPaise, displaySellPaise);
  const availQty = activeVariant ? Number(activeVariant.available_qty || 0) : null;
  const saved = isWishlisted(product.id);
  const compared = isCompared ? isCompared(product.id) : false;
  const needsExplicitSize = !(sizesForColor.length === 1 && sizesForColor[0].label === "ONE_SIZE");
  const sizeConversion = activeVariant ? convertFootwearSize(activeVariant.size_label) : null;
  const outOfStockSizes = sizesForColor.filter((s) => s.availableQty <= 0);
  const activeOffers = (offersQuery.data || []).slice(0, 3);
  const recs = buildRuleBasedRecommendations(
    { ...product, min_price_paise: displaySellPaise },
    discoveryPoolQuery.data?.items || []
  );
  const sortedReviews = [...(data.reviews || [])].sort((a, b) => {
    if (reviewSort === "highest") return Number(b.rating) - Number(a.rating);
    if (reviewSort === "lowest") return Number(a.rating) - Number(b.rating);
    if (reviewSort === "verified") return Number(Boolean(b.is_verified_purchase)) - Number(Boolean(a.is_verified_purchase));
    return new Date(b.created_at || 0) - new Date(a.created_at || 0);
  });

  function advanceGalleryOnSwipe(start, end) {
    if (!start || !end || gallery.length < 2) return;
    const dx = end.x - start.x;
    const dy = end.y - start.y;
    if (Math.abs(dx) < 48 || Math.abs(dx) < Math.abs(dy) * 1.3) return;
    setActiveMediaIdx((idx) => (dx < 0 ? (idx + 1) % gallery.length : idx === 0 ? gallery.length - 1 : idx - 1));
  }

  async function handleShareProduct() {
    const shareUrl = window.location.href;
    try {
      if (navigator.share) {
        await navigator.share({ title: product.title, url: shareUrl });
        setShareMsg("Shared product link.");
      } else if (navigator.clipboard) {
        await navigator.clipboard.writeText(shareUrl);
        setShareMsg("Product link copied to clipboard.");
      }
    } catch {
      setShareMsg("Share cancelled or unavailable.");
    }
  }

  async function handlePurchase(isBuyNow) {
    setSelectionError("");
    setAddedBanner("");
    if (!activeVariant) {
      setSelectionError("Please select a size and colour first.");
      sizeSectionRef.current?.scrollIntoView({ behavior: "smooth", block: "center" });
      return;
    }
    if (availQty <= 0) {
      setSelectionError("This variant is currently out of stock.");
      return;
    }
    if (isWholesalePdp) {
      const requestedQty = Math.min(availQty, Math.min(WHOLESALE_MAX_LINE_QTY, Math.max(1, Number(bulkQty) || 1)));
      await addToBag(activeVariant.id, requestedQty, availQty, false, WHOLESALE_MAX_LINE_QTY);
      navigate("/b2b/checkout");
      return;
    }
    const added = await addToBag(activeVariant.id, 1, availQty, !isBuyNow);
    if (!added) {
      setSelectionError("Your bag already contains the maximum available quantity for this variant.");
      return;
    }
    if (isBuyNow) {
      navigate("/checkout");
    } else {
      setAddedBanner(`Added ${product.title} (${activeVariant.size_label || "ONE SIZE"} / ${activeVariant.color_name}) to bag.`);
    }
  }

  return (
    <div className="mx-auto max-w-[1440px] px-4 md:px-8 lg:px-12 py-6 md:py-10 space-y-12 pb-24 md:pb-12">
      {/* Breadcrumb */}
      <nav aria-label="Breadcrumb" className="flex flex-wrap items-center gap-2 text-xs text-[var(--muted-text)]">
        <Link to="/" className="hover:underline">Home</Link>
        <span>/</span>
        <Link to={`/departments/${product.department}`} className="capitalize hover:underline">{product.department}</Link>
        <span>/</span>
        <Link to={`/collections/${product.product_type_slug}`} className="hover:underline">{product.product_type_name}</Link>
        <span>/</span>
        <span aria-current="page" className="font-semibold text-[var(--ink)]">{product.title}</span>
      </nav>

      {/* Main 3/6/3 Desktop Grid (DESIGN.md §4) */}
      <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 xl:gap-8 items-start">
        {/* Column 1 (xl: 3 cols): Brand, Title, Specs */}
        <div className="lg:col-span-12 xl:col-span-3 space-y-4 order-2 xl:order-1">
          <div className="flex items-center gap-2">
            <Link to={`/brands/${product.brand_slug}`} className="text-xs font-bold uppercase tracking-[0.08em] text-[var(--strong-accent)] hover:underline">
              {product.is_demo_data ? "SNEAKIN demonstration" : product.brand_name}
            </Link>
            {product.is_demo_data ? <Badge tone="neutral">DEMO</Badge> : null}
          </div>

          <h1 className="font-display text-4xl md:text-5xl font-bold uppercase leading-[0.98] text-[var(--ink)]">
            {product.title}
          </h1>

          {product.subtitle ? <p className="text-sm font-medium text-[var(--muted-text)]">{product.subtitle}</p> : null}

          {Number(data.rating_summary?.review_count || 0) > 0 ? (
            <div className="inline-flex items-center gap-1.5 text-sm font-semibold tabular-nums">
              <Star className="h-4 w-4 fill-amber-400 text-amber-400" aria-hidden="true" />
              <span>{data.rating_summary.avg_rating}</span>
              <span className="text-xs text-[var(--muted-text)]">({data.rating_summary.review_count} moderated reviews)</span>
            </div>
          ) : null}

          <p className="text-sm leading-relaxed text-[var(--muted-text)]">{product.description}</p>

          <dl className="grid grid-cols-2 gap-2 rounded-xl border border-[var(--subtle-border)] bg-[var(--soft-surface)] p-3 text-xs">
            {product.material ? (
              <>
                <dt className="text-[var(--muted-text)]">Material</dt>
                <dd className="font-semibold text-right">{product.material}</dd>
              </>
            ) : null}
            {product.style_code ? (
              <>
                <dt className="text-[var(--muted-text)]">Style Code</dt>
                <dd className="font-mono font-semibold text-right">{product.style_code}</dd>
              </>
            ) : null}
            {activeVariant?.sku ? (
              <>
                <dt className="text-[var(--muted-text)]">Selected SKU</dt>
                <dd className="font-mono font-semibold text-right">{activeVariant.sku}</dd>
              </>
            ) : null}
          </dl>

          {/* Material, Care & Verified Specifications */}
          <div className="rounded-xl border border-[var(--subtle-border)] bg-[var(--surface)] p-3 text-xs space-y-2">
            <p className="font-semibold uppercase tracking-[0.05em] text-[var(--muted-text)]">Care & Verified Specs</p>
            <p className="text-[var(--muted-text)]">
              {product.care_instructions || "Wipe surface gently with a soft damp cloth; air dry away from direct heat."}
            </p>
            {product.specifications_json && Object.keys(product.specifications_json).length > 0 ? (
              <dl className="grid grid-cols-2 gap-1 border-t border-[var(--subtle-border)] pt-2">
                {Object.entries(product.specifications_json).map(([k, v]) => (
                  <div key={k} className="contents">
                    <dt className="capitalize text-[var(--muted-text)]">{k.replace(/_/g, " ")}</dt>
                    <dd className="text-right font-medium">{String(v)}</dd>
                  </div>
                ))}
              </dl>
            ) : null}
          </div>

          {/* Share & Compare Bar */}
          <div className="flex flex-wrap gap-2">
            <Button type="button" size="sm" variant="secondary" onClick={handleShareProduct}>
              <Share2 className="h-3.5 w-3.5 mr-1" /> Share
            </Button>
            <Button
              type="button"
              size="sm"
              variant={compared ? "primary" : "secondary"}
              onClick={() => toggleCompare && toggleCompare(product.id)}
            >
              <GitCompareArrows className="h-3.5 w-3.5 mr-1" /> {compared ? "In Compare" : "Compare (Max 3)"}
            </Button>
            {compared ? (
              <Link to="/compare" className="inline-flex min-h-[36px] items-center text-xs font-semibold underline text-[var(--strong-accent)]">
                Open Compare →
              </Link>
            ) : null}
          </div>
          {shareMsg ? <p className="text-[11px] font-medium text-[var(--success)]" role="status">{shareMsg}</p> : null}
        </div>

        {/* Column 2 (xl: 6 cols, lg: 7 cols): Central Interactive Gallery (+ 3D / 360° Mode) */}
        <div className="lg:col-span-7 xl:col-span-6 space-y-3 order-1 xl:order-2">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <div className="flex gap-1.5">
              <button
                type="button"
                onClick={() => setViewerMode("photos")}
                className={`min-h-[38px] rounded-lg px-3 text-xs font-semibold cursor-pointer ${
                  viewerMode === "photos" ? "bg-[var(--ink)] text-[var(--ink-inverse)]" : "border border-[var(--subtle-border)]"
                }`}
              >
                Gallery ({gallery.length})
              </button>
              <button
                type="button"
                onClick={() => setViewerMode("interactive")}
                className={`min-h-[38px] rounded-lg px-3 text-xs font-semibold cursor-pointer ${
                  viewerMode === "interactive" ? "bg-[var(--ink)] text-[var(--ink-inverse)]" : "border border-[var(--subtle-border)]"
                }`}
              >
                {model3dMedia ? "3D / 360° View" : "360° Interactive View"}
              </button>
            </div>
            <div className="flex items-center gap-2">
              {currentSlide.isAiDemo ? <Badge tone="neutral">AI Demonstration</Badge> : null}
              {model3dMedia ? <Badge tone="accent">GLB 3D Ready</Badge> : null}
            </div>
          </div>

          {viewerMode === "interactive" ? (
            <Suspense fallback={<div className="aspect-square rounded-2xl bg-[var(--soft-surface)] animate-pulse" />}>
              <Product3DAnd360Viewer
                modelSrc={model3dMedia ? getPublicMediaUrl(model3dMedia.storage_path) : ""}
                posterSrc={currentSlide.src}
                spinFrames={spinFrames}
                productTitle={product.title}
                demoLabel={product.is_demo_data}
              />
            </Suspense>
          ) : (
            <>
              <div role="group" aria-label="Product image gallery" className="relative aspect-square touch-pan-y rounded-2xl bg-[var(--soft-surface)] border border-[var(--subtle-border)] p-6 flex items-center justify-center overflow-hidden"
                onPointerDown={(event) => { galleryTouchStart.current = { x: event.clientX, y: event.clientY }; }}
                onPointerUp={(event) => {
                  const start = galleryTouchStart.current;
                  galleryTouchStart.current = null;
                  advanceGalleryOnSwipe(start, { x: event.clientX, y: event.clientY });
                }}
                onPointerCancel={() => { galleryTouchStart.current = null; }}
                onTouchStart={(event) => {
                  const touch = event.touches[0];
                  galleryTouchStart.current = touch ? { x: touch.clientX, y: touch.clientY } : null;
                }}
                onTouchEnd={(event) => {
                  const start = galleryTouchStart.current;
                  galleryTouchStart.current = null;
                  const touch = event.changedTouches[0];
                  if (!start || !touch || gallery.length < 2) return;
                  advanceGalleryOnSwipe(start, { x: touch.clientX, y: touch.clientY });
                }}
                onTouchCancel={() => { galleryTouchStart.current = null; }}>
            {currentSlide.video ? <video key={currentSlide.src} src={currentSlide.src}
              aria-label={currentSlide.alt} controls playsInline preload="none" className="max-h-full max-w-full object-contain" /> :
            <CatalogueImage priority
              src={currentSlide.src}
              alt={currentSlide.alt}
              className="max-h-full max-w-full object-contain drop-shadow-[var(--shadow-product)] transition-opacity duration-200"
            />}

            {currentSlide.src && !currentSlide.video ? <button
              type="button"
              aria-label="Zoom product image"
              onClick={() => {
                setZoomMagnified(false);
                setZoomOpen(true);
              }}
              className="absolute top-3 right-3 inline-flex h-11 w-11 items-center justify-center rounded-full border border-[var(--subtle-border)] bg-[var(--surface)] shadow-sm cursor-pointer"
            >
              <ZoomIn className="h-4 w-4" />
            </button> : null}

            {gallery.length > 1 ? (
              <>
                <button
                  type="button"
                  aria-label="Previous image"
                  onClick={() => setActiveMediaIdx((idx) => (idx === 0 ? gallery.length - 1 : idx - 1))}
                  className="absolute left-3 top-1/2 -translate-y-1/2 inline-flex h-11 w-11 items-center justify-center rounded-full border border-[var(--subtle-border)] bg-[var(--surface)] cursor-pointer"
                >
                  <ChevronLeft className="h-5 w-5" />
                </button>
                <button
                  type="button"
                  aria-label="Next image"
                  onClick={() => setActiveMediaIdx((idx) => (idx + 1) % gallery.length)}
                  className="absolute right-3 top-1/2 -translate-y-1/2 inline-flex h-11 w-11 items-center justify-center rounded-full border border-[var(--subtle-border)] bg-[var(--surface)] cursor-pointer"
                >
                  <ChevronRight className="h-5 w-5" />
                </button>
              </>
            ) : null}
          </div>

          {gallery.length > 1 && viewerMode === "photos" ? (
            <div className="flex gap-2 overflow-x-auto pb-1">
              {gallery.map((g, idx) => (
                <button
                  key={idx}
                  type="button"
                  onClick={() => setActiveMediaIdx(idx)}
                  aria-label={`View image ${idx + 1}`}
                  aria-current={idx === activeMediaIdx ? "true" : undefined}
                  className={`h-16 w-16 shrink-0 rounded-xl bg-[var(--soft-surface)] p-1 border-2 cursor-pointer ${
                    idx === activeMediaIdx ? "border-[var(--ink)]" : "border-[var(--subtle-border)]"
                  }`}
                >
                  {g.video ? <span className="text-xs font-semibold">Video</span> : <CatalogueImage src={g.src} alt="" className="h-full w-full object-contain" />}
                </button>
              ))}
            </div>
          ) : null}
          </>
          )}
        </div>

        {/* Column 3 (xl: 3 cols, lg: 5 cols): Price, Swatches, Sizes, PIN & Purchase CTA */}
        <div className="lg:col-span-5 xl:col-span-3 space-y-5 order-3 rounded-2xl border border-[var(--subtle-border)] bg-[var(--surface)] p-5">
          <div>
            <div className="flex flex-wrap items-baseline gap-2 tabular-nums">
              <span className="font-display text-3xl font-bold text-[var(--ink)]">
                {formatInrFromPaise(displaySellPaise)}
              </span>
              {displayMrpPaise > displaySellPaise ? (
                <>
                  <span className="text-sm text-[var(--muted-text)] line-through">
                    {formatInrFromPaise(displayMrpPaise)}
                  </span>
                  <Badge tone="accent">Save {discountPct}%</Badge>
                </>
              ) : null}
            </div>
            <p className="text-xs text-[var(--muted-text)] mt-1">
              {isWholesalePdp
                ? "Wholesale B2B pricing unlocks on minimum 20 total units at Business Checkout."
                : "Inclusive of all taxes."}
            </p>
          </div>

          {isWholesalePdp ? (
            <div className="rounded-xl border border-[var(--subtle-border)] bg-[var(--soft-surface)] p-3 text-xs space-y-2">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <p className="font-semibold text-[var(--strong-accent)]">Wholesale Business Tiers (Min 20 Units)</p>
                <Link to={`/product/${product.slug}`} className="underline text-[11px] text-[var(--muted-text)]">
                  Consumer View
                </Link>
              </div>
              {(data?.wholesale_tiers || data?.b2b_tiers || []).length > 0 ? (
                (data.wholesale_tiers || data.b2b_tiers).map((tier) => (
                  <p key={tier.id} className="tabular-nums">
                    {tier.min_qty}–{tier.max_qty || "∞"} units:{" "}
                    <strong>
                      {tier.unit_price_paise
                        ? formatInrFromPaise(tier.unit_price_paise)
                        : `${(tier.discount_bps / 100).toFixed(1)}% off`}
                    </strong>
                  </p>
                ))
              ) : (
                <p className="text-[var(--muted-text)]">Standard bulk pricing applies; minimum 20 units required at Business Checkout.</p>
              )}
              <div className="flex flex-wrap items-end gap-2 pt-1">
                <Input
                  label="Bulk Quantity"
                  type="number"
                  min="1"
                  max={availQty || WHOLESALE_MAX_LINE_QTY}
                  value={bulkQty}
                  onChange={(e) => setBulkQty(Math.max(1, Number(e.target.value) || 1))}
                />
                <Button type="button" size="sm" variant="secondary" onClick={() => setBulkQty(WHOLESALE_MIN_ORDER_QTY)}>
                  Set Min 20
                </Button>
              </div>
            </div>
          ) : null}

          {/* Colour Swatches */}
          <div>
            <p className="text-xs font-semibold uppercase tracking-[0.05em] text-[var(--muted-text)] mb-2">
              Colour: <span className="text-[var(--ink)]">{selectedColor}</span>
            </p>
            <div className="flex flex-wrap gap-2">
              {colors.map((c) => (
                <button
                  key={c.name}
                  type="button"
                  aria-label={`Select colour ${c.name}`}
                  aria-pressed={selectedColor === c.name}
                  onClick={() => {
                    setSelectedColor(c.name);
                    setActiveMediaIdx(0);
                    setSelectedSize("");
                    setSelectionError("");
                  }}
                  className={`inline-flex h-11 w-11 items-center justify-center rounded-full border-2 cursor-pointer ${
                    selectedColor === c.name ? "border-[var(--ink)]" : "border-transparent"
                  }`}
                >
                  <span
                    className="h-7 w-7 rounded-full border border-black/20"
                    style={{ backgroundColor: c.hex }}
                  />
                </button>
              ))}
            </div>
          </div>

          {/* Size Selector (apparel vs footwear aware; never auto-picks ambiguous size) */}
          {needsExplicitSize ? (
            <div ref={sizeSectionRef} id="size-guide">
              <div className="flex flex-wrap items-center justify-between gap-2 mb-2">
                <p className="text-xs font-semibold uppercase tracking-[0.05em] text-[var(--muted-text)]">
                  Select Size ({sizeSystem})
                </p>
                <div className="flex items-center gap-2">
                  {product.requires_shoe_size ? (
                    <div className="inline-flex rounded-md border border-[var(--subtle-border)] overflow-hidden text-[11px]">
                      {["UK", "US", "EU", "CM"].map((sys) => (
                        <button
                          key={sys}
                          type="button"
                          onClick={() => setSizeSystem(sys)}
                          className={`px-2 py-1 font-semibold cursor-pointer ${
                            sizeSystem === sys ? "bg-[var(--ink)] text-[var(--ink-inverse)]" : "hover:bg-[var(--soft-surface)]"
                          }`}
                        >
                          {sys}
                        </button>
                      ))}
                    </div>
                  ) : null}
                  <button
                    type="button"
                    onClick={() => setSizeChartOpen(true)}
                    className="inline-flex items-center gap-1 text-xs font-semibold underline cursor-pointer"
                  >
                    <Ruler className="h-3.5 w-3.5" aria-hidden="true" /> Size Guide
                  </button>
                </div>
              </div>

              <div className="grid grid-cols-3 gap-2">
                {sizesForColor.map((sz) => {
                  const disabled = sz.availableQty <= 0;
                  const chosen = selectedSize === sz.label;
                  const labelText = product.requires_shoe_size ? getDisplaySizeLabel(sz.label, sizeSystem) : sz.label;
                  return (
                    <button
                      key={sz.label}
                      type="button"
                      disabled={disabled}
                      aria-pressed={chosen}
                      onClick={() => {
                        setSelectedSize(sz.label);
                        setSelectionError("");
                      }}
                      className={`min-h-[44px] rounded-lg border text-xs font-semibold transition-colors cursor-pointer disabled:opacity-40 disabled:line-through disabled:cursor-not-allowed ${
                        chosen
                          ? "border-2 border-[var(--ink)] bg-[var(--ink)] text-[var(--ink-inverse)]"
                          : "border-[var(--control-border)] hover:bg-[var(--soft-surface)]"
                      }`}
                    >
                      {labelText}
                    </button>
                  );
                })}
              </div>
              {sizeConversion ? (
                <p className="mt-2 text-[11px] text-[var(--muted-text)] tabular-nums">
                  Equivalent: <strong>{sizeConversion.uk}</strong> • {sizeConversion.us} • {sizeConversion.eu} • {sizeConversion.cm} cm
                </p>
              ) : null}
            </div>
          ) : null}

          {/* Availability readout + Back-in-Stock Demo Alert */}
          {activeVariant ? (
            <p className={`text-xs font-semibold ${availQty > 0 ? "text-[var(--success)]" : "text-[var(--error)]"}`}>
              {availQty > 0 ? `In stock (${availQty} available)` : "Out of stock"}
            </p>
          ) : (
            <p className="text-xs text-[var(--muted-text)]">Choose a valid size to see live stock.</p>
          )}

          {outOfStockSizes.length > 0 ? (
            <div className="rounded-lg border border-[var(--subtle-border)] bg-[var(--soft-surface)] p-2.5 text-[11px] space-y-1.5">
              <p className="font-semibold text-[var(--ink)] flex items-center gap-1">
                <Bell className="h-3.5 w-3.5 text-[var(--strong-accent)]" /> Back-in-Stock Alerts (In-App Demo)
              </p>
              <div className="flex flex-wrap gap-1.5">
                {outOfStockSizes.slice(0, 3).map((sz) => {
                  const vObj = variants.find((v) => v.color_name === selectedColor && v.size_label === sz.label);
                  const already = savedAlerts.some((a) => a.variantId === vObj?.id);
                  return (
                    <button
                      key={sz.label}
                      type="button"
                      disabled={already}
                      onClick={() => {
                        if (!vObj) return;
                        const next = saveStockAlert({
                          productId: product.id,
                          variantId: vObj.id,
                          productSlug: product.slug,
                          productTitle: product.title,
                          variantLabel: `${selectedColor} / ${sz.label}`,
                        });
                        setSavedAlerts(next);
                        setStockAlertNotice(`Saved local back-in-stock reminder for ${sz.label}.`);
                      }}
                      className="rounded-md border border-[var(--subtle-border)] bg-[var(--surface)] px-2 py-1 font-medium hover:bg-[var(--soft-surface)] disabled:opacity-60 cursor-pointer"
                    >
                      {already ? `Alert Set (${sz.label})` : `Notify ${sz.label}`}
                    </button>
                  );
                })}
              </div>
              {stockAlertNotice ? <p className="text-[var(--success)] font-medium">{stockAlertNotice}</p> : null}
            </div>
          ) : null}

          {selectionError ? (
            <p role="alert" className="text-xs font-semibold text-[var(--error)]">{selectionError}</p>
          ) : null}
          {addedBanner ? (
            <p role="status" className="text-xs font-semibold text-[var(--success)]">{addedBanner}</p>
          ) : null}

          {/* Primary CTAs (52-56px touch target) */}
          <div ref={primaryCtaRef} className="space-y-2.5">
            {isWholesalePdp ? (
              <Button
                size="lg"
                className="w-full min-h-[54px] uppercase tracking-[0.06em]"
                disabled={activeVariant && availQty <= 0}
                onClick={() => handlePurchase(true)}
              >
                Add {bulkQty} & Open Business Checkout (/b2b/checkout)
              </Button>
            ) : (
              <>
                <Button
                  size="lg"
                  className="w-full min-h-[54px] uppercase tracking-[0.06em]"
                  disabled={activeVariant && availQty <= 0}
                  onClick={() => handlePurchase(false)}
                >
                  Add to Bag
                </Button>
                <div className="grid grid-cols-4 gap-2">
                  <Button
                    variant="secondary"
                    size="lg"
                    className="col-span-3 min-h-[48px]"
                    disabled={activeVariant && availQty <= 0}
                    onClick={() => handlePurchase(true)}
                  >
                    Buy Now
                  </Button>
                  <Button
                    variant="secondary"
                    size="lg"
                    aria-label={saved ? "Remove from wishlist" : "Add to wishlist"}
                    onClick={() => toggleWishlist(product.id, activeVariant?.id || null)}
                    className="min-h-[48px] px-0"
                  >
                    <Heart className={`h-5 w-5 ${saved ? "fill-[var(--energy-pink)] text-[var(--energy-pink)]" : ""}`} />
                  </Button>
                </div>
              </>
            )}
          </div>

          {/* Delivery PIN Checker */}
          <div className="border-t border-[var(--subtle-border)] pt-4 space-y-2">
            <p className="text-xs font-semibold uppercase tracking-[0.05em] text-[var(--muted-text)] flex items-center gap-1.5">
              <Truck className="h-3.5 w-3.5" aria-hidden="true" /> Check PIN Delivery
            </p>
            <form
              onSubmit={(e) => {
                e.preventDefault();
                pinMutation.mutate(pinInput.trim());
              }}
              className="flex gap-2"
            >
              <input
                type="text"
                inputMode="numeric"
                maxLength={6}
                placeholder="Enter 6-digit PIN"
                value={pinInput}
                onChange={(e) => setPinInput(e.target.value)}
                aria-label="6-digit delivery PIN code"
                className="min-h-[44px] flex-1 rounded-lg border border-[var(--control-border)] bg-[var(--surface)] px-3 text-sm font-mono"
              />
              <Button type="submit" variant="secondary" size="sm" disabled={pinMutation.isPending}>
                Check
              </Button>
            </form>
            {pinResult ? (
              pinResult.serviceable ? (
                <p className="text-xs text-[var(--success)] font-medium">
                  Serviceable to {pinResult.city}, {pinResult.state} • Est. {pinResult.eta_min_days}–{pinResult.eta_max_days} days
                  {pinResult.cod_available ? " • COD available" : " • Prepaid only"}
                </p>
              ) : (
                <p className="text-xs text-[var(--error)] font-medium">
                  {pinResult.message || `Delivery not available for PIN ${pinResult.pincode || pinInput}.`}
                </p>
              )
            ) : null}
          </div>

          <div className="flex items-center gap-2 text-xs text-[var(--muted-text)]">
            <ShieldCheck className="h-4 w-4 shrink-0" aria-hidden="true" />
            <span>7-day return / size exchange subject to approved condition rules.</span>
          </div>

          {activeOffers.length > 0 ? (
            <div className="border-t border-[var(--subtle-border)] pt-3 space-y-2">
              <p className="text-xs font-semibold uppercase tracking-[0.05em] text-[var(--muted-text)] flex items-center gap-1">
                <Tag className="h-3.5 w-3.5 text-[var(--strong-accent)]" /> Available Offers
              </p>
              <ul className="space-y-1.5 text-xs">
                {activeOffers.map((of) => (
                  <li key={of.id} className="rounded-lg bg-[var(--soft-surface)] px-3 py-2 flex items-center justify-between gap-2">
                    <span className="truncate font-medium">{of.title}</span>
                    {of.code ? <Badge tone="accent">{of.code}</Badge> : null}
                  </li>
                ))}
              </ul>
            </div>
          ) : null}
        </div>
      </div>

      {/* Reviews & Submit Review */}
      <section className="border-t border-[var(--subtle-border)] pt-10 grid grid-cols-1 lg:grid-cols-12 gap-8">
        <div className="lg:col-span-7 space-y-4">
          <div className="flex flex-wrap items-center justify-between gap-3">
            <h2 className="font-display text-3xl font-bold uppercase">
              Customer Reviews ({data.rating_summary?.review_count || 0})
            </h2>
            <select
              aria-label="Sort customer reviews"
              value={reviewSort}
              onChange={(e) => setReviewSort(e.target.value)}
              className="min-h-[40px] rounded-lg border border-[var(--control-border)] bg-[var(--surface)] px-3 text-xs font-semibold"
            >
              <option value="newest">Newest First</option>
              <option value="highest">Highest Rating</option>
              <option value="lowest">Lowest Rating</option>
              <option value="verified">Verified Purchase First</option>
            </select>
          </div>
          {sortedReviews.length === 0 ? (
            <p className="text-sm text-[var(--muted-text)]">No moderated reviews published yet.</p>
          ) : (
            <div className="space-y-3">
              {sortedReviews.map((rev) => (
                <article key={rev.id} className="rounded-xl border border-[var(--subtle-border)] p-4 space-y-1.5">
                  <div className="flex flex-wrap items-center justify-between gap-2">
                    <div className="flex items-center gap-2">
                      <span className="font-semibold text-sm">{rev.reviewer_name}</span>
                      {rev.is_verified_purchase ? <Badge tone="success">Verified Purchase</Badge> : null}
                      {rev.is_demo_review ? <Badge tone="neutral">Demo Review</Badge> : null}
                    </div>
                    <span className="text-xs font-bold tabular-nums">{"★".repeat(rev.rating)} ({rev.rating}/5)</span>
                  </div>
                  {rev.title ? <h3 className="text-sm font-semibold">{rev.title}</h3> : null}
                  <p className="text-sm text-[var(--muted-text)]">{rev.body}</p>
                </article>
              ))}
            </div>
          )}
        </div>

        <div className="lg:col-span-5 rounded-2xl border border-[var(--subtle-border)] bg-[var(--soft-surface)] p-5 space-y-4 h-fit">
          <h3 className="font-display text-2xl font-bold uppercase">Write a Review</h3>
          {!auth.session ? (
            <div className="space-y-2 text-sm text-[var(--muted-text)]">
              <p>Sign in with your customer account to submit a moderated review.</p>
              <Link to="/login" className="inline-block font-semibold underline text-[var(--ink)]">
                Sign in to review
              </Link>
            </div>
          ) : (
            <form
              onSubmit={(e) => {
                e.preventDefault();
                setRevFeedback("");
                reviewMutation.mutate();
              }}
              className="space-y-3"
            >
              <div>
                <label htmlFor="rev-rating" className="block text-xs font-semibold uppercase text-[var(--muted-text)] mb-1">
                  Rating
                </label>
                <select
                  id="rev-rating"
                  value={revRating}
                  onChange={(e) => setRevRating(e.target.value)}
                  className="min-h-[44px] w-full rounded-lg border border-[var(--control-border)] bg-[var(--surface)] px-3 text-sm"
                >
                  {[5, 4, 3, 2, 1].map((r) => (
                    <option key={r} value={r}>{r} Stars</option>
                  ))}
                </select>
              </div>
              <Input label="Headline" value={revTitle} onChange={(e) => setRevTitle(e.target.value)} placeholder="Fit & cushioning summary" />
              <div>
                <label htmlFor="rev-body" className="block text-xs font-semibold uppercase text-[var(--muted-text)] mb-1">
                  Review (min 10 chars)
                </label>
                <textarea
                  id="rev-body"
                  rows={3}
                  required
                  value={revBody}
                  onChange={(e) => setRevBody(e.target.value)}
                  className="w-full rounded-lg border border-[var(--control-border)] bg-[var(--surface)] p-3 text-sm"
                />
              </div>
              {revFeedback ? <p className="text-xs font-semibold text-[var(--strong-accent)]">{revFeedback}</p> : null}
              <Button type="submit" disabled={reviewMutation.isPending} className="w-full">
                {reviewMutation.isPending ? "Submitting..." : "Submit Review for Moderation"}
              </Button>
            </form>
          )}
        </div>
      </section>

      {/* Related & Rule-Based Discovery Recommendations */}
      {(data.related_products || []).length > 0 || recs.sameBrand.length > 0 || recs.similarPrice.length > 0 ? (
        <section className="border-t border-[var(--subtle-border)] pt-10 space-y-8">
          {(data.related_products || []).length > 0 ? (
            <div className="space-y-4">
              <h2 className="font-display text-3xl font-bold uppercase">Similar Styles</h2>
              <div className="grid grid-cols-2 md:grid-cols-3 lg:grid-cols-4 gap-4 md:gap-6">
                {data.related_products.slice(0, 4).map((rp) => (
                  <ProductCard key={rp.id} product={rp} />
                ))}
              </div>
            </div>
          ) : null}

          {recs.sameBrand.length > 0 ? (
            <div className="space-y-4">
              <div>
                <h2 className="font-display text-2xl font-bold uppercase">More From This Brand</h2>
                <p className="text-xs text-[var(--muted-text)]">Rule-based match by brand catalogue attribute.</p>
              </div>
              <div className="grid grid-cols-2 md:grid-cols-4 gap-4 md:gap-6">
                {recs.sameBrand.map((rp) => <ProductCard key={rp.id} product={rp} />)}
              </div>
            </div>
          ) : null}

          {recs.similarPrice.length > 0 ? (
            <div className="space-y-4">
              <div>
                <h2 className="font-display text-2xl font-bold uppercase">Similar Price Range</h2>
                <p className="text-xs text-[var(--muted-text)]">Rule-based suggestions within ±25% of current price.</p>
              </div>
              <div className="grid grid-cols-2 md:grid-cols-4 gap-4 md:gap-6">
                {recs.similarPrice.map((rp) => <ProductCard key={rp.id} product={rp} />)}
              </div>
            </div>
          ) : null}
        </section>
      ) : null}

      {/* Mobile Sticky Bottom Purchase Bar */}
      {showStickyBar ? (
        <div className="fixed bottom-0 inset-x-0 z-30 md:hidden border-t border-[var(--subtle-border)] bg-[var(--surface)]/95 px-4 py-3 pb-[calc(0.75rem+env(safe-area-inset-bottom))] flex items-center justify-between gap-3 shadow-[var(--shadow-elevated)]">
          <div className="tabular-nums">
            <p className="text-xs text-[var(--muted-text)] truncate max-w-[140px]">{product.title}</p>
            <p className="text-base font-bold">{formatInrFromPaise(displaySellPaise)}</p>
          </div>
          <Button size="md" className="flex-1 min-h-[48px]" onClick={() => handlePurchase(false)}>
            {activeVariant ? "Add to Bag" : "Select Size"}
          </Button>
        </div>
      ) : null}

      {/* Accessible Full-Screen Zoom & Gallery Lightbox */}
      <Modal
        open={zoomOpen}
        onClose={() => {
          setZoomOpen(false);
          setZoomMagnified(false);
        }}
        title={`${product.title}${gallery.length > 1 ? ` (${activeMediaIdx + 1}/${gallery.length})` : ""}`}
        maxWidth="max-w-5xl"
      >
        <div
          className="flex flex-col items-center gap-4"
          onKeyDown={(e) => {
            if (gallery.length < 2) return;
            if (e.key === "ArrowLeft") setActiveMediaIdx((idx) => (idx === 0 ? gallery.length - 1 : idx - 1));
            if (e.key === "ArrowRight") setActiveMediaIdx((idx) => (idx + 1) % gallery.length);
          }}
        >
          <div className="relative w-full overflow-auto rounded-xl bg-[var(--soft-surface)] flex items-center justify-center min-h-[55vh] max-h-[75vh] p-4">
            <button
              type="button"
              onClick={() => setZoomMagnified((prev) => !prev)}
              aria-label={zoomMagnified ? "Reset zoom level" : "Zoom in 2x"}
              className={`block cursor-zoom-${zoomMagnified ? "out" : "in"} transition-transform duration-200 ${
                zoomMagnified ? "scale-150 sm:scale-[1.75]" : "scale-100"
              }`}
            >
              <CatalogueImage
                priority
                src={currentSlide.src}
                alt={currentSlide.alt}
                className="max-h-[68vh] w-full object-contain"
              />
            </button>
            {gallery.length > 1 ? (
              <>
                <button
                  type="button"
                  aria-label="Previous zoomed image"
                  onClick={() => setActiveMediaIdx((idx) => (idx === 0 ? gallery.length - 1 : idx - 1))}
                  className="fixed sm:absolute left-4 top-1/2 -translate-y-1/2 inline-flex h-11 w-11 items-center justify-center rounded-full border border-[var(--subtle-border)] bg-[var(--surface)]/95 shadow-sm cursor-pointer"
                >
                  <ChevronLeft className="h-5 w-5" />
                </button>
                <button
                  type="button"
                  aria-label="Next zoomed image"
                  onClick={() => setActiveMediaIdx((idx) => (idx + 1) % gallery.length)}
                  className="fixed sm:absolute right-4 top-1/2 -translate-y-1/2 inline-flex h-11 w-11 items-center justify-center rounded-full border border-[var(--subtle-border)] bg-[var(--surface)]/95 shadow-sm cursor-pointer"
                >
                  <ChevronRight className="h-5 w-5" />
                </button>
              </>
            ) : null}
          </div>

          <div className="flex flex-wrap items-center justify-between w-full gap-3 text-xs">
            <div className="flex items-center gap-2">
              <Button type="button" size="sm" variant="secondary" onClick={() => setZoomMagnified((prev) => !prev)}>
                {zoomMagnified ? "Zoom 1x (Fit)" : "Zoom 1.75x"}
              </Button>
              {currentSlide.isAiDemo ? <Badge tone="neutral">AI Demonstration</Badge> : null}
              {currentSlide.angle ? <span className="text-[var(--muted-text)] uppercase">View: {currentSlide.angle}</span> : null}
            </div>
            {gallery.length > 1 ? (
              <div className="flex gap-1.5 overflow-x-auto">
                {gallery.map((g, idx) => (
                  <button
                    key={`lb-${idx}`}
                    type="button"
                    onClick={() => setActiveMediaIdx(idx)}
                    aria-label={`Lightbox view ${idx + 1}`}
                    className={`h-12 w-12 shrink-0 rounded-lg border-2 bg-[var(--soft-surface)] p-0.5 cursor-pointer ${
                      idx === activeMediaIdx ? "border-[var(--ink)]" : "border-[var(--subtle-border)]"
                    }`}
                  >
                    <CatalogueImage src={g.src} alt="" className="h-full w-full object-contain" />
                  </button>
                ))}
              </div>
            ) : null}
          </div>
        </div>
      </Modal>

      {/* Size Chart Modal (UK / US / EU / CM) */}
      <RecentlyViewed key={slug} slug={slug} title={product.title} />
      <Modal open={sizeChartOpen} onClose={() => setSizeChartOpen(false)} title={product.size_chart?.name || "Footwear & Apparel Size Guide"} maxWidth="max-w-lg">
        <div className="space-y-4 overflow-x-auto">
          {(product.size_chart?.rows || []).length > 0 ? (
            <table className="w-full text-left text-sm">
              <thead>
                <tr className="border-b border-[var(--subtle-border)] text-xs uppercase text-[var(--muted-text)]">
                  <th className="py-2 pr-4">Size</th>
                  <th className="py-2">Measurement</th>
                </tr>
              </thead>
              <tbody>
                {product.size_chart.rows.map((row, idx) => (
                  <tr key={idx} className="border-b border-[var(--subtle-border)]">
                    <td className="py-2 pr-4 font-semibold">{row.size}</td>
                    <td className="py-2">{row.cm ? `${row.cm} cm` : row.chest_in ? `${row.chest_in} in chest` : JSON.stringify(row)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          ) : null}

          {product.requires_shoe_size ? (
            <div className="space-y-2">
              <p className="text-xs font-semibold uppercase text-[var(--muted-text)]">International Footwear Conversion (Reference)</p>
              <table className="w-full text-left text-xs tabular-nums">
                <thead>
                  <tr className="border-b border-[var(--subtle-border)] text-[var(--muted-text)]">
                    <th className="py-2">UK</th><th className="py-2">US</th><th className="py-2">EU</th><th className="py-2">Foot Length (CM)</th>
                  </tr>
                </thead>
                <tbody>
                  {FOOTWEAR_SIZE_CHART.map((r) => (
                    <tr key={r.uk} className="border-b border-[var(--subtle-border)]">
                      <td className="py-1.5 font-semibold">{r.uk}</td>
                      <td className="py-1.5">{r.us}</td>
                      <td className="py-1.5">{r.eu}</td>
                      <td className="py-1.5">{r.cm} cm</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          ) : null}
        </div>
      </Modal>
    </div>
  );
}
