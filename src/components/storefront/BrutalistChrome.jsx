import { useState } from "react";
import { ChevronDown, Globe, Heart, LogOut, Menu, Moon, Search, ShoppingBag, Sun, User } from "lucide-react";
import { Link, NavLink } from "react-router-dom";
import { SeekinLogo } from "../ui/SeekinLogo.jsx";

/**
 * Reusable BrutalistHeader (Design System Component ebc8e371-90ce-4a1b-9ca6-bf4356585672)
 * Adapted cleanly for React Router + lucide-react + WCAG 2.2 AA accessibility.
 */
export function BrutalistHeader({
  headerRef,
  menuTriggerRef,
  searchTriggerRef,
  activeItem = "",
  homeHref = "/",
  newDropsHref = "/shop?sort=newest",
  footwearHref = "/collections/sneakers",
  accessoriesHref = "/shop?category=accessories-gear",
  labHref = "/sneaker-guide",
  cartHref = "/cart",
  cartCount = 0,
  wishlistCount = 0,
  megaOpen = false,
  accountOpen = false,
  theme = "light",
  locale = "en",
  supportedLocales = [],
  t = (k) => k,
  auth = {},
  onOpenMobileMenu,
  onToggleMegaMenu,
  onToggleSearch,
  onChangeLocale,
  onToggleTheme,
  onToggleAccountMenu,
  onCloseMenus,
  onOpenCart,
  children,
}) {
  const brutalNavItems = [
    { id: "new_drops", to: newDropsHref, label: "New arrivals", match: (item) => item === "new_drops" },
    { id: "footwear", to: footwearHref, label: "Sneakers", match: (item) => item === "footwear" },
    { id: "accessories", to: accessoriesHref, label: "Accessories", match: (item) => item === "accessories" },
    { id: "seekin_lab", to: labHref, label: "SEEKIN Lab", match: (item) => item === "seekin_lab" },
  ];

  return (
    <header ref={headerRef} className="sticky top-0 z-30 brutalist-border-b bg-[var(--surface)]">
      <div className="brutalist-border-b bg-[var(--ink)] text-[var(--ink-inverse)] px-4 py-1.5 text-center text-[11px] font-bold uppercase tracking-[0.06em]">
        <span>SNEAKIN™ — {t("brandTagline")} • {t("demoBadge")} • SIMULATED PRICES &amp; STOCK &bull; INR</span>
      </div>

      <div className="mx-auto flex h-16 md:h-20 max-w-[1440px] items-center justify-between gap-2 px-3 sm:px-5 lg:px-4 xl:px-10">
        <div className="flex items-center gap-2 min-w-0">
          <button
            type="button"
            aria-label="Open menu"
            ref={menuTriggerRef}
            onClick={onOpenMobileMenu}
            className="lg:hidden inline-flex h-11 w-11 shrink-0 items-center justify-center brutalist-border bg-[var(--surface)] text-[var(--ink)] hover:bg-[var(--pink)] hover:text-[#161616] cursor-pointer"
          >
            <Menu className="h-5 w-5" aria-hidden="true" />
          </button>

          <Link
            to={homeHref}
            aria-label="SNEAKIN Home"
            className="inline-flex items-center shrink-0 px-2.5 py-1.5 brutalist-border bg-[var(--surface)] text-[var(--ink)] transition-colors hover:bg-[var(--ink)] hover:text-[var(--ink-inverse)]"
          >
            <SeekinLogo className="h-5 sm:h-6 xl:h-7 w-auto" />
          </Link>
        </div>

        <nav aria-label="Primary categories" className="hidden lg:flex items-center gap-1 xl:gap-2">
          <button
            type="button"
            aria-expanded={megaOpen}
            onClick={onToggleMegaMenu}
            className={`inline-flex min-h-[42px] items-center gap-1 px-2 xl:px-2.5 text-[11px] xl:text-xs font-bold uppercase tracking-[0.03em] whitespace-nowrap brutalist-border transition-colors cursor-pointer ${
              megaOpen
                ? "bg-[var(--pink)] text-[#161616]"
                : "bg-[var(--surface)] text-[var(--ink)] hover:bg-[var(--blue)] hover:text-[#161616]"
            }`}
          >
            <span>Browse & Brands</span>
            <ChevronDown className={`h-3.5 w-3.5 transition-transform ${megaOpen ? "rotate-180" : ""}`} aria-hidden="true" />
          </button>

          {brutalNavItems.map((item) => {
            const isExplicitActive = item.match(activeItem);
            return (
              <NavLink
                key={item.id}
                to={item.to}
                className={({ isActive }) =>
                  `inline-flex min-h-[42px] items-center px-2 xl:px-2.5 text-[11px] xl:text-xs font-bold uppercase tracking-[0.03em] whitespace-nowrap brutalist-border transition-colors ${
                    isExplicitActive || isActive
                      ? "bg-[var(--ink)] text-[var(--ink-inverse)]"
                      : "bg-[var(--surface)] text-[var(--ink)] hover:bg-[var(--pink)] hover:text-[#161616]"
                  }`
                }
              >
                {item.label}
              </NavLink>
            );
          })}
        </nav>

        <div className="flex items-center gap-1 xl:gap-2 shrink-0">
          <button
            type="button"
            aria-label="Search catalogue"
            ref={searchTriggerRef}
            onClick={onToggleSearch}
            className="inline-flex h-11 w-11 items-center justify-center brutalist-border bg-[var(--surface)] text-[var(--ink)] transition-colors hover:bg-[var(--amber)] hover:text-[#161616] cursor-pointer"
          >
            <Search className="h-4 w-4" aria-hidden="true" />
          </button>

          <div className="hidden md:flex items-center brutalist-border bg-[var(--surface)] px-1.5 h-11">
            <Globe className="h-3.5 w-3.5 text-[var(--ink)] ml-1 shrink-0" aria-hidden="true" />
            <select
              aria-label="Language"
              id="storefront-language"
              name="locale"
              value={locale}
              onChange={(e) => onChangeLocale?.(e.target.value)}
              className="h-full bg-transparent px-1.5 py-1 text-xs font-bold uppercase leading-tight text-[var(--ink)] cursor-pointer"
            >
              {supportedLocales.map((loc) => (
                <option key={loc.code} value={loc.code} className="bg-[var(--surface)] text-[var(--ink)]">
                  {loc.short}
                </option>
              ))}
            </select>
          </div>

          <button
            type="button"
            aria-label="Toggle color theme"
            onClick={onToggleTheme}
            className="hidden sm:inline-flex h-11 w-11 items-center justify-center brutalist-border bg-[var(--surface)] text-[var(--ink)] transition-colors hover:bg-[var(--blue)] hover:text-[#161616] cursor-pointer"
          >
            {theme === "dark" ? <Sun className="h-4 w-4" aria-hidden="true" /> : <Moon className="h-4 w-4" aria-hidden="true" />}
          </button>

          <Link
            to="/wishlist"
            aria-label={`${t("wishlist")} ${wishlistCount}`}
            className="hidden sm:inline-flex relative h-11 w-11 items-center justify-center brutalist-border bg-[var(--surface)] text-[var(--ink)] transition-colors hover:bg-[var(--pink)] hover:text-[#161616]"
          >
            <Heart className="h-4 w-4" aria-hidden="true" />
            {wishlistCount > 0 ? (
              <span aria-hidden="true" className="absolute -top-1.5 -right-1.5 brutalist-border bg-[var(--pink)] px-1 text-[10px] font-black text-[#161616] tabular-nums">
                {wishlistCount}
              </span>
            ) : null}
          </Link>

          <div className="relative hidden sm:block">
            <button
              type="button"
              aria-label={auth.session ? t("account") : t("signIn")}
              aria-expanded={accountOpen}
              onClick={onToggleAccountMenu}
              className="inline-flex h-11 items-center gap-1 px-2.5 brutalist-border bg-[var(--surface)] text-[var(--ink)] transition-colors hover:bg-[var(--ink)] hover:text-[var(--ink-inverse)] cursor-pointer"
            >
              <User className="h-4 w-4" aria-hidden="true" />
              <ChevronDown className="h-3.5 w-3.5" aria-hidden="true" />
            </button>

            {accountOpen ? (
              <div
                role="region"
                aria-label="Account menu"
                className="absolute right-0 top-13 z-40 w-64 brutalist-border brutalist-shadow bg-[var(--surface)] p-2"
              >
                {auth.session ? (
                  <div className="space-y-1 text-xs font-semibold uppercase">
                    <p className="px-3 py-1.5 text-[11px] font-bold text-[var(--muted-text)] truncate brutalist-border-b">
                      {auth.profile?.full_name || auth.user?.email || "My Account"}
                    </p>
                    <Link to="/account/orders" onClick={onCloseMenus} className="flex min-h-10 items-center px-3 hover:bg-[var(--amber)] hover:text-[#161616]">My Orders</Link>
                    <Link to="/account/notifications" onClick={onCloseMenus} className="flex min-h-10 items-center px-3 hover:bg-[var(--amber)] hover:text-[#161616]">Stock Alerts</Link>
                    <Link to="/account/addresses" onClick={onCloseMenus} className="flex min-h-10 items-center px-3 hover:bg-[var(--amber)] hover:text-[#161616]">Saved Addresses</Link>
                    <Link to="/account/profile" onClick={onCloseMenus} className="flex min-h-10 items-center px-3 hover:bg-[var(--amber)] hover:text-[#161616]">Profile Settings</Link>
                    <Link to="/wishlist" onClick={onCloseMenus} className="flex min-h-10 items-center px-3 hover:bg-[var(--amber)] hover:text-[#161616]">Wishlist ({wishlistCount})</Link>
                    <hr className="my-1 border-[var(--brutalist-border-color)]" />
                    <button
                      type="button"
                      onClick={() => { onCloseMenus?.(); auth.signOut?.(); }}
                      className="flex min-h-10 w-full items-center gap-2 px-3 text-left font-bold text-[var(--error)] hover:bg-[var(--soft-surface)] cursor-pointer"
                    >
                      <LogOut className="h-4 w-4" aria-hidden="true" /> Sign Out
                    </button>
                  </div>
                ) : (
                  <div className="space-y-1 text-xs font-semibold uppercase">
                    <Link to="/login" onClick={onCloseMenus} className="flex min-h-10 items-center px-3 font-bold hover:bg-[var(--pink)] hover:text-[#161616]">{t("signIn")}</Link>
                    <Link to="/register" onClick={onCloseMenus} className="flex min-h-10 items-center px-3 hover:bg-[var(--blue)] hover:text-[#161616]">Create Account</Link>
                    <Link to="/track-order" onClick={onCloseMenus} className="flex min-h-10 items-center px-3 hover:bg-[var(--amber)] hover:text-[#161616]">Track Guest Order</Link>
                    <Link to="/compare" onClick={onCloseMenus} className="flex min-h-10 items-center px-3 hover:bg-[var(--soft-surface)]">Compare Sneakers</Link>
                  </div>
                )}
              </div>
            ) : null}
          </div>

          <button
            type="button"
            aria-label={`${t("bag")} ${cartCount}`}
            data-cart-href={cartHref}
            onClick={onOpenCart}
            className="relative inline-flex h-11 items-center gap-1.5 px-2.5 brutalist-border bg-[var(--ink)] text-[var(--ink-inverse)] transition-colors hover:bg-[var(--pink)] hover:text-[#161616] cursor-pointer"
          >
            <ShoppingBag className="h-4 w-4" aria-hidden="true" />
            <span aria-hidden="true" className="text-xs font-black tabular-nums">
              {cartCount}
            </span>
          </button>
        </div>
      </div>

      {children}
    </header>
  );
}

