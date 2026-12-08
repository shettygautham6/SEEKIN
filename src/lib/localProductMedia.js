import { STUDIO_DEMO_HOTSPOTS } from "./web3d.js";

/**
 * Verified local 1200x1200 WebP AI Demonstration & CC-BY 4.0 3D Studio assets.
 * Served directly from `public/product-media/products/<slug>/...` when Supabase DB rows
 * still point to empty paths or legacy `/demo-assets/*.svg` illustrations.
 */
const makeStudioGallery = (variantKey, colorName) => [
  {
    angle: "side",
    color_name: colorName,
    storage_path: `/product-media/products/seekin-3d-studio-demo/${variantKey}/gallery/01-side.webp`,
    alt_text: `SEEKIN Studio Runner 3D Lab (${colorName}) — Lateral side profile (CC-BY 4.0 Studio Render)`,
  },
  {
    angle: "three-quarter",
    color_name: colorName,
    storage_path: `/product-media/products/seekin-3d-studio-demo/${variantKey}/gallery/02-three-quarter.webp`,
    alt_text: `SEEKIN Studio Runner 3D Lab (${colorName}) — Front three-quarter view (CC-BY 4.0 Studio Render)`,
  },
  {
    angle: "opposite-side",
    color_name: colorName,
    storage_path: `/product-media/products/seekin-3d-studio-demo/${variantKey}/gallery/03-opposite-side.webp`,
    alt_text: `SEEKIN Studio Runner 3D Lab (${colorName}) — Medial side profile (CC-BY 4.0 Studio Render)`,
  },
  {
    angle: "rear",
    color_name: colorName,
    storage_path: `/product-media/products/seekin-3d-studio-demo/${variantKey}/gallery/04-rear.webp`,
    alt_text: `SEEKIN Studio Runner 3D Lab (${colorName}) — Rear heel view (CC-BY 4.0 Studio Render)`,
  },
  {
    angle: "top",
    color_name: colorName,
    storage_path: `/product-media/products/seekin-3d-studio-demo/${variantKey}/gallery/05-top.webp`,
    alt_text: `SEEKIN Studio Runner 3D Lab (${colorName}) — Top-down view (CC-BY 4.0 Studio Render)`,
  },
  {
    angle: "outsole",
    color_name: colorName,
    storage_path: `/product-media/products/seekin-3d-studio-demo/${variantKey}/gallery/06-outsole.webp`,
    alt_text: `SEEKIN Studio Runner 3D Lab (${colorName}) — Outsole tread view (CC-BY 4.0 Studio Render)`,
  },
];

const makeSpinSequence = (variantKey, colorName, frameCount) =>
  Array.from({ length: frameCount }, (_, idx) => {
    const num = String(idx + 1).padStart(2, "0");
    const deg = Math.round((idx / frameCount) * 360);
    return {
      color_name: colorName,
      frame_index: idx,
      storage_path: `/product-media/products/seekin-3d-studio-demo/${variantKey}/spin/frame-${num}.webp`,
      alt_text: `SEEKIN Studio Runner 3D Lab (${colorName}) — 360° frame ${idx + 1}/${frameCount} (${deg}°)`,
    };
  });

