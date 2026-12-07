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

export function RecentlyViewed({ slug, title }) {
  const [history] = useState(getHistory);
  const previous = history.filter((item) => item.slug !== slug);

  useEffect(() => {
    try {
      localStorage.setItem(storageKey, JSON.stringify([{ slug, title }, ...getHistory().filter((item) => item.slug !== slug)].slice(0, 6)));
    } catch {
      // Browsing still works if the browser disables local storage.
    }
  }, [slug, title]);

  if (!previous.length) return null;
  return (
    <section aria-labelledby="recently-viewed-heading" className="space-y-3">
      <h2 id="recently-viewed-heading" className="font-display text-3xl font-bold uppercase">Recently viewed</h2>
      <ul className="flex flex-wrap gap-3">
        {previous.map((item) => (
          <li key={item.slug}>
            <Link to={`/product/${item.slug}`} className="flex min-h-11 items-center rounded-lg border border-[var(--subtle-border)] px-4 font-semibold hover:underline">{item.title}</Link>
          </li>
        ))}
      </ul>
    </section>
  );
}