/**
 * Reusable BrutalistFooter (Design System Component 22e9c15a-e563-40e3-b0d6-8048ce171617)
 * 3-column layout: Brand + Commands/Network Links + Inline Newsletter Subscription.
 */
export function BrutalistFooter({
  shopHref = "/shop",
  dropsHref = "/shop?sort=newest",
  supportHref = "/help",
  instagramHref = "/offers",
  discordHref = "/sneaker-guide",
  twitterHref = "/track-order",
  compareCount = 0,
}) {
  const [email, setEmail] = useState("");
  const [status, setStatus] = useState("");

  function handleNewsletter(e) {
    e.preventDefault();
    const trimmed = email.trim();
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(trimmed)) {
      setStatus("ENTER A VALID DISPATCH EMAIL ADDRESS.");
      return;
    }
    setEmail("");
    setStatus("SUBSCRIBED TO SEEKIN LAB DROP ALERTS (LOCAL DEMO).");
  }

  return (
    <footer className="brutalist-border-t bg-[var(--surface)] mt-14">
      <div className="mx-auto max-w-[1440px] grid grid-cols-1 lg:grid-cols-3 text-xs">
        {/* Column 1: Brand Identity */}
        <div className="p-6 md:p-8 space-y-4 brutalist-border-b lg:border-b-0 lg:brutalist-border-r">
          <SeekinLogo className="h-7 w-auto" showTagline />
          <p className="text-xs uppercase leading-relaxed text-[var(--ink)]">
            High-performance footwear architecture for extreme urban durability.
          </p>
          <div className="flex flex-wrap gap-2 pt-1">
            <Link to={dropsHref} className="brutalist-border bg-[var(--surface)] px-2.5 py-1 font-bold uppercase hover:bg-[var(--pink)] hover:text-[#161616]">
              [ NEW_DROPS ]
            </Link>
            <Link to="/compare" className="brutalist-border bg-[var(--surface)] px-2.5 py-1 font-bold uppercase hover:bg-[var(--blue)] hover:text-[#161616]">
              COMPARE ({compareCount}/3)
            </Link>
          </div>
        </div>

        {/* Column 2: COMMANDS & NETWORK Link Groups */}
        <div className="p-6 md:p-8 grid grid-cols-2 gap-6 brutalist-border-b lg:border-b-0 lg:brutalist-border-r">
          <div className="space-y-2.5">
            <h3 className="text-xs font-black uppercase tracking-[0.06em] text-[var(--strong-accent)]">COMMANDS</h3>
            <ul className="space-y-2 font-semibold uppercase">
              <li><Link to={shopHref} className="hover:underline hover:text-[var(--strong-accent)]">Shop</Link></li>
              <li><Link to={dropsHref} className="hover:underline hover:text-[var(--strong-accent)]">Drops</Link></li>
              <li><Link to={supportHref} className="hover:underline hover:text-[var(--strong-accent)]">Support</Link></li>
              <li><Link to="/account/orders" className="hover:underline hover:text-[var(--strong-accent)]">Orders</Link></li>
              <li><Link to="/admin/login" className="hover:underline hover:text-[var(--strong-accent)]">Admin</Link></li>
            </ul>
          </div>

          <div className="space-y-2.5">
            <h3 className="text-xs font-black uppercase tracking-[0.06em] text-[var(--focus-ring)]">NETWORK</h3>
            <ul className="space-y-2 font-semibold uppercase">
              <li><Link to={instagramHref} className="hover:underline hover:text-[var(--focus-ring)]">Offers / IG Drops</Link></li>
              <li><Link to={discordHref} className="hover:underline hover:text-[var(--focus-ring)]">Specs / Reference</Link></li>
              <li><Link to={twitterHref} className="hover:underline hover:text-[var(--focus-ring)]">Track Order / X</Link></li>
              <li><Link to="/policies/shipping_policy" className="hover:underline hover:text-[var(--focus-ring)]">Shipping Policy</Link></li>
              <li><Link to="/policies/returns_policy" className="hover:underline hover:text-[var(--focus-ring)]">7-Day Returns</Link></li>
            </ul>
          </div>
        </div>

        {/* Column 3: Inline Brutalist Newsletter Dispatch */}
        <div className="min-w-0 p-6 md:p-8 space-y-3 bg-[var(--soft-surface)]">
          <h3 className="text-xs font-black uppercase tracking-[0.06em]">DROP DISPATCH NEWSLETTER</h3>
          <p className="text-xs text-[var(--muted-text)] uppercase">
            Receive restock alerts, 3D tech lab releases, and seasonal drops.
          </p>
          <form onSubmit={handleNewsletter} className="flex flex-col sm:flex-row lg:flex-col xl:flex-row gap-2">
            <label htmlFor="brutalist-newsletter-email" className="sr-only">Email address for newsletter</label>
            <input
              id="brutalist-newsletter-email"
              type="email"
              value={email}
              onChange={(e) => setEmail(e.target.value)}
              placeholder="ENTER EMAIL FOR DROPS"
              className="brutalist-input min-w-0 w-full min-h-[44px] flex-1 px-3 text-xs font-semibold uppercase text-[var(--ink)] placeholder:text-[var(--muted-text)]"
            />
            <button
              type="submit"
              className="brutalist-btn shrink-0 min-h-[44px] bg-[var(--ink)] px-4 text-xs text-[var(--ink-inverse)] hover:bg-[var(--pink)] hover:text-[#161616] cursor-pointer"
            >
              SUBSCRIBE
            </button>
          </form>
          {status ? (
            <p role="status" className="text-[11px] font-bold uppercase text-[var(--ink)]">
              {status}
            </p>
          ) : null}
        </div>
      </div>

      <div className="brutalist-border-t bg-[var(--ink)] text-[var(--ink-inverse)] px-4 py-3 text-center text-[11px] font-bold uppercase tracking-[0.05em]">
        © {new Date().getFullYear()} SNEAKIN™ — BEST OR NOTHING • MCA ACADEMIC DEMONSTRATION • BRAND TRADEMARKS BELONG TO THEIR OWNERS.
      </div>
    </footer>
  );
}
