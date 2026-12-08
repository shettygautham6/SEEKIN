import { useEffect, useRef, useState } from "react";
import { Link, NavLink, Outlet, useLocation, useNavigate } from "react-router-dom";
import { useQuery } from "@tanstack/react-query";
import { GitCompareArrows, Moon, Sun, X } from "lucide-react";
import { SeekinLogo } from "../components/ui/SeekinLogo.jsx";
import { BrutalistFooter, BrutalistHeader } from "../components/storefront/BrutalistChrome.jsx";
import { CartDrawer } from "../components/storefront/CartDrawer.jsx";
import { CatalogueImage } from "../components/storefront/CatalogueImage.jsx";
import { Breadcrumbs } from "../components/storefront/Breadcrumbs.jsx";
import { applyTheme, getStoredTheme } from "../lib/theme.js";
import { SUPPORTED_LOCALES, useLocale } from "../lib/i18n.js";
import { formatInrFromPaise } from "../lib/money.js";
import { resolveProductImage } from "../lib/storefrontHelpers.js";
import { resolveCardMediaPaths } from "../lib/localProductMedia.js";
import {
  TRENDING_SEARCH_TERMS,
  clearRecentSearches,
  fuzzyMatchScore,
  getRecentSearches,
  highlightMatchSegments,
  saveRecentSearch,
} from "../lib/storefrontDiscovery.js";
import { browseProducts, fetchHomePayload } from "../services/storefrontApi.js";
import { useAuth } from "./AuthContext.jsx";
import { useCustomer } from "./CustomerContext.jsx";

function buildBreadcrumbs(pathname, search) {
  if (!pathname || pathname === "/" || pathname.startsWith("/product/")) return [];
  if (pathname === "/shop" || pathname === "/search") {
    const q = new URLSearchParams(search).get("q");
    return q ? [{ label: "Shop All", to: "/shop" }, { label: `Search: ${q}` }] : [{ label: "Shop All" }];
  }
  const routePrefix = [
    ["/departments/", "Department"],
    ["/brands/", "Brand"],
    ["/categories/", "Category"],
    ["/activities/", "Lifestyle"],
    ["/collections/", "Collection"],
  ].find(([prefix]) => pathname.startsWith(prefix));
  if (routePrefix) {
    const raw = pathname.slice(routePrefix[0].length).split("/")[0];
    return [{ label: "Shop All", to: "/shop" }, { label: decodeURIComponent(raw || "All").replace(/-/g, " ") }];
  }
  if (pathname === "/offers") return [{ label: "Offers & Seasonal Drops" }];
  if (pathname === "/compare") return [{ label: "Shop All", to: "/shop" }, { label: "Compare Sneakers" }];
  if (pathname === "/sneaker-guide") return [{ label: "Sneaker Reference Guide" }];
  if (pathname === "/cart") return [{ label: "Shopping Bag" }];
  if (pathname === "/wishlist") return [{ label: "Wishlist" }];
  if (pathname === "/checkout") return [{ label: "Shopping Bag", to: "/cart" }, { label: "Checkout" }];
  if (pathname === "/track-order") return [{ label: "Track Order" }];
  if (pathname === "/help") return [{ label: "Help & Policies" }];
  if (pathname.startsWith("/policies/")) return [{ label: "Help & Policies", to: "/help" }, { label: pathname.slice(10).replace(/_/g, " ") }];
  if (pathname.startsWith("/account/")) {
    const leaf = pathname.slice("/account/".length).split("/")[0];
    const map = { orders: "My Orders", notifications: "Stock Alerts", addresses: "Addresses", profile: "Profile" };
    return [{ label: "Account", to: "/account/orders" }, { label: map[leaf] || leaf }];
  }
  return [];
}

async function fetchSearchSuggestionCatalogue() {
  const pageSize = 48;
  const firstPage = await browseProducts({ page: 1, page_size: pageSize });
  const total = Number(firstPage?.total_count ?? firstPage?.total ?? firstPage?.items?.length ?? 0);
  const pageCount = Math.min(20, Math.max(1, Math.ceil(total / pageSize)));
  if (pageCount === 1) return firstPage;

  const otherPages = await Promise.all(
    Array.from({ length: pageCount - 1 }, (_, index) => browseProducts({ page: index + 2, page_size: pageSize }))
  );
  return { ...firstPage, items: [...(firstPage.items || []), ...otherPages.flatMap((page) => page?.items || [])] };
}

