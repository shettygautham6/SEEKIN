/**
 * Verified local 1200x1200 WebP AI Demonstration assets generated for fictional SEEKIN products.
 * Served directly from `public/product-media/products/<slug>/...` when Supabase DB rows
 * still point to empty paths or legacy `/demo-assets/*.svg` illustrations.
 */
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
  "demo-seed-p-009": [
    {
      angle: "side",
      color_name: "Obsidian",
      storage_path: "/product-media/products/demo-seed-p-009/01-side.webp",
      alt_text: "Street Sneakers Series 9 (DEMO) Obsidian — Lateral side profile (AI demonstration)",
    },
  ],
});

function isLegacyOrMissingPath(path) {
  return !path || String(path).startsWith("/demo-assets/");
}

export function resolveCardMediaPaths(product) {
  if (!product) return { imagePath: "", imageAlt: "", hoverPath: "", hoverAlt: "", isAiDemo: false };
  const localSet = LOCAL_AI_MEDIA_BY_SLUG[product.slug] || [];
  if (isLegacyOrMissingPath(product.image_path) && localSet.length > 0) {
    return {
      imagePath: localSet[0].storage_path,
      imageAlt: localSet[0].alt_text,
      hoverPath: localSet[1]?.storage_path || "",
      hoverAlt: localSet[1]?.alt_text || "",
      isAiDemo: true,
    };
  }
  return {
    imagePath: product.image_path || "",
    imageAlt: product.image_alt || product.title || "",
    hoverPath: product.hover_image_path || "",
    hoverAlt: product.hover_image_alt || "",
    isAiDemo: product.image_classification === "ai_demonstration",
  };
}

export function mergeLocalHybridGallery(product, dbMedia = [], variants = []) {
  const slug = product?.slug;
  const localSet = LOCAL_AI_MEDIA_BY_SLUG[slug] || [];
  const hasRealDbImages = (dbMedia || []).some(
    (m) => m.media_type === "image" && !isLegacyOrMissingPath(m.storage_path)
  );
  if (hasRealDbImages || localSet.length === 0) {
    return dbMedia || [];
  }
  const hydratedLocal = localSet.map((item, idx) => {
    const matchedVariant = variants.find(
      (v) => v.color_name && item.color_name && v.color_name.toLowerCase() === item.color_name.toLowerCase()
    );
    return {
      id: `local-${slug}-${idx}`,
      variant_id: matchedVariant?.id || null,
      color_name: item.color_name || null,
      media_type: "image",
      storage_path: item.storage_path,
      alt_text: item.alt_text,
      is_primary: idx === 0,
      sort_order: idx,
      angle: item.angle,
      asset_classification: "ai_demonstration",
      metadata_json: {
        asset_classification: "ai_demonstration",
        angle: item.angle,
        color_name: item.color_name || null,
      },
    };
  });
  const matchedVariantIds = new Set(hydratedLocal.map((h) => h.variant_id).filter(Boolean));
  const preservedDbMedia = (dbMedia || []).filter(
    (m) => m.media_type !== "image" || (m.variant_id && !matchedVariantIds.has(m.variant_id))
  );
  return [...hydratedLocal, ...preservedDbMedia];
}
