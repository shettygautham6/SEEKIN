import { Link } from "react-router-dom";

export function NotFoundPage() {
  return (
    <div className="mx-auto max-w-xl px-4 py-24 text-center space-y-4">
      <p className="text-xs font-semibold uppercase tracking-[0.08em] text-[var(--strong-accent)]">404</p>
      <h1 className="font-display text-5xl font-bold uppercase text-[var(--ink)]">Page Not Found</h1>
      <p className="text-sm text-[var(--muted-text)]">
        The product or storefront route you requested does not exist or is no longer published.
      </p>
      <div className="pt-2 flex justify-center gap-3">
        <Link
          to="/"
          className="inline-flex min-h-[44px] items-center rounded-lg bg-[var(--ink)] px-5 text-sm font-semibold text-[var(--ink-inverse)]"
        >
          Back to Home
        </Link>
        <Link
          to="/shop"
          className="inline-flex min-h-[44px] items-center rounded-lg border border-[var(--control-border)] px-5 text-sm font-semibold text-[var(--ink)]"
        >
          Browse Shop
        </Link>
      </div>
    </div>
  );
}
