import { useId, useRef, useState } from "react";
import { useQuery } from "@tanstack/react-query";
import { ArrowDown, ArrowLeft, ArrowRight, Heart, ShoppingBag } from "lucide-react";
import { Link } from "react-router-dom";
import { useCustomer } from "../../../app/CustomerContext.jsx";
import { CatalogueImage } from "../../../components/storefront/CatalogueImage.jsx";
import { fetchProductDetail } from "../../../services/storefrontApi.js";
import { formatInrFromPaise } from "../../../lib/money.js";
import { RETAIL_MAX_LINE_QTY } from "../../../lib/storefrontHelpers.js";
import { getPublicMediaUrl } from "../../../services/adminApi.js";
import { mergeLocalHybridGallery, resolveCardMediaPaths } from "../../../lib/localProductMedia.js";
import "./featured-product.css";

function imageForColour(media, variants, colour) {
  const ids = new Set(variants.filter((variant) => variant.color_name === colour).map((variant) => variant.id));
  const exact = media.find((item) => item.media_type === "image" && ids.has(item.variant_id));
  if (exact) return exact;
  const normalized = String(colour || "").toLowerCase();
  const keyword = normalized.includes("pink")
    ? "pink"
    : normalized.includes("blue") || normalized.includes("sky")
      ? "sky"
      : normalized.includes("amber") || normalized.includes("yellow")
        ? "amber"
        : normalized.includes("violet") || normalized.includes("purple")
          ? "violet"
          : normalized.includes("obsidian") || normalized.includes("black")
            ? "obsidian"
            : "";
  if (keyword) {
    const matched = media.find(
      (item) => item.media_type === "image" && String(item.storage_path || "").toLowerCase().includes(keyword)
    );
    if (matched) return matched;
  }
  return undefined;
}

