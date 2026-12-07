import { useEffect, useState } from "react";
import { Link, NavLink, Outlet, useLocation } from "react-router-dom";
import { useQuery } from "@tanstack/react-query";
import {
  LayoutDashboard,
  Package,
  Warehouse,
  Tag,
  ShoppingBag,
  Users,
  Settings,
  ShieldCheck,
  UserCog,
  Bell,
  Menu,
  X,
  Sun,
  Moon,
  LogOut,
  AlertTriangle,
} from "lucide-react";
import { SeekinLogo } from "../components/ui/SeekinLogo.jsx";
import { Badge, Button } from "../components/ui/Primitives.jsx";
import { applyTheme, getStoredTheme } from "../lib/theme.js";
import { inspectSettingsReadiness } from "../lib/settingsConfig.js";
import { useAuth } from "./AuthContext.jsx";
import { runQuery, requireClient } from "../services/adminApi.js";

const NAV_ITEMS = [
  { to: "/admin", label: "Dashboard & Reports", icon: LayoutDashboard, perm: "analytics:read" },
  { to: "/admin/catalogue", label: "Catalogue & Import", icon: Package, perm: "catalogue:read" },
  { to: "/admin/inventory", label: "Suppliers & Inventory", icon: Warehouse, perm: "inventory:read" },
  { to: "/admin/pricing", label: "Pricing, GST & Promos", icon: Tag, perm: "pricing:read" },
  { to: "/admin/orders", label: "Orders, Returns & Invoices", icon: ShoppingBag, perm: "orders:read" },
  { to: "/admin/customers", label: "Customers & Reviews", icon: Users, perm: "customers:read" },
  { to: "/admin/settings", label: "Content, Shipping & Settings", icon: Settings, perm: "settings:read" },
  { to: "/admin/staff", label: "Staff Management", icon: UserCog, perm: "staff:manage" },
  { to: "/admin/governance", label: "Roles & Governance", icon: ShieldCheck, perm: "governance:manage" },
];

