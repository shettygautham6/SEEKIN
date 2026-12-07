import { isSupabaseConfigured, supabase } from "../lib/supabase.js";

export function formatDbError(err) {
  if (!err) return "Unknown error";
  const msg = err.message || String(err);
  if (msg.includes("Could not find the table") || msg.includes("schema cache") || err.code === "PGRST205") {
    return "Database tables not found yet. Run database_setup.sql in Supabase SQL Editor (A3) first.";
  }
  if (msg.includes("MFA verification (aal2) required")) {
    return "TOTP MFA (aal2) verification is required for this write operation. Complete MFA verification first.";
  }
  if (msg.includes("row-level security")) {
    return "Access denied by Supabase Row Level Security (missing permission or MFA aal2).";
  }
  return msg;
}

export function requireClient() {
  if (!isSupabaseConfigured || !supabase) {
    throw new Error("Supabase is not configured. Set VITE_SUPABASE_URL and VITE_SUPABASE_PUBLISHABLE_KEY in .env.local.");
  }
  return supabase;
}

export async function runQuery(builderPromise) {
  const { data, error } = await builderPromise;
  if (error) throw new Error(formatDbError(error));
  return data;
}

export async function callRpc(fnName, params = {}) {
  const sb = requireClient();
  const { data, error } = await sb.rpc(fnName, params);
  if (error) throw new Error(formatDbError(error));
  return data;
}

export async function fetchMyAdminAccess() {
  return callRpc("admin_get_my_access");
}

export async function confirmStoreSettings(payload) {
  return callRpc("admin_confirm_store_settings", { p_payload: payload });
}

const ALLOWED_MEDIA_MIME = new Set([
  "image/jpeg",
  "image/png",
  "image/webp",
  "image/avif",
  "video/mp4",
  "model/gltf-binary",
  "model/gltf+json",
  "application/octet-stream",
]);
const ALLOWED_EXT = /\.(jpe?g|png|webp|avif|mp4|glb|gltf)$/i;
const MAX_MEDIA_BYTES = 10 * 1024 * 1024;
const MAX_MODEL_BYTES = 20 * 1024 * 1024;

export async function uploadProductMediaFile(productId, file) {
  const sb = requireClient();
  const isModel = /\.(glb|gltf)$/i.test(file.name) || file.type.startsWith("model/");
  if (!ALLOWED_MEDIA_MIME.has(file.type) && !ALLOWED_EXT.test(file.name)) {
    throw new Error("Unsupported file type. Allowed: JPEG, PNG, WebP, AVIF, MP4, GLB, GLTF.");
  }
  const limit = isModel ? MAX_MODEL_BYTES : MAX_MEDIA_BYTES;
  if (file.size > limit) {
    throw new Error(`File exceeds ${isModel ? "20 MB" : "10 MB"} limit.`);
  }
  const safeName = file.name.replace(/[^a-zA-Z0-9._-]/g, "_");
  const path = `products/${productId}/${Date.now()}-${safeName}`;
  const { error } = await sb.storage.from("product-media").upload(path, file, {
    contentType: file.type || (file.name.endsWith(".glb") ? "model/gltf-binary" : "model/gltf+json"),
    upsert: false,
  });
  if (error) throw new Error(formatDbError(error));
  return path;
}

export function getPublicMediaUrl(storagePath) {
  if (!storagePath) return "";
  if (storagePath.startsWith("https://") || storagePath.startsWith("/")) return storagePath;
  if (!supabase) return "";
  const { data } = supabase.storage.from("product-media").getPublicUrl(storagePath);
  return data?.publicUrl || "";
}

export async function getPrivateSignedUrl(storagePath, expiresSec = 300) {
  const sb = requireClient();
  const { data, error } = await sb.storage.from("private-documents").createSignedUrl(storagePath, expiresSec);
  if (error) throw new Error(formatDbError(error));
  return data.signedUrl;
}

export async function removeProductMediaObject(storagePath) {
  const sb = requireClient();
  const { error } = await sb.storage.from("product-media").remove([storagePath]);
  if (error) throw new Error(formatDbError(error));
}