export const LOCAL_AI_MEDIA_BY_SLUG = Object.freeze({
  "seekin-apex-runner-demo": [
    {
      angle: "side",
      color_name: "Obsidian",
      storage_path: "/product-media/products/seekin-apex-runner-demo/01-side.webp",
      alt_text: "SEEKIN Apex Runner (DEMO) Obsidian — Lateral side profile (AI demonstration)",
    },
    {
      angle: "three-quarter",
      color_name: "Obsidian",
      storage_path: "/product-media/products/seekin-apex-runner-demo/02-three-quarter.webp",
      alt_text: "SEEKIN Apex Runner (DEMO) Obsidian — Front three-quarter view (AI demonstration)",
    },
    {
      angle: "opposite-side",
      color_name: "Obsidian",
      storage_path: "/product-media/products/seekin-apex-runner-demo/03-opposite-side.webp",
      alt_text: "SEEKIN Apex Runner (DEMO) Obsidian — Medial side profile (AI demonstration)",
    },
    {
      angle: "rear",
      color_name: "Obsidian",
      storage_path: "/product-media/products/seekin-apex-runner-demo/04-rear.webp",
      alt_text: "SEEKIN Apex Runner (DEMO) Obsidian — Rear heel view (AI demonstration)",
    },
    {
      angle: "top",
      color_name: "Obsidian",
      storage_path: "/product-media/products/seekin-apex-runner-demo/05-top.webp",
      alt_text: "SEEKIN Apex Runner (DEMO) Obsidian — Top-down view (AI demonstration)",
    },
    {
      angle: "outsole",
      color_name: "Obsidian",
      storage_path: "/product-media/products/seekin-apex-runner-demo/06-outsole.webp",
      alt_text: "SEEKIN Apex Runner (DEMO) Obsidian — Outsole tread view (AI demonstration)",
    },
  ],
  "seekin-3d-studio-demo": [
    ...makeStudioGallery("midnight", "Midnight"),
    ...makeStudioGallery("street", "Street"),
    ...makeStudioGallery("beach", "Beach"),
  ],
  "demo-seed-p-001": [
    {
      angle: "side",
      color_name: "Sky Pulse",
      storage_path: "/product-media/products/demo-seed-p-001/01-side.webp",
      alt_text: "Velocity Sneakers Series 1 (DEMO) Sky Pulse — Lateral side profile (AI demonstration)",
    },
  ],
  "demo-seed-p-002": [
    {
      angle: "side",
      color_name: "Solar Amber",
      storage_path: "/product-media/products/demo-seed-p-002/01-side.webp",
      alt_text: "Pulse Sneakers Series 2 (DEMO) Solar Amber — Lateral side profile (AI demonstration)",
    },
  ],
  "demo-seed-p-003": [
    {
      angle: "side",
      color_name: "Ultraviolet",
      storage_path: "/product-media/products/demo-seed-p-003/01-side.webp",
      alt_text: "Strider Sneakers Series 3 (DEMO) Ultraviolet — Lateral side profile (AI demonstration)",
    },
  ],
  "demo-seed-p-004": [
    {
      angle: "side",
      color_name: "Obsidian",
      storage_path: "/product-media/products/demo-seed-p-004/01-side.webp",
      alt_text: "Apex Sneakers Series 4 (DEMO) Obsidian — Lateral side profile (AI demonstration)",
    },
  ],
  "demo-seed-p-005": [
    {
      angle: "side",
      color_name: "Energy Pink",
      storage_path: "/product-media/products/demo-seed-p-005/01-side.webp",
      alt_text: "Terra Sneakers Series 5 (DEMO) Energy Pink — Lateral side profile (AI demonstration)",
    },
  ],
  "demo-seed-p-006": [
    {
      angle: "side",
      color_name: "Sky Pulse",
      storage_path: "/product-media/products/demo-seed-p-006/01-side.webp",
      alt_text: "Aero Sneakers Series 6 (DEMO) Sky Pulse — Lateral side profile (AI demonstration)",
    },
  ],
  "demo-seed-p-007": [
    {
      angle: "side",
      color_name: "Solar Amber",
      storage_path: "/product-media/products/demo-seed-p-007/01-side.webp",
      alt_text: "Court Sneakers Series 7 (DEMO) Solar Amber — Lateral side profile (AI demonstration)",
    },
  ],
  "demo-seed-p-008": [
    {
      angle: "side",
      color_name: "Ultraviolet",
      storage_path: "/product-media/products/demo-seed-p-008/01-side.webp",
      alt_text: "Cloud Sneakers Series 8 (DEMO) Ultraviolet — Lateral side profile (AI demonstration)",
    },
  ],
  "demo-seed-p-009": [
    {
      angle: "side",
      color_name: "Obsidian",
      storage_path: "/product-media/products/demo-seed-p-009/01-side.webp",
      alt_text: "Street Sneakers Series 9 (DEMO) Obsidian — Lateral side profile (AI demonstration)",
    },
  ],
  "demo-seed-p-010": [
    {
      angle: "side",
      color_name: "Energy Pink",
      storage_path: "/product-media/products/demo-seed-p-010/01-side.webp",
      alt_text: "Kinetic Sneakers Series 10 (DEMO) Energy Pink — Lateral side profile (AI demonstration)",
    },
  ],
  "demo-seed-p-011": [
    {
      angle: "side",
      color_name: "Sky Pulse",
      storage_path: "/product-media/products/demo-seed-p-011/01-side.webp",
      alt_text: "Velocity Sneakers Series 11 (DEMO) Sky Pulse — Lateral side profile (AI demonstration)",
    },
  ],
  "demo-seed-p-012": [
    {
      angle: "side",
      color_name: "Solar Amber",
      storage_path: "/product-media/products/demo-seed-p-012/01-side.webp",
      alt_text: "Pulse Sneakers Series 12 (DEMO) Solar Amber — Lateral side profile (AI demonstration)",
    },
  ],
  "demo-seed-p-013": [
    {
      angle: "side",
      color_name: "Ultraviolet",
      storage_path: "/product-media/products/demo-seed-p-013/01-side.webp",
      alt_text: "Strider Sneakers Series 13 (DEMO) Ultraviolet — Lateral side profile (AI demonstration)",
    },
  ],
  "demo-seed-p-014": [
    {
      angle: "side",
      color_name: "Obsidian",
      storage_path: "/product-media/products/demo-seed-p-014/01-side.webp",
      alt_text: "Apex Sneakers Series 14 (DEMO) Obsidian — Lateral side profile (AI demonstration)",
    },
  ],
  "demo-seed-p-015": [
    {
      angle: "side",
      color_name: "Energy Pink",
      storage_path: "/product-media/products/demo-seed-p-015/01-side.webp",
      alt_text: "Terra Sneakers Series 15 (DEMO) Energy Pink — Lateral side profile (AI demonstration)",
    },
  ],
  "demo-seed-p-016": [
    {
      angle: "side",
      color_name: "Sky Pulse",
      storage_path: "/product-media/products/demo-seed-p-016/01-side.webp",
      alt_text: "Aero Sneakers Series 16 (DEMO) Sky Pulse — Lateral side profile (AI demonstration)",
    },
  ],
  "demo-seed-p-017": [
    {
      angle: "side",
      color_name: "Solar Amber",
      storage_path: "/product-media/products/demo-seed-p-017/01-side.webp",
      alt_text: "Court Sneakers Series 17 (DEMO) Solar Amber — Lateral side profile (AI demonstration)",
    },
  ],
  "demo-seed-p-018": [
    {
      angle: "side",
      color_name: "Ultraviolet",
      storage_path: "/product-media/products/demo-seed-p-018/01-side.webp",
      alt_text: "Cloud Sneakers Series 18 (DEMO) Ultraviolet — Lateral side profile (AI demonstration)",
    },
  ],
  "demo-seed-p-036": [
    {
      angle: "side",
      color_name: null,
      asset_classification: "genuine_licensed",
      storage_path: "/product-media/products/demo-seed-p-036/01-side.webp",
      alt_text: "adidas Samba OG (B75806) Cloud White / Core Black / Gum — Lateral side profile (CC0 1.0 Public Domain)",
    },
  ],
  "demo-seed-p-048": [
    {
      angle: "side",
      color_name: null,
      asset_classification: "genuine_licensed",
      storage_path: "/product-media/products/demo-seed-p-048/01-side.webp",
      alt_text: "New Balance 574 Core (ML574EVG) Grey / White — Lateral side profile (CC0 1.0 Public Domain)",
    },
  ],
  "demo-seed-p-079": [
    {
      angle: "front",
      color_name: "Obsidian",
      storage_path: "/product-media/products/demo-seed-p-079/01-front.webp",
      alt_text: "Street T Shirts Series 79 (DEMO) Obsidian — Front studio view (AI demonstration)",
    },
  ],
  "demo-seed-p-088": [
    {
      angle: "front",
      color_name: "Ultraviolet",
      storage_path: "/product-media/products/demo-seed-p-088/01-front.webp",
      alt_text: "Cloud Accessories Series 88 (DEMO) Technical Ripstop Crossbody Bag — Front studio view (AI demonstration)",
    },
  ],
  "demo-seed-p-097": [
    {
      angle: "front",
      color_name: "Solar Amber",
      storage_path: "/product-media/products/demo-seed-p-097/01-front.webp",
      alt_text: "Court Accessories Series 97 (DEMO) Ribbed Performance Crew Socks — Front studio view (AI demonstration)",
    },
  ],
  "seekin-pro-laces-demo": [
    {
      angle: "front",
      color_name: "White",
      storage_path: "/product-media/products/seekin-pro-laces-demo/01-front.webp",
      alt_text: "SEEKIN Reflective Laces (DEMO) White — Coiled studio view (AI demonstration)",
    },
  ],
  "care-seekin-essential-cleaning-kit": [
    {
      angle: "side",
      color_name: null,
      storage_path: "/product-media/products/accessories-gear/care-seekin-essential-cleaning-kit/01-primary.webp",
      alt_text: "SEEKIN Essential Sneaker Cleaning Kit — Studio view (AI demonstration)",
    },
  ],
  "care-seekin-magnetic-shoe-storage-box": [
    {
      angle: "three-quarter",
      color_name: null,
      storage_path: "/product-media/products/accessories-gear/care-seekin-magnetic-shoe-storage-box/01-primary.webp",
      alt_text: "SEEKIN Clear Magnetic Drop-Front Shoe Storage Box — Studio view (AI demonstration)",
    },
  ],
  "kids-tee-seekin-kinetic-oversized": [
    {
      angle: "front",
      color_name: null,
      storage_path: "/product-media/products/kids-tshirts/kids-tee-seekin-kinetic-oversized/01-primary.webp",
      alt_text: "SEEKIN Kids Kinetic Sneaker Illustration Oversized Tee — Studio flat-lay (AI demonstration)",
    },
  ],
  "men-tee-seekin-oversized-tech-mesh": [
    {
      angle: "front",
      color_name: null,
      storage_path: "/product-media/products/men-tshirts/men-tee-seekin-oversized-tech-mesh/01-primary.webp",
      alt_text: "SEEKIN Men's Oversized Tech-Mesh Training T-Shirt — Studio view (AI demonstration)",
    },
  ],
});

