import { ChevronRight, Home } from "lucide-react";
import { Link } from "react-router-dom";

/**
 * Accessible breadcrumb trail for storefront sub-pages.
 */
export function Breadcrumbs({ items = [], className = "" }) {
  if (!items.length) return null;

  return (
    <nav aria-label="Breadcrumb" className={`mx-auto max-w-[1440px] px-4 md:px-8 lg:px-12 pt-4 ${className}`}>
      <ol className="flex flex-wrap items-center gap-1.5 text-xs text-[var(--muted-text)]">
        <li>
          <Link to="/" className="inline-flex min-h-[32px] items-center gap-1 hover:text-[var(--ink)] hover:underline">
            <Home className="h-3.5 w-3.5" aria-hidden="true" />
            <span>Home</span>
          </Link>
        </li>
        {items.map((item, idx) => {
          const isLast = idx === items.length - 1;
          return (
            <li key={`${item.label}-${idx}`} className="inline-flex items-center gap-1.5">
              <ChevronRight className="h-3.5 w-3.5 opacity-60" aria-hidden="true" />
              {isLast || !item.to ? (
                <span aria-current={isLast ? "page" : undefined} className="font-semibold text-[var(--ink)] capitalize">
                  {item.label}
                </span>
              ) : (
                <Link to={item.to} className="hover:text-[var(--ink)] hover:underline capitalize">
                  {item.label}
                </Link>
              )}
            </li>
          );
        })}
      </ol>
    </nav>
  );
}