export function FeaturedProduct({ products, shipping }) {
  const [index, setIndex] = useState(0);
  const [colourChoice, setColourChoice] = useState(null);
  const [variantChoice, setVariantChoice] = useState(null);
  const [feedback, setFeedback] = useState("");
  const [adding, setAdding] = useState(false);
  const pointer = useRef(null);
  const lastWheelChange = useRef(0);
  const sizeRef = useRef(null);
  const sizeId = useId();
  const { addToBag, cartLines, hydratedCart, isWishlisted, toggleWishlist } = useCustomer();
  const listing = products[index % (products.length || 1)];
  const detail = useQuery({
    queryKey: ["storefront-pdp", listing?.slug],
    queryFn: () => fetchProductDetail(listing.slug),
    enabled: Boolean(listing?.slug),
  });
  if (!products.length) return null;
  const product = detail.data?.product ?? listing;
  const variants = detail.data?.variants ?? [];
  const media = mergeLocalHybridGallery(product, detail.data?.media ?? [], variants);
  const colours = [...new Map(variants.map((variant) => [variant.color_name, variant.color_hex])).entries()];
  const colour = colours.some(([name]) => name === colourChoice) ? colourChoice : colours[0]?.[0];
  const colourVariants = variants.filter((variant) => variant.color_name === colour);
  const selected = colourVariants.find((variant) => variant.id === variantChoice)
    ?? (colourVariants.length === 1 && colourVariants[0].size_label === "ONE_SIZE" ? colourVariants[0] : null);
  const art = imageForColour(media, variants, colour)
    ?? media.find((item) => item.media_type === "image" && !item.variant_id);
  const listingMedia = resolveCardMediaPaths(listing);
  const image = getPublicMediaUrl(art?.storage_path || listingMedia.imagePath);
  const heroImage = image.replace(/^\/demo-assets\/sneakers-(obsidian|pink|sky|amber|violet)\.svg$/, "/demo-assets/cutout-sneakers-$1.svg");
  const accent = colours.find(([name]) => name === colour)?.[1];
  const threshold = shipping?.is_configured ? Number(shipping.free_threshold_paise) : 0;
  const canEstimate = threshold > 0 && hydratedCart.every(({ detail: line }) => line?.selling_price_paise != null);
  const subtotal = hydratedCart.reduce((sum, line) => sum + Number(line.detail?.selling_price_paise || 0) * line.qty, 0);
  const price = selected?.selling_price_paise ?? listing?.min_price_paise;
  const available = Number(selected?.available_qty || 0);
  const inBag = cartLines.find((line) => line.variant_id === selected?.id)?.qty || 0;
  const demo = product?.is_demo_data || image?.startsWith("/demo-assets/");

  function move(delta) {
    if (adding || products.length < 2) return;
    setIndex((current) => (current + delta + products.length) % products.length);
    setColourChoice(null);
    setVariantChoice(null);
    setFeedback("");
  }

  async function add() {
    if (!selected) {
      setFeedback("Choose a size to add this item.");
      sizeRef.current?.focus();
      return;
    }
    if (adding || inBag >= Math.min(available, RETAIL_MAX_LINE_QTY)) return;
    setAdding(true);
    try {
      const added = await addToBag(selected.id, 1, available, false, RETAIL_MAX_LINE_QTY);
      setFeedback(added ? "Added to your bag." : "Could not add this item. Please try again.");
    } catch {
      setFeedback("Could not add this item. Please try again.");
    } finally {
      setAdding(false);
    }
  }

  return (
    <section className="featured-product" aria-label="Featured products" style={{ "--feature-accent": /^#[0-9a-f]{6}$/i.test(accent || "") ? accent : "#f04485" }}>
      <div className="featured-product__inner">
        <div className="featured-product__stage"
          onWheel={(event) => {
            if (Math.abs(event.deltaX) <= Math.max(35, Math.abs(event.deltaY))) return;
            if (event.timeStamp - lastWheelChange.current < 500) return;
            lastWheelChange.current = event.timeStamp;
            move(event.deltaX > 0 ? 1 : -1);
          }}
          onPointerDown={(event) => { pointer.current = { x: event.clientX, y: event.clientY }; }}
          onPointerCancel={() => { pointer.current = null; }}
          onPointerUp={(event) => {
            const start = pointer.current;
            pointer.current = null;
            if (!start) return;
            const dx = event.clientX - start.x;
            if (Math.abs(dx) > 50 && Math.abs(dx) > Math.abs(event.clientY - start.y) * 1.35) move(dx < 0 ? 1 : -1);
          }}>
          <span className="featured-product__backdrop" aria-hidden="true">{product?.title || "SNEAKIN"}</span>
          {product && <CatalogueImage key={heroImage} src={heroImage} alt={art?.alt_text || listing?.image_alt || product.title}
            priority className="featured-product__image" />}
        </div>
        <div className="featured-product__details">
          <p className="featured-product__eyebrow">{demo ? "SNEAKIN Demo" : product?.brand_name || "SNEAKIN"}</p>
          <h2 key={product?.id} className="featured-product__title font-display">{product?.title}</h2>
          {demo ? <p className="featured-product__eyebrow">Demonstration catalogue</p> : null}
          {product?.subtitle && <p className="featured-product__description">{product.subtitle}</p>}
          {price != null && <p className="featured-product__price">{!selected && Number(listing?.max_price_paise) > Number(price) ? "From " : ""}{formatInrFromPaise(Number(price))}</p>}
          <div className="featured-product__fact-list">
            {[product?.material, product?.product_type_name].filter(Boolean).map((fact, i) => <span className="featured-product__fact" key={i}>{fact}</span>)}
          </div>
          {colours.length > 0 && (
            <fieldset className="featured-product__colours" disabled={adding}>
              <legend>Colour{colour ? ` · ${colour}` : ""}</legend>
              {colours.map(([name, hex]) => {
                const thumbnail = imageForColour(media, variants, name);
                return <button type="button" key={name} title={name} aria-label={name} aria-pressed={name === colour}
                  onClick={() => { setColourChoice(name); setVariantChoice(null); setFeedback(""); }}>
                  {thumbnail ? <CatalogueImage src={getPublicMediaUrl(thumbnail.storage_path)} alt="" className="featured-product__thumbnail" />
                    : <span aria-hidden="true" className="featured-product__swatch" style={{ background: /^#[0-9a-f]{6}$/i.test(hex || "") ? hex : "#666" }} />}
                </button>;
              })}
            </fieldset>
          )}
          {colourVariants.length > 0 && <div className="featured-product__size">
            <label htmlFor={sizeId}>Size</label>
            <select id={sizeId} ref={sizeRef} value={selected?.id || ""} disabled={adding} onChange={(event) => { setVariantChoice(event.target.value); setFeedback(""); }}>
              <option value="">Choose size</option>
              {colourVariants.map((variant) => <option key={variant.id} value={variant.id} disabled={Number(variant.available_qty) <= 0}>
                {variant.size_label === "ONE_SIZE" ? "One size" : variant.size_label}
                {Number(variant.available_qty) <= 0 ? " · Out of stock" : ""}
              </option>)}
            </select>
          </div>}
          {product?.size_chart && <details className="featured-product__guide">
            <summary>{product.size_chart.name || "Size guide"}</summary>
            {Array.isArray(product.size_chart.rows) && product.size_chart.rows.length > 0 && (
              <dl>
                {product.size_chart.rows.filter((row) => row.size && (row.cm || row.chest_in)).map((row, i) => (
                  <div className="flex gap-3" key={i}><dt>{row.size}</dt><dd>{row.cm ? `${row.cm} cm` : `${row.chest_in} in chest`}</dd></div>
                ))}
              </dl>
            )}
            <Link to={`/product/${listing.slug}#size-guide`}>See size measurements on the product page</Link>
          </details>}
          <div className="featured-product__action">
            {variants.length > 0 && <button type="button" className="featured-product__buy" onClick={add}
              disabled={adding || Boolean(selected && inBag >= Math.min(available, RETAIL_MAX_LINE_QTY))}>
              <ShoppingBag size={17} aria-hidden="true" /> {adding ? "Adding…" : selected && available <= 0 ? "Out of stock" : selected && inBag >= Math.min(available, RETAIL_MAX_LINE_QTY) ? "Bag limit reached" : "Add to bag"}
            </button>}
            {product?.id && <button type="button" aria-label="Save featured product to wishlist" aria-pressed={isWishlisted(product.id)}
              onClick={() => toggleWishlist(product.id, selected?.id)}><Heart size={19} aria-hidden="true" /></button>}
            <Link to={listing ? `/product/${listing.slug}` : "/shop"}>{listing ? "Product details" : "Explore the shop"}</Link>
          </div>
          <p aria-live="polite" className={feedback === "Added to your bag." ? "featured-product__added" : ""}>{feedback}</p>
          {feedback === "Added to your bag." && <Link to="/cart">View bag</Link>}
          {canEstimate && <div className="featured-product__shipping">
            <label>Free shipping progress <progress value={Math.min(subtotal, threshold)} max={threshold} /></label>
            <small>{subtotal < threshold ? `${formatInrFromPaise(threshold - subtotal)} to the threshold` : "Threshold reached"} · Before discounts; confirmed at checkout</small>
          </div>}
        </div>
        <div className="featured-product__navigation" onKeyDown={(event) => {
          if (event.key === "ArrowLeft" || event.key === "ArrowRight") {
            event.preventDefault();
            move(event.key === "ArrowLeft" ? -1 : 1);
          }
        }}>
          {products.length > 1 && <>
            <button type="button" aria-label="Previous featured product" disabled={adding} onClick={() => move(-1)}><ArrowLeft aria-hidden="true" /></button>
            <span aria-live="polite">{index % products.length + 1} / {products.length}</span>
            <button type="button" aria-label="Next featured product" disabled={adding} onClick={() => move(1)}><ArrowRight aria-hidden="true" /></button>
          </>}
          <a href="#shop-home"><ArrowDown size={16} aria-hidden="true" /> Explore the collection</a>
        </div>
      </div>
    </section>
  );
}