export const LOCAL_3D_DEMO_CONFIG = Object.freeze({
  "seekin-3d-studio-demo": {
    modelSrc: "/models/seekin-studio-sneaker-demo.glb",
    attributionText: "3D Model: © 2021 Shopify (Khronos glTF-Sample-Assets • MaterialsVariantsShoe) — CC-BY 4.0 Technical Demo",
    defaultCameraOrbit: "35deg 75deg 105%",
    autoRotate: true,
    hotspots: STUDIO_DEMO_HOTSPOTS,
    variantsMap: {
      Midnight: { glbVariant: "midnight", spinFrames: makeSpinSequence("midnight", "Midnight", 24) },
      Street: { glbVariant: "street", spinFrames: makeSpinSequence("street", "Street", 12) },
      Beach: { glbVariant: "beach", spinFrames: makeSpinSequence("beach", "Beach", 12) },
    },
  },
});

export function buildLocal3DShowcaseFallback(slug) {
  if (slug !== "seekin-3d-studio-demo") return null;
  const demoVariants = [
    ["Midnight", "#1D73C4"],
    ["Street", "#F04485"],
    ["Beach", "#C89598"],
  ].flatMap(([colorName, colorHex], cIdx) =>
    ["UK 7", "UK 8", "UK 9", "UK 10"].map((sizeLabel, sIdx) => ({
      id: `local-3d-var-${cIdx}-${sIdx}`,
      sku: `SKN-3DLAB-${colorName.toUpperCase()}-${sizeLabel.replace(/\s+/g, "")}`,
      canonical_option_key: `${sizeLabel}|${colorName}`,
      size_label: sizeLabel,
      size_system: "UK",
      color_name: colorName,
      color_hex: colorHex,
      mrp_paise: 799900,
      selling_price_paise: 649900,
      available_qty: 18,
    }))
  );

  return {
    isLocalPreviewOnly: true,
    product: {
      id: "local-seekin-3d-studio-demo",
      slug: "seekin-3d-studio-demo",
      title: "SEEKIN Studio Runner 3D Lab (CC-BY Demo)",
      subtitle: "Interactive 3D GLB + 24/12-Frame 360° Technical Demonstration",
      description:
        "Technical showcase pairing a Draco + WebP compressed glTF 2.0 sneaker model (KHR_materials_variants) with matching ordered 360-degree photographic sequences and 6-angle studio views across Midnight, Street, and Beach colourways.",
      department: "unisex",
      material: "Breathable Open-Cell Knit + Sculpted Foam Midsole",
      style_code: "SKN-3DLAB-001",
      gender_target: "unisex",
      specifications_json: {
        asset_license: "CC-BY 4.0 (© 2021 Shopify)",
        model_format: "GLB 2.0 (Draco + WebP, 485 KB)",
        spin_sequences: "Midnight (24f), Street (12f), Beach (12f)",
        interactive_variants: "Midnight, Street, Beach",
      },
      is_demo_data: true,
      brand_name: "SEEKIN",
      brand_slug: "seekin",
      product_type_name: "Sneakers",
      product_type_slug: "sneakers",
      requires_shoe_size: true,
      size_chart: null,
      categories: [{ name: "Sneakers", slug: "sneakers" }],
      activities: [{ name: "Running", slug: "running" }],
    },
    media: [],
    variants: demoVariants,
    wholesale_tiers: [],
    reviews: [],
    rating_summary: { avg_rating: 0, review_count: 0 },
    related_products: [],
  };
}

