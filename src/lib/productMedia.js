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

export function describeMediaFilename(filename) {
  return String(filename || "")
    .replace(/\.[^.]+$/, "")
    .replace(/[._-]+/g, " ")
    .replace(/\s+/g, " ")
    .trim();
}
