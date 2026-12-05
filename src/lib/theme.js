const THEME_KEY = "seekin_admin_theme";

export function getStoredTheme() {
  if (typeof window === "undefined") return "light";
  const saved = window.localStorage.getItem(THEME_KEY);
  if (saved === "dark" || saved === "light") return saved;
  return window.matchMedia?.("(prefers-color-scheme: dark)").matches ? "dark" : "light";
}

export function applyTheme(theme) {
  const safe = theme === "dark" ? "dark" : "light";
  if (typeof document !== "undefined") {
    document.documentElement.setAttribute("data-theme", safe);
  }
  if (typeof window !== "undefined") {
    window.localStorage.setItem(THEME_KEY, safe);
  }
  return safe;
}
