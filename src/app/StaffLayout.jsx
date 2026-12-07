import { useEffect, useState } from "react";
import { NavLink, Outlet, useNavigate } from "react-router-dom";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import {
  Activity,
  BarChart3,
  Bell,
  CheckSquare,
  Headphones,
  LayoutDashboard,
  LogOut,
  Menu,
  Moon,
  Package,
  ShoppingBag,
  Sun,
  Truck,
  UserCheck,
  Users,
  Warehouse,
  X,
} from "lucide-react";
import { SeekinLogo } from "../components/ui/SeekinLogo.jsx";
import { Badge, Button } from "../components/ui/Primitives.jsx";
import { applyTheme, getStoredTheme } from "../lib/theme.js";
import { useAuth } from "./AuthContext.jsx";
import { filterStaffNavItems } from "../lib/staffHelpers.js";
import { fetchStaffNotifications } from "../services/staffApi.js";

const STAFF_NAV_ITEMS = [
  { to: "/staff/dashboard", label: "Dashboard", icon: LayoutDashboard, perm: "dashboard:read" },
  { to: "/staff/orders", label: "Orders & Packing", icon: ShoppingBag, perm: "orders:read" },
  { to: "/staff/shipments", label: "Shipments & Returns", icon: Truck, anyPerms: ["shipments:read", "returns:read"] },
  { to: "/staff/products", label: "Catalogue", icon: Package, perm: "catalogue:read" },
  { to: "/staff/inventory", label: "Inventory & Stock", icon: Warehouse, perm: "inventory:read" },
  { to: "/staff/customers", label: "Customers", icon: Users, perm: "customers:read" },
  { to: "/staff/support", label: "Support Tickets", icon: Headphones, perm: "support:read" },
  { to: "/staff/tasks", label: "My Tasks", icon: CheckSquare, perm: "tasks:read" },
  { to: "/staff/notifications", label: "Notifications", icon: Bell },
  { to: "/staff/activity", label: "Activity History", icon: Activity },
  { to: "/staff/reports", label: "Performance Reports", icon: BarChart3, anyPerms: ["reports:self_read", "reports:team_read"] },
  { to: "/staff/profile", label: "Profile & Security", icon: UserCheck },
];

