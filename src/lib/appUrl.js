/**
 * Resolves the canonical public website URL using VITE_APP_URL in deployed builds,
 * cleanly falling back to window.location.origin in local dev/tests.
 */
export function getCanonicalAppUrl(env = import.meta.env, win = typeof window !== "undefined" ? window : null) {
  const configured = String(env?.VITE_APP_URL || "").trim().replace(/\/+$/, "");
  if (
    /^https?:\/\/[a-z0-9.-]+(:\d+)?$/i.test(configured) &&
    !configured.includes("your-domain") &&
    !configured.includes("example.")
  ) {
    return configured;
  }
  const origin = String(win?.location?.origin || "").trim().replace(/\/+$/, "");
  return origin;
}

export function buildAppUrl(path = "/", env = import.meta.env, win = typeof window !== "undefined" ? window : null) {
  const normalizedPath = path.startsWith("/") ? path : `/${path}`;
  const base = getCanonicalAppUrl(env, win);
  return base ? `${base}${normalizedPath}` : normalizedPath;
}
