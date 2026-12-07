import { useEffect, useState } from "react";
import { Link } from "react-router-dom";

const storageKey = "seekin_recent_products_v1";
const validSlug = /^[a-z0-9-]{1,180}$/;

function getHistory() {
  try {
    const stored = JSON.parse(localStorage.getItem(storageKey) || "[]");
    return Array.isArray(stored)
      ? stored.filter((item) => typeof item?.slug === "string" && validSlug.test(item.slug) && typeof item.title === "string").slice(0, 6)
      : [];
  } catch {
    return [];
  }
}

export function RecentlyViewed({ slug = "", title = "" } = {}) {
  const [history] = useState(getHistory);
  const previous = slug ? history.filter((item) => item.slug !== slug) : history;

  useEffect(() => {
    if (!slug || !title) return;
    try {
      localStorage.setItem(storageKey, JSON.stringify([{ slug, title }, ...getHistory().filter((item) => item.slug !== slug)].slice(0, 6)));
    } catch {
      // Browsing still works if the browser disables local storage.
    }
  }, [slug, title]);

  if (!previous.length) return null;
  return (
    <section aria-labelledby="recently-viewed-heading" className="space-y-3">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <h2 id="recently-viewed-heading" className="font-display text-3xl font-bold uppercase">Recently viewed</h2>
        <Link to="/shop" className="text-sm font-semibold underline hover:text-[var(--strong-accent)]">Continue browsing</Link>
      </div>
      <ul className="grid grid-cols-2 gap-3 sm:grid-cols-3 lg:grid-cols-6">
        {previous.map((item) => (
          <li key={item.slug}>
            <Link
              to={`/product/${item.slug}`}
              className="flex min-h-14 items-center justify-between rounded-xl border border-[var(--subtle-border)] bg-[var(--soft-surface)] px-4 py-3 text-sm font-semibold hover:border-[var(--ink)] transition-colors"
            >
              <span className="line-clamp-2">{item.title}</span>
            </Link>
          </li>
        ))}
      </ul>
    </section>
  );
}