export function StorefrontLayout() {
  const auth = useAuth();
  const { bagCount, wishlistCount, compareIds = [], setCartOpen } = useCustomer();
  const { locale, setLocale, t } = useLocale();
  const navigate = useNavigate();
  const location = useLocation();

  const [theme, setTheme] = useState(() => getStoredTheme());
  const [mobileOpen, setMobileOpen] = useState(false);
  const [searchOpen, setSearchOpen] = useState(false);
  const currentRoute = `${location.pathname}${location.search}`;
  const [menuState, setMenuState] = useState({ type: null, route: "" });
  const megaOpen = menuState.type === "mega" && menuState.route === currentRoute;
  const accountOpen = menuState.type === "account" && menuState.route === currentRoute;
  function updateMenu(type, val) {
    setMenuState((prev) => {
      const openNow = prev.type === type && prev.route === currentRoute;
      const next = typeof val === "function" ? val(openNow) : Boolean(val);
      return next ? { type, route: currentRoute } : { type: null, route: "" };
    });
  }
  const setMegaOpen = (val) => updateMenu("mega", val);
  const setAccountOpen = (val) => updateMenu("account", val);
  const [searchText, setSearchText] = useState("");
  const [debouncedQ, setDebouncedQ] = useState("");
  const [recentSearches, setRecentSearches] = useState(() => getRecentSearches());
  const headerRef = useRef(null);
  const searchTrigger = useRef(null);
  const menuTrigger = useRef(null);
  const suggestions = useRef(null);

  useEffect(() => {
    applyTheme(theme);
  }, [theme]);

  useEffect(() => {
    const timer = setTimeout(() => setDebouncedQ(searchText.trim()), 240);
    return () => clearTimeout(timer);
  }, [searchText]);

  useEffect(() => {
    if (!searchOpen && !mobileOpen && !megaOpen && !accountOpen) return;
    function onKey(e) {
      if (e.key === "Escape") {
        setSearchOpen(false);
        setMobileOpen(false);
        setMenuState({ type: null, route: "" });
        if (mobileOpen) menuTrigger.current?.focus();
        else if (searchOpen) searchTrigger.current?.focus();
      }
    }
    function onPointerDown(e) {
      if (headerRef.current && !headerRef.current.contains(e.target)) {
        setMenuState({ type: null, route: "" });
      }
    }
    window.addEventListener("keydown", onKey);
    window.addEventListener("pointerdown", onPointerDown);
    return () => {
      window.removeEventListener("keydown", onKey);
      window.removeEventListener("pointerdown", onPointerDown);
    };
  }, [searchOpen, mobileOpen, megaOpen, accountOpen]);

  const navMetaQuery = useQuery({
    queryKey: ["storefront-home"],
    queryFn: fetchHomePayload,
    staleTime: 60_000,
  });
  const navBrands = (navMetaQuery.data?.brands || []).filter((b) => Number(b.product_count) > 0).slice(0, 9);
  const breadcrumbs = buildBreadcrumbs(location.pathname, location.search);

  const suggestQuery = useQuery({
    queryKey: ["storefront-search-suggest-catalogue"],
    queryFn: fetchSearchSuggestionCatalogue,
    enabled: searchOpen && debouncedQ.length >= 2,
    staleTime: 5 * 60_000,
  });

  const rankedSuggestions =
    debouncedQ.length >= 2
      ? (suggestQuery.data?.items || [])
          .map((item) => {
            const score = Math.max(
              fuzzyMatchScore(debouncedQ, item.title),
              fuzzyMatchScore(debouncedQ, item.brand_name),
              fuzzyMatchScore(debouncedQ, item.style_code),
              fuzzyMatchScore(debouncedQ, item.product_type_slug)
            );
            return { item, score };
          })
          .filter((entry) => entry.score > 0)
          .sort((a, b) => b.score - a.score)
          .slice(0, 6)
          .map((entry) => entry.item)
      : [];

  const matchedBrands =
    debouncedQ.length >= 2
      ? [...new Set((suggestQuery.data?.facets?.brands || []).map((b) => b.name).filter((n) => fuzzyMatchScore(debouncedQ, n) > 0))].slice(0, 4)
      : [];
  const matchedCategories =
    debouncedQ.length >= 2
      ? [...new Set((suggestQuery.data?.facets?.categories || []).map((c) => c.name).filter((n) => fuzzyMatchScore(debouncedQ, n) > 0))].slice(0, 4)
      : [];

  const navLinks = [
    { to: "/shop", label: t("shop") },
    { to: "/departments/men", label: t("men") },
    { to: "/departments/women", label: t("women") },
    { to: "/departments/unisex", label: "Unisex" },
    { to: "/offers", label: t("offers") },
  ];

  function submitSearch(e) {
    e.preventDefault();
    const q = searchText.trim();
    if (q) setRecentSearches(saveRecentSearch(q));
    setSearchOpen(false);
    navigate(q ? `/search?q=${encodeURIComponent(q)}` : "/shop");
  }

  function runQuickSearch(term) {
    setRecentSearches(saveRecentSearch(term));
    setSearchText(term);
    setSearchOpen(false);
    navigate(`/search?q=${encodeURIComponent(term)}`);
  }

  const activeNavKey =
    location.pathname.startsWith("/sneaker-guide") ||
    location.pathname.startsWith("/product/seekin-3d-studio-demo")
      ? "seekin_lab"
    : location.search.includes("category=accessories-gear")
      ? "accessories"
      : location.pathname.startsWith("/collections/sneakers")
        ? "footwear"
        : location.search.includes("sort=newest")
          ? "new_drops"
          : "";

  return (
    <div className="storefront-brutalist min-h-screen flex flex-col bg-[var(--surface)] text-[var(--ink)] border-4 md:border-8 border-[var(--brutalist-frame-border)]">
      <a
        href="#storefront-main"
        className="sr-only focus:not-sr-only focus:fixed focus:top-2 focus:left-2 focus:z-50 brutalist-border bg-[var(--ink)] px-4 py-2 text-sm font-bold uppercase text-[var(--ink-inverse)]"
      >
        Skip to main content
      </a>

      <BrutalistHeader
        headerRef={headerRef}
        menuTriggerRef={menuTrigger}
        searchTriggerRef={searchTrigger}
        activeItem={activeNavKey}
        cartCount={bagCount}
        wishlistCount={wishlistCount}
        megaOpen={megaOpen}
        accountOpen={accountOpen}
        theme={theme}
        locale={locale}
        supportedLocales={SUPPORTED_LOCALES}
        t={t}
        auth={auth}
        onOpenMobileMenu={() => setMobileOpen(true)}
        onToggleMegaMenu={() => { updateMenu("mega", !megaOpen); setSearchOpen(false); }}
        onToggleSearch={() => { setSearchOpen((v) => !v); setMenuState({ type: null, route: "" }); }}
        onChangeLocale={setLocale}
        onToggleTheme={() => setTheme((cur) => (cur === "dark" ? "light" : "dark"))}
        onToggleAccountMenu={() => { updateMenu("account", !accountOpen); setSearchOpen(false); }}
        onCloseMenus={() => setAccountOpen(false)}
        onOpenCart={() => setCartOpen(true)}
      >
        {/* Desktop Mega-Menu Drawer */}
        {megaOpen ? (
          <div role="region" aria-label="Storefront mega menu" className="hidden lg:block brutalist-border-t bg-[var(--surface)] brutalist-shadow">
            <div className="mx-auto grid max-w-[1440px] grid-cols-4 gap-8 px-12 py-7 text-sm">
              <div className="space-y-2.5">
                <p className="text-xs font-bold uppercase tracking-[0.08em] text-[var(--strong-accent)]">Categories & Sport</p>
                <ul className="space-y-1.5">
                  <li><Link to="/shop" onClick={() => setMegaOpen(false)} className="block py-1 hover:underline font-medium">All Sneakers</Link></li>
                  <li><Link to="/shop?activity=running" onClick={() => setMegaOpen(false)} className="block py-1 hover:underline">Running & Track</Link></li>
                  <li><Link to="/shop?activity=casual" onClick={() => setMegaOpen(false)} className="block py-1 hover:underline">Everyday Lifestyle</Link></li>
                  <li><Link to="/shop?activity=training" onClick={() => setMegaOpen(false)} className="block py-1 hover:underline">Training & Gym</Link></li>
                  <li><Link to="/shop?sort=discount" onClick={() => setMegaOpen(false)} className="block py-1 hover:underline">Highest Discounts</Link></li>
                </ul>
              </div>

              <div className="space-y-2.5">
                <p className="text-xs font-bold uppercase tracking-[0.08em] text-[var(--strong-accent)]">Shop by Brand</p>
                <ul className="grid grid-cols-2 gap-x-4 gap-y-1.5">
                  {navBrands.map((brand) => (
                    <li key={brand.id}>
                      <Link to={`/brands/${brand.slug}`} onClick={() => setMegaOpen(false)} className="block py-1 hover:underline truncate">
                        {brand.name}
                      </Link>
                    </li>
                  ))}
                </ul>
              </div>

              <div className="space-y-2.5">
                <p className="text-xs font-bold uppercase tracking-[0.08em] text-[var(--strong-accent)]">Shop by Budget</p>
                <ul className="space-y-1.5">
                  <li><Link to="/shop?max=2999" onClick={() => setMegaOpen(false)} className="block py-1 hover:underline">Under ₹2,999</Link></li>
                  <li><Link to="/shop?min=3000&max=5999" onClick={() => setMegaOpen(false)} className="block py-1 hover:underline">₹3,000 – ₹5,999</Link></li>
                  <li><Link to="/shop?min=6000" onClick={() => setMegaOpen(false)} className="block py-1 hover:underline">₹6,000+ Flagship</Link></li>
                  <li><Link to="/shop?in_stock=1" onClick={() => setMegaOpen(false)} className="block py-1 hover:underline">Ready to Ship (In Stock)</Link></li>
                </ul>
              </div>

              <div className="space-y-2.5 rounded-xl border border-[var(--subtle-border)] bg-[var(--soft-surface)] p-4">
                <p className="text-xs font-bold uppercase tracking-[0.08em] text-[var(--strong-accent)]">Tools & Guides</p>
                <ul className="space-y-1.5">
                  <li><Link to="/compare" onClick={() => setMegaOpen(false)} className="block py-1 font-semibold hover:underline">Compare Sneakers ({compareIds.length}/3)</Link></li>
                  <li><Link to="/sneaker-guide" onClick={() => setMegaOpen(false)} className="block py-1 font-semibold hover:underline">Manufacturer Reference Guide</Link></li>
                  <li><Link to="/offers" onClick={() => setMegaOpen(false)} className="block py-1 hover:underline">Seasonal Offers</Link></li>
                  <li><Link to="/track-order" onClick={() => setMegaOpen(false)} className="block py-1 hover:underline">Track Guest Order</Link></li>
                </ul>
              </div>
            </div>
          </div>
        ) : null}

        {/* Search Overlay Bar */}
        {searchOpen ? (
          <div className="border-t border-[var(--subtle-border)] bg-[var(--surface)] px-4 py-4 shadow-[var(--shadow-elevated)]">
            <div className="mx-auto max-w-3xl">
              <form onSubmit={submitSearch} className="flex gap-2">
                <input
                  type="search"
                  id="storefront-search-input"
                  name="q"
                  autoFocus
                  value={searchText}
                  onChange={(e) => setSearchText(e.target.value)}
                  onKeyDown={(event) => {
                    const first = suggestions.current?.querySelector("a");
                    if (event.key === "ArrowDown" && first) {
                      event.preventDefault();
                      first.focus();
                    }
                  }}
                  placeholder={t("searchPlaceholder")}
                  aria-label={t("searchPlaceholder")}
                  className="min-h-[48px] min-w-0 flex-1 rounded-lg border border-[var(--control-border)] bg-[var(--surface)] px-4 text-sm text-[var(--ink)]"
                />
                <button
                  type="submit"
                  className="min-h-[48px] rounded-lg bg-[var(--ink)] px-5 text-sm font-semibold text-[var(--ink-inverse)] cursor-pointer"
                >
                  Search
                </button>
                <button
                  type="button"
                  aria-label="Close search"
                  onClick={() => { setSearchOpen(false); searchTrigger.current?.focus(); }}
                  className="inline-flex h-12 w-12 items-center justify-center rounded-lg border border-[var(--subtle-border)] cursor-pointer"
                >
                  <X className="h-5 w-5" />
                </button>
              </form>

              {debouncedQ.length < 2 ? (
                <div className="mt-3 space-y-3 text-xs">
                  {recentSearches.length > 0 ? (
                    <div>
                      <div className="flex items-center justify-between mb-1.5">
                        <span className="font-semibold uppercase tracking-[0.05em] text-[var(--muted-text)]">Recent Searches</span>
                        <button type="button" onClick={() => setRecentSearches(clearRecentSearches())} className="underline text-[var(--muted-text)] cursor-pointer">
                          Clear
                        </button>
                      </div>
                      <div className="flex flex-wrap gap-1.5">
                        {recentSearches.map((term) => (
                          <button
                            key={term}
                            type="button"
                            onClick={() => runQuickSearch(term)}
                            className="rounded-full border border-[var(--subtle-border)] px-3 py-1 font-medium hover:bg-[var(--soft-surface)] cursor-pointer"
                          >
                            {term}
                          </button>
                        ))}
                      </div>
                    </div>
                  ) : null}

                  <div>
                    <p className="font-semibold uppercase tracking-[0.05em] text-[var(--muted-text)] mb-1.5">Trending & Popular Categories</p>
                    <div className="flex flex-wrap gap-1.5">
                      {TRENDING_SEARCH_TERMS.map((term) => (
                        <button
                          key={term}
                          type="button"
                          onClick={() => runQuickSearch(term)}
                          className="rounded-full bg-[var(--soft-surface)] border border-[var(--subtle-border)] px-3 py-1 font-semibold hover:border-[var(--ink)] cursor-pointer"
                        >
                          {term}
                        </button>
                      ))}
                    </div>
                  </div>
                </div>
              ) : (
                <div className="mt-3 space-y-3">
                  {matchedBrands.length > 0 || matchedCategories.length > 0 ? (
                    <div className="flex flex-wrap gap-2 text-xs">
                      {matchedBrands.map((b) => (
                        <button key={`b-${b}`} type="button" onClick={() => runQuickSearch(b)} className="rounded-md bg-[var(--soft-surface)] px-2.5 py-1 font-semibold">
                          Brand: {b}
                        </button>
                      ))}
                      {matchedCategories.map((c) => (
                        <button key={`c-${c}`} type="button" onClick={() => runQuickSearch(c)} className="rounded-md bg-[var(--soft-surface)] px-2.5 py-1 font-semibold">
                          Category: {c}
                        </button>
                      ))}
                    </div>
                  ) : null}

                  {suggestQuery.isError ? (
                    <div role="alert" className="rounded-xl border border-[var(--error)]/30 bg-[var(--error)]/5 p-3 text-sm">
                      <p>Search suggestions are unavailable right now.</p>
                      <button type="button" onClick={() => suggestQuery.refetch()} className="mt-2 min-h-11 font-semibold underline">
                        Try again
                      </button>
                    </div>
                  ) : rankedSuggestions.length > 0 ? (
                    <ul ref={suggestions} className="divide-y divide-[var(--subtle-border)] rounded-xl border border-[var(--subtle-border)] bg-[var(--surface)]">
                      {rankedSuggestions.map((item) => (
                        <li key={item.id}>
                          <Link
                            to={`/product/${item.slug}`}
                            onClick={() => {
                              setRecentSearches(saveRecentSearch(item.title));
                              setSearchOpen(false);
                            }}
                            onKeyDown={(ev) => {
                              if (ev.key === "ArrowDown") {
                                ev.preventDefault();
                                ev.currentTarget.closest("li")?.nextElementSibling?.querySelector("a")?.focus();
                              } else if (ev.key === "ArrowUp") {
                                ev.preventDefault();
                                ev.currentTarget.closest("li")?.previousElementSibling?.querySelector("a")?.focus();
                              }
                            }}
                            className="flex items-center justify-between gap-3 p-2.5 hover:bg-[var(--soft-surface)] focus:bg-[var(--soft-surface)]"
                          >
                            <div className="flex items-center gap-3 min-w-0">
                              <CatalogueImage
                                src={resolveProductImage(resolveCardMediaPaths(item).imagePath)}
                                alt=""
                                className="h-10 w-10 rounded-lg bg-[var(--soft-surface)] object-contain p-0.5"
                              />
                              <div className="min-w-0">
                                <p className="text-sm font-semibold truncate">
                                  {highlightMatchSegments(item.title, debouncedQ).map((seg, i) =>
                                    seg.match ? <mark key={i} className="bg-amber-200/70 text-[var(--ink)] rounded px-0.5">{seg.text}</mark> : seg.text
                                  )}
                                </p>
                                <p className="text-xs text-[var(--muted-text)]">
                                  {item.brand_name} {item.style_code ? `• ${item.style_code}` : ""}
                                </p>
                              </div>
                            </div>
                            <span className="text-xs font-bold tabular-nums">
                              {formatInrFromPaise(item.min_price_paise)}
                            </span>
                          </Link>
                        </li>
                      ))}
                    </ul>
                  ) : !suggestQuery.isLoading ? (
                    <div className="rounded-xl border border-[var(--subtle-border)] bg-[var(--soft-surface)] p-3 text-xs space-y-2">
                      <p className="font-semibold">No exact matches for &ldquo;{debouncedQ}&rdquo;. Try one of these:</p>
                      <div className="flex flex-wrap gap-1.5">
                        {TRENDING_SEARCH_TERMS.slice(0, 4).map((term) => (
                          <button key={term} type="button" onClick={() => runQuickSearch(term)} className="rounded-full border border-[var(--subtle-border)] bg-[var(--surface)] px-2.5 py-1 font-medium cursor-pointer">
                            {term}
                          </button>
                        ))}
                      </div>
                    </div>
                  ) : null}
                </div>
              )}
            </div>
          </div>
        ) : null}
      </BrutalistHeader>

      {/* Mobile Menu Drawer */}
      {mobileOpen ? (
        <div className="fixed inset-0 z-50 lg:hidden flex" role="dialog" aria-modal="true" aria-label="Storefront menu">
          <div className="fixed inset-0 bg-[var(--backdrop-overlay)]" onClick={() => setMobileOpen(false)} />
          <div className="relative z-10 flex h-full w-full max-w-[380px] flex-col bg-[var(--surface)] border-r border-[var(--subtle-border)]">
            <div className="flex h-16 items-center justify-between border-b border-[var(--subtle-border)] px-4">
              <SeekinLogo className="h-7 w-auto" />
              <button
                type="button"
                aria-label="Close menu"
                onClick={() => setMobileOpen(false)}
                className="inline-flex h-11 w-11 items-center justify-center rounded-lg hover:bg-[var(--soft-surface)] cursor-pointer"
              >
                <X className="h-5 w-5" />
              </button>
            </div>
            <div className="flex-1 overflow-y-auto p-4 space-y-2 sneakin-scroll-thin">
              {navLinks.map((item) => (
                <NavLink
                  key={item.to}
                  to={item.to}
                  onClick={() => setMobileOpen(false)}
                  className="flex min-h-[44px] items-center rounded-lg px-3 text-base font-semibold hover:bg-[var(--soft-surface)]"
                >
                  {item.label}
                </NavLink>
              ))}
              <div className="pt-2 px-3 space-y-2">
                <p className="text-[11px] font-bold uppercase tracking-wider text-[var(--muted-text)]">Categories & Budgets</p>
                <div className="flex flex-wrap gap-1.5 text-xs">
                  <Link to="/shop?activity=running" onClick={() => setMobileOpen(false)} className="rounded-full border border-[var(--subtle-border)] px-3 py-1.5 font-medium">Running</Link>
                  <Link to="/shop?activity=casual" onClick={() => setMobileOpen(false)} className="rounded-full border border-[var(--subtle-border)] px-3 py-1.5 font-medium">Lifestyle</Link>
                  <Link to="/shop?max=2999" onClick={() => setMobileOpen(false)} className="rounded-full border border-[var(--subtle-border)] px-3 py-1.5 font-medium">Under ₹2,999</Link>
                  <Link to="/shop?min=3000&max=5999" onClick={() => setMobileOpen(false)} className="rounded-full border border-[var(--subtle-border)] px-3 py-1.5 font-medium">₹3k–₹5.9k</Link>
                  <Link to="/compare" onClick={() => setMobileOpen(false)} className="rounded-full border border-[var(--subtle-border)] px-3 py-1.5 font-medium">Compare</Link>
                </div>
              </div>
              {navBrands.length > 0 ? (
                <div className="pt-2 px-3 space-y-2">
                  <p className="text-[11px] font-bold uppercase tracking-wider text-[var(--muted-text)]">Brands</p>
                  <div className="flex flex-wrap gap-1.5 text-xs">
                    {navBrands.map((brand) => (
                      <Link key={brand.id} to={`/brands/${brand.slug}`} onClick={() => setMobileOpen(false)} className="rounded-full bg-[var(--soft-surface)] border border-[var(--subtle-border)] px-3 py-1.5 font-medium">
                        {brand.name}
                      </Link>
                    ))}
                  </div>
                </div>
              ) : null}
              <hr className="my-3 border-[var(--subtle-border)]" />
              <Link to={auth.session ? "/account/orders" : "/login"} onClick={() => setMobileOpen(false)} className="flex min-h-[44px] items-center px-3 text-sm font-semibold">
                {auth.session ? t("account") : t("signIn")}
              </Link>
              {auth.session ? (
                <Link to="/account/notifications" onClick={() => setMobileOpen(false)} className="flex min-h-[44px] items-center px-3 text-sm font-medium">
                  Stock Alerts
                </Link>
              ) : null}
              <Link to="/wishlist" onClick={() => setMobileOpen(false)} className="flex min-h-[44px] items-center px-3 text-sm font-medium">
                {t("wishlist")} ({wishlistCount})
              </Link>
              <Link to="/track-order" onClick={() => setMobileOpen(false)} className="flex min-h-[44px] items-center px-3 text-sm font-medium">
                {t("trackOrder")}
              </Link>
              <Link to="/sneaker-guide" onClick={() => setMobileOpen(false)} className="flex min-h-[44px] items-center px-3 text-sm font-medium">
                Sneaker reference guide
              </Link>
              <Link to="/help" onClick={() => setMobileOpen(false)} className="flex min-h-[44px] items-center px-3 text-sm font-medium">
                {t("help")}
              </Link>
              <div className="pt-3 px-3 space-y-3">
                <div>
                  <label className="block text-xs font-semibold uppercase text-[var(--muted-text)] mb-1">
                    Theme
                  </label>
                  <button
                    type="button"
                    onClick={() => setTheme((cur) => (cur === "dark" ? "light" : "dark"))}
                    className="min-h-[44px] w-full rounded-lg border border-[var(--control-border)] bg-[var(--surface)] px-3 text-sm font-medium text-left flex items-center justify-between cursor-pointer"
                  >
                    <span>{theme === "dark" ? "Dark Mode" : "Light Mode"}</span>
                    {theme === "dark" ? <Sun className="h-4 w-4" /> : <Moon className="h-4 w-4" />}
                  </button>
                </div>
                <div>
                  <label className="block text-xs font-semibold uppercase text-[var(--muted-text)] mb-1">
                    Language
                  </label>
                <select
                  value={locale}
                  onChange={(e) => setLocale(e.target.value)}
                  className="min-h-[44px] w-full rounded-lg border border-[var(--control-border)] bg-[var(--surface)] px-3 py-2 text-sm leading-tight"
                >
                  {SUPPORTED_LOCALES.map((loc) => (
                    <option key={loc.code} value={loc.code}>{loc.label}</option>
                  ))}
                </select>
                </div>
              </div>
            </div>
          </div>
        </div>
      ) : null}

      <main id="storefront-main" className="flex-1">
        <Breadcrumbs items={breadcrumbs} />
        <Outlet />
      </main>

      <BrutalistFooter compareCount={compareIds.length} />

      <CartDrawer />

      {compareIds.length > 0 && location.pathname !== "/compare" ? (
        <aside aria-label="Product comparison tray" className="fixed bottom-20 left-4 z-40 md:bottom-4">
          <Link
            to="/compare"
            className="brutalist-btn brutalist-shadow-sm inline-flex min-h-[44px] items-center gap-2 bg-[var(--ink)] px-4 text-xs text-[var(--ink-inverse)] hover:bg-[var(--pink)] hover:text-[#161616]"
          >
            <GitCompareArrows className="h-4 w-4" aria-hidden="true" />
            Compare ({compareIds.length}/3)
          </Link>
        </aside>
      ) : null}
    </div>
  );
}
