import { useEffect, useRef, useState } from "react";
import { Link, NavLink, Outlet, useLocation, useNavigate } from "react-router-dom";
import { useQuery } from "@tanstack/react-query";
import { ChevronDown, Globe, GitCompareArrows, Heart, LogOut, Menu, Moon, Search, ShoppingBag, Sun, User, X } from "lucide-react";
import { SeekinLogo } from "../components/ui/SeekinLogo.jsx";
import { CartDrawer } from "../components/storefront/CartDrawer.jsx";
import { CatalogueImage } from "../components/storefront/CatalogueImage.jsx";
import { Breadcrumbs } from "../components/storefront/Breadcrumbs.jsx";
import { applyTheme, getStoredTheme } from "../lib/theme.js";
import { SUPPORTED_LOCALES, useLocale } from "../lib/i18n.js";
import { formatInrFromPaise } from "../lib/money.js";
import { resolveProductImage } from "../lib/storefrontHelpers.js";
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
    queryKey: ["storefront-search-suggest", debouncedQ],
    queryFn: () => browseProducts({ page_size: 24 }),
    enabled: searchOpen && debouncedQ.length >= 2,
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

  return (
    <div className="min-h-screen flex flex-col bg-[var(--surface)] text-[var(--ink)]">
      <a
        href="#storefront-main"
        className="sr-only focus:not-sr-only focus:fixed focus:top-2 focus:left-2 focus:z-50 rounded-md bg-[var(--ink)] px-4 py-2 text-sm font-semibold text-[var(--ink-inverse)]"
      >
        Skip to main content
      </a>

      {/* Main Header (72-80px desktop / 64px mobile) */}
      <header ref={headerRef} className="sticky top-0 z-30 border-b border-[var(--subtle-border)] bg-[var(--surface)]/95 backdrop-blur-md">
        <div className="border-b border-[var(--subtle-border)] bg-[var(--soft-surface)] px-4 py-1.5 text-center text-xs font-medium text-[var(--muted-text)]">
          <span>SNEAKIN — {t("brandTagline")} • {t("demoBadge")} • INR Storefront</span>
        </div>
        <div className="mx-auto flex h-16 md:h-20 max-w-[1440px] items-center justify-between gap-2 px-3 sm:px-6 lg:px-12">
          <div className="flex items-center gap-1.5 min-w-0">
            <button
              type="button"
              aria-label="Open menu"
              ref={menuTrigger}
              onClick={() => setMobileOpen(true)}
              className="lg:hidden inline-flex h-11 w-11 shrink-0 items-center justify-center rounded-lg hover:bg-[var(--soft-surface)] cursor-pointer"
            >
              <Menu className="h-5 w-5" />
            </button>

            <Link to="/" aria-label="SNEAKIN Home" className="inline-flex items-center shrink-0">
              <SeekinLogo className="h-6 sm:h-7 md:h-8 w-auto" />
            </Link>
          </div>

          <nav aria-label="Primary categories" className="hidden lg:flex items-center gap-5">
            <button
              type="button"
              aria-expanded={megaOpen}
              onClick={() => { updateMenu("mega", !megaOpen); setSearchOpen(false); }}
              className={`inline-flex min-h-[44px] items-center gap-1 text-sm font-semibold tracking-tight transition-colors cursor-pointer ${
                megaOpen ? "text-[var(--strong-accent)]" : "text-[var(--ink)] hover:text-[var(--strong-accent)]"
              }`}
            >
              <span>Browse & Brands</span>
              <ChevronDown className={`h-4 w-4 transition-transform ${megaOpen ? "rotate-180" : ""}`} aria-hidden="true" />
            </button>
            {navLinks.map((item) => (
              <NavLink
                key={item.to}
                to={item.to}
                className={({ isActive }) =>
                  `inline-flex min-h-[44px] items-center text-sm font-semibold tracking-tight transition-colors ${
                    isActive ? "text-[var(--strong-accent)]" : "text-[var(--ink)] hover:text-[var(--strong-accent)]"
                  }`
                }
              >
                {item.label}
              </NavLink>
            ))}
          </nav>

          <div className="flex items-center gap-1 md:gap-2 shrink-0">
            <button
              type="button"
              aria-label="Search catalogue"
              ref={searchTrigger}
              onClick={() => { setSearchOpen((v) => !v); setMenuState({ type: null, route: "" }); }}
              className="inline-flex h-11 w-11 items-center justify-center rounded-lg hover:bg-[var(--soft-surface)] cursor-pointer"
            >
              <Search className="h-5 w-5" />
            </button>

            <div className="hidden md:flex items-center rounded-lg border border-[var(--subtle-border)] px-1.5 h-10">
              <Globe className="h-3.5 w-3.5 text-[var(--muted-text)] ml-1 shrink-0" aria-hidden="true" />
              <select
                aria-label="Language"
                value={locale}
                onChange={(e) => setLocale(e.target.value)}
                className="h-full bg-transparent px-1.5 py-1 text-xs font-semibold leading-tight text-[var(--ink)] cursor-pointer"
              >
                {SUPPORTED_LOCALES.map((loc) => (
                  <option key={loc.code} value={loc.code} className="bg-[var(--surface)] text-[var(--ink)]">
                    {loc.short}
                  </option>
                ))}
              </select>
            </div>

            <button
              type="button"
              aria-label="Toggle color theme"
              onClick={() => setTheme((cur) => (cur === "dark" ? "light" : "dark"))}
              className="hidden sm:inline-flex h-11 w-11 items-center justify-center rounded-lg hover:bg-[var(--soft-surface)] cursor-pointer"
            >
              {theme === "dark" ? <Sun className="h-5 w-5" /> : <Moon className="h-5 w-5" />}
            </button>

            <Link
              to="/wishlist"
              aria-label={`${t("wishlist")} ${wishlistCount}`}
              className="hidden sm:inline-flex relative h-11 w-11 items-center justify-center rounded-lg hover:bg-[var(--soft-surface)]"
            >
              <Heart className="h-5 w-5" aria-hidden="true" />
              {wishlistCount > 0 ? (
                <span aria-hidden="true" className="absolute top-1.5 right-1 rounded-full bg-[var(--strong-accent)] px-1.5 text-[10px] font-bold text-white tabular-nums">
                  {wishlistCount}
                </span>
              ) : null}
            </Link>

            <div className="relative hidden sm:block">
              <button
                type="button"
                aria-label={auth.session ? t("account") : t("signIn")}
                aria-expanded={accountOpen}
                onClick={() => { updateMenu("account", !accountOpen); setSearchOpen(false); }}
                className="inline-flex h-11 items-center gap-1 rounded-lg px-2.5 hover:bg-[var(--soft-surface)] cursor-pointer"
              >
                <User className="h-5 w-5" aria-hidden="true" />
                <ChevronDown className="h-3.5 w-3.5 text-[var(--muted-text)]" aria-hidden="true" />
              </button>

              {accountOpen ? (
                <div
                  role="region"
                  aria-label="Account menu"
                  className="absolute right-0 top-12 z-40 w-60 rounded-2xl border border-[var(--subtle-border)] bg-[var(--surface)] p-2 shadow-[var(--shadow-elevated)]"
                >
                  {auth.session ? (
                    <div className="space-y-1 text-sm">
                      <p className="px-3 py-1.5 text-xs font-semibold uppercase tracking-wide text-[var(--muted-text)] truncate">
                        {auth.profile?.full_name || auth.user?.email || "My Account"}
                      </p>
                      <Link to="/account/orders" onClick={() => setAccountOpen(false)} className="flex min-h-10 items-center rounded-lg px-3 hover:bg-[var(--soft-surface)]">My Orders</Link>
                      <Link to="/account/notifications" onClick={() => setAccountOpen(false)} className="flex min-h-10 items-center rounded-lg px-3 hover:bg-[var(--soft-surface)]">Stock Alerts</Link>
                      <Link to="/account/addresses" onClick={() => setAccountOpen(false)} className="flex min-h-10 items-center rounded-lg px-3 hover:bg-[var(--soft-surface)]">Saved Addresses</Link>
                      <Link to="/account/profile" onClick={() => setAccountOpen(false)} className="flex min-h-10 items-center rounded-lg px-3 hover:bg-[var(--soft-surface)]">Profile Settings</Link>
                      <Link to="/wishlist" onClick={() => setAccountOpen(false)} className="flex min-h-10 items-center rounded-lg px-3 hover:bg-[var(--soft-surface)]">Wishlist ({wishlistCount})</Link>
                      <hr className="my-1 border-[var(--subtle-border)]" />
                      <button
                        type="button"
                        onClick={() => { setAccountOpen(false); auth.signOut?.(); }}
                        className="flex min-h-10 w-full items-center gap-2 rounded-lg px-3 text-left font-medium text-[var(--error)] hover:bg-[var(--soft-surface)] cursor-pointer"
                      >
                        <LogOut className="h-4 w-4" aria-hidden="true" /> Sign Out
                      </button>
                    </div>
                  ) : (
                    <div className="space-y-1 text-sm">
                      <Link to="/login" onClick={() => setAccountOpen(false)} className="flex min-h-10 items-center rounded-lg px-3 font-semibold hover:bg-[var(--soft-surface)]">{t("signIn")}</Link>
                      <Link to="/register" onClick={() => setAccountOpen(false)} className="flex min-h-10 items-center rounded-lg px-3 hover:bg-[var(--soft-surface)]">Create Account</Link>
                      <Link to="/track-order" onClick={() => setAccountOpen(false)} className="flex min-h-10 items-center rounded-lg px-3 hover:bg-[var(--soft-surface)]">Track Guest Order</Link>
                      <Link to="/compare" onClick={() => setAccountOpen(false)} className="flex min-h-10 items-center rounded-lg px-3 hover:bg-[var(--soft-surface)]">Compare Sneakers</Link>
                    </div>
                  )}
                </div>
              ) : null}
            </div>

            <button
              type="button"
              aria-label={`${t("bag")} ${bagCount}`}
              onClick={() => setCartOpen(true)}
              className="relative inline-flex h-11 w-11 items-center justify-center rounded-lg hover:bg-[var(--soft-surface)] cursor-pointer"
            >
              <ShoppingBag className="h-5 w-5" aria-hidden="true" />
              {bagCount > 0 ? (
                <span aria-hidden="true" className="absolute top-1.5 right-1 rounded-full bg-[var(--ink)] px-1.5 text-[10px] font-bold text-[var(--ink-inverse)] tabular-nums">
                  {bagCount}
                </span>
              ) : null}
            </button>
          </div>
        </div>

        {/* Desktop Mega-Menu Drawer */}
        {megaOpen ? (
          <div role="region" aria-label="Storefront mega menu" className="hidden lg:block border-t border-[var(--subtle-border)] bg-[var(--surface)] shadow-[var(--shadow-elevated)]">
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

                  {rankedSuggestions.length > 0 ? (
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
                                src={resolveProductImage(item.image_path)}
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
      </header>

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

      {/* Footer */}
      <footer className="border-t border-[var(--subtle-border)] bg-[var(--soft-surface)] mt-16">
        <div className="mx-auto max-w-[1440px] px-4 md:px-8 lg:px-12 py-12 grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-5 gap-8 text-sm">
          <div className="space-y-3 lg:col-span-2">
            <SeekinLogo className="h-7 w-auto" showTagline />
            <p className="text-xs text-[var(--muted-text)] max-w-sm leading-relaxed">
              A multi-brand sneaker destination combining Kinetic Minimalism aesthetics, curated daily performance footwear, and verified academic commerce demonstrations.
            </p>
            <div className="flex flex-wrap gap-2 pt-1 text-xs">
              <Link to="/shop?sort=newest" className="rounded-md border border-[var(--subtle-border)] bg-[var(--surface)] px-3 py-1.5 font-semibold hover:border-[var(--ink)]">New Arrivals</Link>
              <Link to="/shop?max=2999" className="rounded-md border border-[var(--subtle-border)] bg-[var(--surface)] px-3 py-1.5 font-semibold hover:border-[var(--ink)]">Under ₹2,999</Link>
              <Link to="/compare" className="rounded-md border border-[var(--subtle-border)] bg-[var(--surface)] px-3 py-1.5 font-semibold hover:border-[var(--ink)]">Compare ({compareIds.length}/3)</Link>
            </div>
          </div>
          <div className="space-y-2">
            <h3 className="text-xs font-semibold uppercase tracking-[0.06em] text-[var(--muted-text)]">Shop</h3>
            <ul className="space-y-1.5">
              <li><Link to="/shop" className="hover:underline">All Products</Link></li>
              <li><Link to="/departments/men" className="hover:underline">Men</Link></li>
              <li><Link to="/departments/women" className="hover:underline">Women</Link></li>
              <li><Link to="/departments/unisex" className="hover:underline">Unisex</Link></li>
              <li><Link to="/shop?activity=running" className="hover:underline">Running & Track</Link></li>
            </ul>
          </div>
          <div className="space-y-2">
            <h3 className="text-xs font-semibold uppercase tracking-[0.06em] text-[var(--muted-text)]">Customer Care</h3>
            <ul className="space-y-1.5">
              <li><Link to="/track-order" className="hover:underline">Track Guest Order</Link></li>
              <li><Link to="/account/orders" className="hover:underline">My Orders</Link></li>
              <li><Link to="/account/notifications" className="hover:underline">Stock Alerts</Link></li>
              <li><Link to="/policies/shipping_policy" className="hover:underline">Shipping Policy</Link></li>
              <li><Link to="/policies/returns_policy" className="hover:underline">Returns & Exchanges</Link></li>
              <li><Link to="/help" className="hover:underline">FAQ & Help Centre</Link></li>
            </ul>
          </div>
          <div className="space-y-2">
            <h3 className="text-xs font-semibold uppercase tracking-[0.06em] text-[var(--muted-text)]">Platform</h3>
            <ul className="space-y-1.5">
              <li><Link to="/policies/about_seekin" className="hover:underline">About SNEAKIN</Link></li>
              <li><Link to="/sneaker-guide" className="hover:underline">Sneaker reference guide</Link></li>
              <li><Link to="/offers" className="hover:underline">Offers & Drops</Link></li>
              <li><Link to="/admin/login" className="text-[var(--ink)]/80 hover:underline">Owner / Staff Admin</Link></li>
            </ul>
          </div>
        </div>
        <div className="border-t border-[var(--subtle-border)] px-4 py-4 text-center text-xs text-[var(--muted-text)]">
          SNEAKIN — Best or Nothing • MCA Academic Demonstration Project (Not an active commercial store; all listed brand trademarks belong to their respective owners).
        </div>
      </footer>

      <CartDrawer />

      {compareIds.length > 0 && location.pathname !== "/compare" ? (
        <aside aria-label="Product comparison tray" className="fixed bottom-20 left-4 z-40 md:bottom-4">
          <Link
            to="/compare"
            className="inline-flex min-h-[44px] items-center gap-2 rounded-full bg-[var(--ink)] px-4 text-xs font-semibold text-[var(--ink-inverse)] shadow-lg hover:opacity-90"
          >
            <GitCompareArrows className="h-4 w-4" aria-hidden="true" />
            Compare ({compareIds.length}/3)
          </Link>
        </aside>
      ) : null}
    </div>
  );
}