export function AdminLayout() {
  const auth = useAuth();
  const { pathname } = useLocation();
  const [theme, setTheme] = useState(() => getStoredTheme());
  const [mobileOpen, setMobileOpen] = useState(false);

  useEffect(() => {
    applyTheme(theme);
  }, [theme]);

  const { data: unreadCount = 0 } = useQuery({
    queryKey: ["unread-notifications-count"],
    queryFn: async () => {
      const sb = requireClient();
      const rows = await runQuery(
        sb.from("notifications").select("id").eq("delivery_status", "unread")
      );
      return rows.length;
    },
    enabled: Boolean(auth.session && auth.isAdminStaff),
  });

  const { data: settingsRows = [] } = useQuery({
    queryKey: ["unconfigured-settings-banner"],
    queryFn: async () => {
      const sb = requireClient();
      return runQuery(sb.from("settings").select("key, value_json, is_configured"));
    },
    enabled: Boolean(auth.session && auth.isAdminStaff),
  });
  const settingsDiagnostics = inspectSettingsReadiness(settingsRows);
  const unconfiguredSettings = settingsRows.filter((s) => !s.is_configured);

  const visibleNav = NAV_ITEMS.filter((item) => auth.can(item.perm) || auth.isOwner);
  const modulePath = pathname.replace(/\/+$/, "");
  const activeModule = NAV_ITEMS.find((item) => modulePath === item.to ||
    (item.to !== "/admin" && modulePath.startsWith(`${item.to}/`)));
  const canOpenModule = !activeModule || auth.can(activeModule.perm);

  const navContent = (
    <nav aria-label="Admin navigation" className="flex flex-col gap-1 p-3">
      {visibleNav.map((item) => {
        const Icon = item.icon;
        return (
          <NavLink
            key={item.to}
            to={item.to}
            end={item.to === "/admin"}
            onClick={() => setMobileOpen(false)}
            className={({ isActive }) =>
              `flex min-h-[44px] items-center gap-3 rounded-lg px-3 text-sm font-medium transition-colors ${
                isActive
                  ? "bg-[var(--ink)] text-[var(--ink-inverse)]"
                  : "text-[var(--ink)] hover:bg-[var(--soft-surface)]"
              }`
            }
          >
            <Icon className="h-4 w-4 shrink-0" aria-hidden="true" />
            <span>{item.label}</span>
          </NavLink>
        );
      })}
    </nav>
  );

  return (
    <div className="min-h-screen bg-[var(--soft-surface)] text-[var(--ink)] flex">
      <a
        href="#admin-main"
        className="sr-only focus:not-sr-only focus:fixed focus:top-2 focus:left-2 focus:z-50 rounded-md bg-[var(--ink)] px-4 py-2 text-sm font-semibold text-[var(--ink-inverse)]"
      >
        Skip to content
      </a>

      {/* Desktop / Tablet Sidebar */}
      <aside className="hidden lg:flex lg:w-[260px] lg:shrink-0 lg:flex-col border-r border-[var(--subtle-border)] bg-[var(--surface)]">
        <div className="h-16 border-b border-[var(--subtle-border)] px-5 flex items-center">
          <SeekinLogo className="h-7 w-auto" />
        </div>
        <div className="flex-1 overflow-y-auto">{navContent}</div>
        <div className="border-t border-[var(--subtle-border)] p-4 text-xs text-[var(--muted-text)]">
          <p className="font-semibold text-[var(--ink)]">{auth.profile?.full_name}</p>
          <p className="truncate">{auth.profile?.email}</p>
          <div className="mt-2 flex flex-wrap gap-1.5">
            {auth.roles.map((r) => (
              <Badge key={r} tone="accent">{r}</Badge>
            ))}
            <Badge tone={auth.isMfaVerified ? "success" : "warning"}>
              {auth.isMfaVerified ? "MFA aal2" : "aal1"}
            </Badge>
          </div>
        </div>
      </aside>

      {/* Mobile Drawer */}
      {mobileOpen ? (
        <div className="fixed inset-0 z-50 lg:hidden flex" role="dialog" aria-modal="true" aria-label="Navigation menu">
          <div className="fixed inset-0 bg-[var(--backdrop-overlay)]" onClick={() => setMobileOpen(false)} />
          <div className="relative z-10 w-[280px] max-w-[85vw] bg-[var(--surface)] h-full flex flex-col border-r border-[var(--subtle-border)]">
            <div className="h-16 border-b border-[var(--subtle-border)] px-4 flex items-center justify-between">
              <SeekinLogo className="h-7 w-auto" />
              <button
                type="button"
                aria-label="Close navigation menu"
                onClick={() => setMobileOpen(false)}
                className="h-11 w-11 inline-flex items-center justify-center rounded-lg hover:bg-[var(--soft-surface)]"
              >
                <X className="h-5 w-5" />
              </button>
            </div>
            <div className="flex-1 overflow-y-auto">{navContent}</div>
          </div>
        </div>
      ) : null}

      <div className="flex-1 min-w-0 flex flex-col">
        {/* Topbar */}
        <header className="sticky top-0 z-30 h-16 border-b border-[var(--subtle-border)] bg-[var(--surface)] px-4 lg:px-8 flex items-center justify-between gap-3">
          <div className="flex items-center gap-3">
            <button
              type="button"
              aria-label="Open navigation menu"
              onClick={() => setMobileOpen(true)}
              className="lg:hidden h-11 w-11 inline-flex items-center justify-center rounded-lg border border-[var(--control-border)] hover:bg-[var(--soft-surface)]"
            >
              <Menu className="h-5 w-5" />
            </button>
            <span className="text-xs font-semibold uppercase tracking-[0.06em] text-[var(--muted-text)]">
              SNEAKIN Owner Administration • DEMO Mode
            </span>
          </div>

          <div className="flex items-center gap-2">
            <NavLink
              to="/"
              className="hidden sm:inline-flex min-h-[38px] items-center rounded-lg border border-[var(--subtle-border)] px-3 text-xs font-semibold hover:bg-[var(--soft-surface)]"
            >
              Storefront
            </NavLink>
            <NavLink
              to="/admin/settings"
              aria-label={`Notifications (${unreadCount} unread)`}
              className="relative inline-flex h-11 w-11 items-center justify-center rounded-lg border border-[var(--subtle-border)] hover:bg-[var(--soft-surface)]"
            >
              <Bell className="h-4 w-4" aria-hidden="true" />
              {unreadCount > 0 ? (
                <span className="absolute -top-1 -right-1 rounded-full bg-[var(--strong-accent)] px-1.5 py-0.5 text-[10px] font-bold text-white">
                  {unreadCount}
                </span>
              ) : null}
            </NavLink>

            <button
              type="button"
              onClick={() => setTheme((t) => (t === "dark" ? "light" : "dark"))}
              aria-label="Toggle light or dark theme"
              className="inline-flex h-11 w-11 items-center justify-center rounded-lg border border-[var(--subtle-border)] hover:bg-[var(--soft-surface)] cursor-pointer"
            >
              {theme === "dark" ? <Sun className="h-4 w-4" /> : <Moon className="h-4 w-4" />}
            </button>

            <Button variant="secondary" size="sm" onClick={auth.signOut}>
              <LogOut className="h-3.5 w-3.5" aria-hidden="true" />
              <span className="hidden sm:inline">Sign out</span>
            </Button>
          </div>
        </header>

        {/* Unconfigured settings warning */}
        {!settingsDiagnostics.ready || unconfiguredSettings.length > 0 ? (
          <div className="border-b border-amber-500/30 bg-amber-500/10 px-4 lg:px-8 py-2.5 flex flex-wrap items-center justify-between gap-2 text-xs">
            <div className="flex items-center gap-2 font-medium text-[var(--warning)]">
              <AlertTriangle className="h-4 w-4 shrink-0" aria-hidden="true" />
              <span>
                Store settings incomplete ({unconfiguredSettings.map((s) => s.key).join(", ") || settingsDiagnostics.missingConfigs.join(", ")}).
                {!settingsDiagnostics.ready
                  ? ` Customer checkout paused: ${settingsDiagnostics.missingDetails[0] || "confirm GST & Shipping rules."}`
                  : " Checkout active; remaining optional policies unconfirmed."}
              </span>
            </div>
            <NavLink to="/admin/settings" className="font-semibold underline text-[var(--ink)]">
              Configure in Settings
            </NavLink>
          </div>
        ) : null}

        <main id="admin-main" className="flex-1 p-4 md:p-6 lg:p-8 max-w-[1440px] w-full mx-auto">
          {canOpenModule ? <Outlet /> : (
            <section aria-labelledby="admin-module-denied" className="space-y-3 p-6">
              <h1 id="admin-module-denied" className="font-display text-3xl font-bold">Admin module unavailable</h1>
              <p>Your role does not have access to this module.</p>
              <Link to="/staff/dashboard" className="inline-flex min-h-11 items-center underline">Open staff workspace</Link>
            </section>
          )}
        </main>
      </div>
    </div>
  );
}