function isLegacyOrMissingPath(path) {
  return !path || String(path).startsWith("/demo-assets/");
}

export function resolveCardMediaPaths(product) {
  if (!product) return { imagePath: "", imageAlt: "", hoverPath: "", hoverAlt: "", isAiDemo: false };
  const localSet = LOCAL_AI_MEDIA_BY_SLUG[product.slug] || [];
  if (isLegacyOrMissingPath(product.image_path) && localSet.length > 0) {
    const primaryClass = localSet[0].asset_classification || "ai_demonstration";
    return {
      imagePath: localSet[0].storage_path,
      imageAlt: localSet[0].alt_text,
      hoverPath: localSet[1]?.storage_path || "",
      hoverAlt: localSet[1]?.alt_text || "",
      isAiDemo: primaryClass === "ai_demonstration" || primaryClass === "licensed_sample_demo",
    };
  }
  const isThirdPartyBrand = Boolean(product.brand_slug && product.brand_slug !== "seekin");
  if (isThirdPartyBrand && String(product.image_path || "").startsWith("/demo-assets/")) {
    return { imagePath: "", imageAlt: product.title || "", hoverPath: "", hoverAlt: "", isAiDemo: false };
  }
  return {
    imagePath: product.image_path || "",
    imageAlt: product.image_alt || product.title || "",
    hoverPath: product.hover_image_path || "",
    hoverAlt: product.hover_image_alt || "",
    isAiDemo:
      product.image_classification === "ai_demonstration" ||
      product.image_classification === "licensed_sample_demo",
  };
}

