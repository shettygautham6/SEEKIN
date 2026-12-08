const MEDIA_RULES = Object.freeze({
  jpg: { mime: "image/jpeg", type: "image", maxBytes: 10 * 1024 * 1024 },
  jpeg: { mime: "image/jpeg", type: "image", maxBytes: 10 * 1024 * 1024 },
  png: { mime: "image/png", type: "image", maxBytes: 10 * 1024 * 1024 },
  webp: { mime: "image/webp", type: "image", maxBytes: 10 * 1024 * 1024 },
  avif: { mime: "image/avif", type: "image", maxBytes: 10 * 1024 * 1024 },
  mp4: { mime: "video/mp4", type: "video", maxBytes: 10 * 1024 * 1024 },
  glb: { mime: "model/gltf-binary", type: "model_3d", maxBytes: 20 * 1024 * 1024 },
  gltf: { mime: "model/gltf+json", type: "model_3d", maxBytes: 20 * 1024 * 1024 },
});

export function inspectProductMediaFile(file) {
  const extension = String(file?.name || "").split(".").pop()?.toLowerCase();
  const rule = MEDIA_RULES[extension];
  if (!rule) throw new Error("Unsupported file type. Use JPEG, PNG, WebP, AVIF, MP4, GLB, or GLTF.");
  if (!Number.isFinite(Number(file.size)) || Number(file.size) <= 0) throw new Error("The selected file is empty or unreadable.");
  if (Number(file.size) > rule.maxBytes) {
    throw new Error(`File exceeds ${rule.maxBytes / (1024 * 1024)} MB limit.`);
  }

  const mime = String(file.type || "").toLowerCase();
  if (mime && mime !== rule.mime && !(rule.type === "model_3d" && mime === "application/octet-stream")) {
    throw new Error(`The selected file extension does not match its ${mime} content type.`);
  }
  return { ...rule, extension };
}

/**
 * Inspect binary GLB (`glTF` magic 0x46546C67) or GLTF JSON structure before upload.
 */
export async function validateUploadedAssetContents(file) {
  const info = inspectProductMediaFile(file);
  if (typeof file?.slice !== "function" || typeof file?.arrayBuffer !== "function") {
    return info;
  }
  if (info.extension === "glb") {
    const header = new Uint8Array(await file.slice(0, 12).arrayBuffer());
    const magic = String.fromCharCode(header[0] || 0, header[1] || 0, header[2] || 0, header[3] || 0);
    if (magic !== "glTF") {
      throw new Error("Invalid .glb binary: missing glTF header signature.");
    }
  } else if (info.extension === "gltf") {
    try {
      const text = await file.text();
      const parsed = JSON.parse(text);
      if (!parsed?.asset?.version) {
        throw new Error("missing asset.version");
      }
    } catch {
      throw new Error("Invalid .gltf file: expected valid glTF 2.0 JSON.");
    }
  }
  return info;
}

export function describeMediaFilename(filename) {
  return String(filename || "")
    .replace(/\.[^.]+$/, "")
    .replace(/[._-]+/g, " ")
    .replace(/\s+/g, " ")
    .trim();
}

export const TARGET_GALLERY_COUNT = 6;

export const MEDIA_CLASSIFICATIONS = Object.freeze([
  { value: "genuine_licensed", label: "Genuine Licensed Photography / 3D" },
  { value: "licensed_sample_demo", label: "Licensed Sample 3D Demo (Attribution)" },
  { value: "ai_demonstration", label: "AI Demonstration (Original Design)" },
  { value: "demo_placeholder", label: "Synthetic Demo Illustration" },
]);

export function computeProductMediaStats(mediaItems = [], targetCount = TARGET_GALLERY_COUNT) {
  const list = Array.isArray(mediaItems) ? mediaItems : [];
  const images = list.filter((m) => !m?.media_type || m.media_type === "image");
  const count = images.length;
  const clamped = Math.min(targetCount, count);
  const percent = targetCount > 0 ? Math.round((clamped / targetCount) * 100) : 0;
  return {
    count,
    target: targetCount,
    missing: Math.max(0, targetCount - count),
    percent,
    status: count >= targetCount ? "complete" : count > 0 ? "partial" : "missing",
  };
}

export function computeExtendedMediaStats(mediaItems = [], targetCount = TARGET_GALLERY_COUNT) {
  const list = Array.isArray(mediaItems) ? mediaItems : [];
  return {
    ...computeProductMediaStats(list, targetCount),
    spinCount: list.filter((m) => m?.media_type === "spin_360").length,
    has3D: list.some((m) => m?.media_type === "model_3d" && m?.viewer_enabled !== false),
  };
}

export function summarizeCatalogueMediaCompletion(products = [], allMedia = [], targetCount = TARGET_GALLERY_COUNT) {
  const byProduct = new Map();
  for (const item of allMedia || []) {
    if (!item?.product_id || (item.media_type && item.media_type !== "image")) continue;
    if (!byProduct.has(item.product_id)) byProduct.set(item.product_id, []);
    byProduct.get(item.product_id).push(item);
  }
  let completeProducts = 0;
  let partialProducts = 0;
  let missingProducts = 0;
  let totalImages = 0;
  const totalProducts = products.length;
  for (const p of products) {
    const stats = computeProductMediaStats(byProduct.get(p.id) || [], targetCount);
    totalImages += Math.min(targetCount, stats.count);
    if (stats.status === "complete") completeProducts += 1;
    else if (stats.status === "partial") partialProducts += 1;
    else missingProducts += 1;
  }
  const targetImages = totalProducts * targetCount;
  const overallPercent = targetImages > 0 ? Math.round((totalImages / targetImages) * 100) : 0;
  return {
    totalProducts,
    completeProducts,
    partialProducts,
    missingProducts,
    totalImages,
    targetImages,
    overallPercent,
  };
}