export function StaffLayout() {
  const auth = useAuth();
  const qc = useQueryClient();
  const navigate = useNavigate();
  const [theme, setTheme] = useState(() => getStoredTheme());
  const [mobileOpen, setMobileOpen] = useState(false);

  useEffect(() => {
    applyTheme(theme);
  }, [theme]);

  const { data: notifications = [] } = useQuery({
    queryKey: ["staff-notifications"],
    queryFn: fetchStaffNotifications,
    enabled: Boolean(auth.session && auth.isStaffActive),
    refetchInterval: 45000,
  });

  const unreadCount = notifications.filter((n) => !n.is_read).length;
  const visibleNav = filterStaffNavItems(STAFF_NAV_ITEMS, auth.can);
  const staffLabel = auth.staffProfile
    ? `${auth.staffProfile.first_name} ${auth.staffProfile.last_name}`.trim()
    : auth.profile?.full_name || "Staff Member";

  async function handleSignOut() {
    qc.clear();
    await auth.signOut();
    navigate("/staff/login", { replace: true });
  }

  return (
    <div className="min-h-screen bg-[var(--canvas)] text-[var(--ink)] flex flex-col md:flex-row">
      {/* Desktop Sidebar */}
      <aside className="hidden md:flex md:w-64 md:flex-col border-r border-[var(--subtle-border)] bg-[var(--soft-surface)] shrink-0">
        <div className="p-5 border-b border-[var(--subtle-border)]">
          <SeekinLogo className="h-7 w-auto" />
          <p className="mt-2 text-[11px] font-semibold uppercase tracking-[0.06em] text-[var(--strong-accent)]">
            Staff Operations Panel
          </p>
        </div>

        <nav aria-label="Staff navigation" className="flex-1 p-3 space-y-1 overflow-y-auto">
          {visibleNav.map((item) => {
            const Icon = item.icon;
            return (
              <NavLink
                key={item.to}
                to={item.to}
                className={({ isActive }) =>
                  `flex min-h-[44px] items-center gap-3 rounded-lg px-3 py-2 text-xs font-medium transition-colors ${
                    isActive
                      ? "bg-[var(--ink)] text-[var(--ink-inverse)]"
                      : "text-[var(--muted-text)] hover:bg-[var(--surface)] hover:text-[var(--ink)]"
                  }`
                }
              >
                <Icon className="h-4 w-4 shrink-0" aria-hidden="true" />
                <span>{item.label}</span>
                {item.to === "/staff/notifications" && unreadCount > 0 ? (
                  <Badge tone="accent" className="ml-auto">{unreadCount}</Badge>
                ) : null}
              </NavLink>
            );
          })}
        </nav>

        <div className="p-4 border-t border-[var(--subtle-border)] space-y-2 text-xs">
          <p className="font-semibold truncate">{staffLabel}</p>
          <div className="flex flex-wrap gap-1">
            {auth.staffProfile?.staff_code ? <Badge tone="neutral">{auth.staffProfile.staff_code}</Badge> : null}
            {auth.roles.filter((r) => r !== "customer").map((r) => (
              <Badge key={r} tone="accent">{r}</Badge>
            ))}
          </div>
        </div>
      </aside>

      {/* Mobile Drawer */}
      {mobileOpen ? (
        <div className="fixed inset-0 z-50 flex md:hidden" role="dialog" aria-modal="true" aria-label="Staff mobile menu">
          <div className="fixed inset-0 bg-black/50" onClick={() => setMobileOpen(false)} />
          <div className="relative z-10 w-72 max-w-[85vw] bg-[var(--surface)] h-full flex flex-col p-4 overflow-y-auto">
            <div className="flex items-center justify-between pb-4 border-b border-[var(--subtle-border)]">
              <SeekinLogo className="h-6 w-auto" />
              <button
                type="button"
                aria-label="Close staff menu"
                onClick={() => setMobileOpen(false)}
                className="min-h-[44px] min-w-[44px] inline-flex items-center justify-center rounded-lg"
              >
                <X className="h-5 w-5" />
              </button>
            </div>
            <nav className="mt-4 space-y-1 flex-1">
              {visibleNav.map((item) => {
                const Icon = item.icon;
                return (
                  <NavLink
                    key={item.to}
                    to={item.to}
                    onClick={() => setMobileOpen(false)}
                    className={({ isActive }) =>
                      `flex min-h-[44px] items-center gap-3 rounded-lg px-3 py-2 text-sm font-medium ${
                        isActive ? "bg-[var(--ink)] text-[var(--ink-inverse)]" : "text-[var(--ink)] hover:bg-[var(--soft-surface)]"
                      }`
                    }
                  >
                    <Icon className="h-4 w-4" aria-hidden="true" />
                    <span>{item.label}</span>
                  </NavLink>
                );
              })}
            </nav>
          </div>
        </div>
      ) : null}

      {/* Main Content Area */}
      <div className="flex-1 flex flex-col min-w-0">
        <header className="h-16 border-b border-[var(--subtle-border)] bg-[var(--surface)] px-4 md:px-6 flex items-center justify-between gap-3 sticky top-0 z-30">
          <div className="flex items-center gap-3">
            <button
              type="button"
              aria-label="Open staff menu"
              onClick={() => setMobileOpen(true)}
              className="md:hidden min-h-[44px] min-w-[44px] inline-flex items-center justify-center rounded-lg border border-[var(--subtle-border)]"
            >
              <Menu className="h-5 w-5" />
            </button>
            <div className="hidden sm:flex items-center gap-2 text-xs text-[var(--muted-text)]">
              <span>Portal:</span>
              <strong className="text-[var(--ink)]">SNEAKIN Staff Operations</strong>
              <Badge tone="success">MFA aal2</Badge>
            </div>
          </div>

          <div className="flex items-center gap-2">
            {auth.isOwner ? (
              <NavLink
                to="/admin/staff"
                className="inline-flex min-h-[40px] items-center rounded-lg border border-[var(--subtle-border)] px-3 text-xs font-semibold hover:bg-[var(--soft-surface)]"
              >
                Owner Admin
              </NavLink>
            ) : null}
            <NavLink
              to="/staff/notifications"
              aria-label="Staff notifications"
              className="relative min-h-[44px] min-w-[44px] inline-flex items-center justify-center rounded-lg border border-[var(--subtle-border)] hover:bg-[var(--soft-surface)]"
            >
              <Bell className="h-4 w-4" />
              {unreadCount > 0 ? (
                <span className="absolute -top-1 -right-1 rounded-full bg-[var(--energy-pink)] px-1.5 text-[10px] font-bold text-white">
                  {unreadCount}
                </span>
              ) : null}
            </NavLink>
            <button
              type="button"
              aria-label={`Switch to ${theme === "dark" ? "light" : "dark"} theme`}
              onClick={() => setTheme((t) => (t === "dark" ? "light" : "dark"))}
              className="min-h-[44px] min-w-[44px] inline-flex items-center justify-center rounded-lg border border-[var(--subtle-border)] hover:bg-[var(--soft-surface)]"
            >
              {theme === "dark" ? <Sun className="h-4 w-4" /> : <Moon className="h-4 w-4" />}
            </button>
            <Button variant="secondary" onClick={handleSignOut}>
              <LogOut className="h-4 w-4 mr-1" aria-hidden="true" /> Sign Out
            </Button>
          </div>
        </header>

        <main className="flex-1 p-4 md:p-6 lg:p-8 max-w-[1440px] w-full mx-auto">
          <Outlet />
        </main>
      </div>
    </div>
  );
}