export function mergeLocalHybridGallery(product, dbMedia = [], variants = []) {
  const slug = product?.slug;
  const localSet = LOCAL_AI_MEDIA_BY_SLUG[slug] || [];
  const demo3d = LOCAL_3D_DEMO_CONFIG[slug];
  const isThirdPartyBrand = Boolean(product?.brand_slug && product.brand_slug !== "seekin");
  const eligibleDbMedia = isThirdPartyBrand
    ? (dbMedia || []).filter((item) => !(item.media_type === "image" && isLegacyOrMissingPath(item.storage_path)))
    : dbMedia || [];

  const hasRealDbImages = eligibleDbMedia.some(
    (m) => m.media_type === "image" && !isLegacyOrMissingPath(m.storage_path)
  );
  const hasDb3d = eligibleDbMedia.some((m) => m.media_type === "model_3d");
  const hasDbSpin = eligibleDbMedia.some((m) => m.media_type === "spin_360");

  const classification = demo3d ? "licensed_sample_demo" : "ai_demonstration";

  const hydratedImages =
    !hasRealDbImages && localSet.length > 0
      ? localSet.map((item, idx) => {
          const itemClass = item.asset_classification || classification;
          const matchedVariant = item.color_name
            ? variants.find(
                (v) => v.color_name && v.color_name.toLowerCase() === item.color_name.toLowerCase()
              )
            : null;
          return {
            id: `local-${slug}-img-${idx}`,
            variant_id: matchedVariant?.id || null,
            color_name: item.color_name || null,
            media_type: "image",
            storage_path: item.storage_path,
            alt_text: item.alt_text,
            is_primary: idx === 0,
            sort_order: idx,
            angle: item.angle,
            asset_classification: itemClass,
            metadata_json: {
              asset_classification: itemClass,
              angle: item.angle,
              color_name: item.color_name || null,
            },
          };
        })
      : [];

  const hydrated3d =
    !hasDb3d && demo3d
      ? Object.entries(demo3d.variantsMap).map(([colorName, cfg], idx) => {
          const matchedVariant = variants.find(
            (v) => v.color_name && v.color_name.toLowerCase() === colorName.toLowerCase()
          );
          return {
            id: `local-${slug}-3d-${cfg.glbVariant}`,
            variant_id: matchedVariant?.id || null,
            color_name: colorName,
            media_type: "model_3d",
            storage_path: demo3d.modelSrc,
            alt_text: `${product?.title || "SEEKIN 3D Studio Demo"} interactive 3D model (${colorName})`,
            is_primary: idx === 0,
            sort_order: idx,
            viewer_enabled: true,
            default_camera_orbit: demo3d.defaultCameraOrbit,
            auto_rotate: demo3d.autoRotate,
            material_variant_name: cfg.glbVariant,
            attribution_text: demo3d.attributionText,
            hotspots_json: demo3d.hotspots,
            asset_classification: "licensed_sample_demo",
            metadata_json: {
              asset_classification: "licensed_sample_demo",
              material_variant_name: cfg.glbVariant,
              color_name: colorName,
              attribution_text: demo3d.attributionText,
            },
          };
        })
      : [];

  const hydratedSpin =
    !hasDbSpin && demo3d
      ? Object.entries(demo3d.variantsMap).flatMap(([colorName, cfg]) => {
          const matchedVariant = variants.find(
            (v) => v.color_name && v.color_name.toLowerCase() === colorName.toLowerCase()
          );
          return cfg.spinFrames.map((f, fIdx) => ({
            id: `local-${slug}-spin-${cfg.glbVariant}-${fIdx}`,
            variant_id: matchedVariant?.id || null,
            color_name: colorName,
            media_type: "spin_360",
            storage_path: f.storage_path,
            alt_text: f.alt_text,
            is_primary: fIdx === 0,
            sort_order: fIdx,
            asset_classification: "licensed_sample_demo",
            metadata_json: {
              asset_classification: "licensed_sample_demo",
              color_name: colorName,
              frame_index: fIdx,
            },
          }));
        })
      : [];

  if (hydratedImages.length === 0 && hydrated3d.length === 0 && hydratedSpin.length === 0) {
    return eligibleDbMedia;
  }

  const matchedImageVariantIds = new Set(hydratedImages.map((h) => h.variant_id).filter(Boolean));
  const preservedDbMedia = eligibleDbMedia.filter(
    (m) =>
      !(hydratedImages.length > 0 && m.media_type === "image" && (!m.variant_id || matchedImageVariantIds.has(m.variant_id)))
  );

  return [...hydratedImages, ...hydrated3d, ...hydratedSpin, ...preservedDbMedia];
}
