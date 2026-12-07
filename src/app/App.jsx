import { lazy, Suspense } from "react";
import { Navigate, Route, Routes } from "react-router-dom";
import { AuthProvider } from "./AuthContext.jsx";
import { CustomerProvider } from "./CustomerContext.jsx";
import { LocaleProvider } from "../lib/i18n.js";
import { ProtectedRoute } from "./ProtectedRoute.jsx";
import { CustomerRoute } from "./CustomerRoute.jsx";
import { StaffRoute } from "./StaffRoute.jsx";
import { AdminLayout } from "./AdminLayout.jsx";
import { StaffLayout } from "./StaffLayout.jsx";
import { StorefrontLayout } from "./StorefrontLayout.jsx";
import { LoginPage } from "../features/admin/auth/LoginPage.jsx";
import { MfaPage } from "../features/admin/auth/MfaPage.jsx";

// Storefront pages (lazy-loaded)
const SneakerReferencePage = lazy(() =>
  import("../features/storefront/content/SneakerReferencePage.jsx").then((module) => ({ default: module.SneakerReferencePage }))
);
const HomePage = lazy(() => import("../features/storefront/home/HomePage.jsx").then((m) => ({ default: m.HomePage })));
const CatalogueBrowsePage = lazy(() =>
  import("../features/storefront/catalogue/CatalogueBrowsePage.jsx").then((m) => ({ default: m.CatalogueBrowsePage }))
);
const ComparePage = lazy(() =>
  import("../features/storefront/catalogue/ComparePage.jsx").then((m) => ({ default: m.ComparePage }))
);
const ProductDetailPage = lazy(() =>
  import("../features/storefront/product/ProductDetailPage.jsx").then((m) => ({ default: m.ProductDetailPage }))
);
const CartPage = lazy(() =>
  import("../features/storefront/cart/CartWishlistPages.jsx").then((m) => ({ default: m.CartPage }))
);
const WishlistPage = lazy(() =>
  import("../features/storefront/cart/CartWishlistPages.jsx").then((m) => ({ default: m.WishlistPage }))
);
const CheckoutPage = lazy(() =>
  import("../features/storefront/checkout/CheckoutPage.jsx").then((m) => ({ default: m.CheckoutPage }))
);
const OrderConfirmationPage = lazy(() =>
  import("../features/storefront/checkout/OrderConfirmationPage.jsx").then((m) => ({
    default: m.OrderConfirmationPage,
  }))
);
const TrackOrderPage = lazy(() =>
  import("../features/storefront/orders/TrackOrderPage.jsx").then((m) => ({ default: m.TrackOrderPage }))
);
const CustomerLoginPage = lazy(() =>
  import("../features/storefront/account/CustomerAuthPages.jsx").then((m) => ({ default: m.CustomerLoginPage }))
);
const CustomerRegisterPage = lazy(() =>
  import("../features/storefront/account/CustomerAuthPages.jsx").then((m) => ({ default: m.CustomerRegisterPage }))
);
const ForgotPasswordPage = lazy(() =>
  import("../features/storefront/account/CustomerAuthPages.jsx").then((m) => ({ default: m.ForgotPasswordPage }))
);
const ResetPasswordPage = lazy(() =>
  import("../features/storefront/account/CustomerAuthPages.jsx").then((m) => ({ default: m.ResetPasswordPage }))
);
const AccountLayout = lazy(() =>
  import("../features/storefront/account/AccountPages.jsx").then((m) => ({ default: m.AccountLayout }))
);
const ProfilePage = lazy(() =>
  import("../features/storefront/account/AccountPages.jsx").then((m) => ({ default: m.ProfilePage }))
);
const AddressesPage = lazy(() =>
  import("../features/storefront/account/AccountPages.jsx").then((m) => ({ default: m.AddressesPage }))
);
const AccountNotificationsPage = lazy(() =>
  import("../features/storefront/account/AccountPages.jsx").then((m) => ({ default: m.AccountNotificationsPage }))
);
const CustomerOrdersListPage = lazy(() =>
  import("../features/storefront/orders/CustomerOrdersPage.jsx").then((m) => ({ default: m.CustomerOrdersListPage }))
);
const CustomerOrderDetailPage = lazy(() =>
  import("../features/storefront/orders/CustomerOrdersPage.jsx").then((m) => ({ default: m.CustomerOrderDetailPage }))
);
const OffersPage = lazy(() =>
  import("../features/storefront/content/ContentPages.jsx").then((m) => ({ default: m.OffersPage }))
);
const PolicyPage = lazy(() =>
  import("../features/storefront/content/ContentPages.jsx").then((m) => ({ default: m.PolicyPage }))
);
const HelpPage = lazy(() =>
  import("../features/storefront/content/ContentPages.jsx").then((m) => ({ default: m.HelpPage }))
);
const NotFoundPage = lazy(() =>
  import("../features/storefront/content/NotFoundPage.jsx").then((m) => ({ default: m.NotFoundPage }))
);

// Admin pages (preserved under /admin/*)
const DashboardPage = lazy(() =>
  import("../features/admin/dashboard/DashboardPage.jsx").then((m) => ({ default: m.DashboardPage }))
);
const CataloguePage = lazy(() =>
  import("../features/admin/catalogue/CataloguePage.jsx").then((m) => ({ default: m.CataloguePage }))
);
const InventoryPage = lazy(() =>
  import("../features/admin/inventory/InventoryPage.jsx").then((m) => ({ default: m.InventoryPage }))
);
const PricingPage = lazy(() =>
  import("../features/admin/pricing/PricingPage.jsx").then((m) => ({ default: m.PricingPage }))
);
const OrdersPage = lazy(() =>
  import("../features/admin/orders/OrdersPage.jsx").then((m) => ({ default: m.OrdersPage }))
);
const CustomersPage = lazy(() =>
  import("../features/admin/customers/CustomersPage.jsx").then((m) => ({ default: m.CustomersPage }))
);
const SettingsPage = lazy(() =>
  import("../features/admin/settings/SettingsPage.jsx").then((m) => ({ default: m.SettingsPage }))
);
const GovernancePage = lazy(() =>
  import("../features/admin/governance/GovernancePage.jsx").then((m) => ({ default: m.GovernancePage }))
);
const AdminStaffDirectoryPage = lazy(() =>
  import("../features/admin/staff/AdminStaffPages.jsx").then((m) => ({ default: m.AdminStaffDirectoryPage }))
);
const AdminStaffCreatePage = lazy(() =>
  import("../features/admin/staff/AdminStaffPages.jsx").then((m) => ({ default: m.AdminStaffCreatePage }))
);
const AdminStaffDetailPage = lazy(() =>
  import("../features/admin/staff/AdminStaffPages.jsx").then((m) => ({ default: m.AdminStaffDetailPage }))
);
const AdminStaffRolesPage = lazy(() =>
  import("../features/admin/staff/AdminStaffPages.jsx").then((m) => ({ default: m.AdminStaffRolesPage }))
);
const AdminStaffTasksPage = lazy(() =>
  import("../features/admin/staff/AdminStaffPages.jsx").then((m) => ({ default: m.AdminStaffTasksPage }))
);
const AdminStaffReportsPage = lazy(() =>
  import("../features/admin/staff/AdminStaffPages.jsx").then((m) => ({ default: m.AdminStaffReportsPage }))
);

// Phase 3 Staff Panel Lazy Pages
const StaffLoginPage = lazy(() =>
  import("../features/staff/auth/StaffAuthPages.jsx").then((m) => ({ default: m.StaffLoginPage }))
);
const StaffMfaPage = lazy(() =>
  import("../features/staff/auth/StaffAuthPages.jsx").then((m) => ({ default: m.StaffMfaPage }))
);
const StaffActivatePage = lazy(() =>
  import("../features/staff/auth/StaffAuthPages.jsx").then((m) => ({ default: m.StaffActivatePage }))
);
const StaffForgotPasswordPage = lazy(() =>
  import("../features/staff/auth/StaffAuthPages.jsx").then((m) => ({ default: m.StaffForgotPasswordPage }))
);
const StaffResetPasswordPage = lazy(() =>
  import("../features/staff/auth/StaffAuthPages.jsx").then((m) => ({ default: m.StaffResetPasswordPage }))
);
const StaffAccessDeniedPage = lazy(() =>
  import("../features/staff/auth/StaffAuthPages.jsx").then((m) => ({ default: m.StaffAccessDeniedPage }))
);
const StaffDashboardPage = lazy(() =>
  import("../features/staff/dashboard/StaffDashboardPage.jsx").then((m) => ({ default: m.StaffDashboardPage }))
);
const StaffOrdersListPage = lazy(() =>
  import("../features/staff/orders/StaffOrdersPages.jsx").then((m) => ({ default: m.StaffOrdersListPage }))
);
const StaffOrderDetailPage = lazy(() =>
  import("../features/staff/orders/StaffOrdersPages.jsx").then((m) => ({ default: m.StaffOrderDetailPage }))
);
const StaffProductsPage = lazy(() =>
  import("../features/staff/catalogue/StaffCataloguePages.jsx").then((m) => ({ default: m.StaffProductsPage }))
);
const StaffInventoryPage = lazy(() =>
  import("../features/staff/inventory/StaffInventoryPages.jsx").then((m) => ({ default: m.StaffInventoryPage }))
);
const StaffCustomersListPage = lazy(() =>
  import("../features/staff/customers/StaffCustomersPages.jsx").then((m) => ({ default: m.StaffCustomersListPage }))
);
const StaffCustomerDetailPage = lazy(() =>
  import("../features/staff/customers/StaffCustomersPages.jsx").then((m) => ({ default: m.StaffCustomerDetailPage }))
);
const StaffSupportListPage = lazy(() =>
  import("../features/staff/support/StaffSupportPages.jsx").then((m) => ({ default: m.StaffSupportListPage }))
);
const StaffSupportDetailPage = lazy(() =>
  import("../features/staff/support/StaffSupportPages.jsx").then((m) => ({ default: m.StaffSupportDetailPage }))
);
const StaffShipmentsReturnsPage = lazy(() =>
  import("../features/staff/shipments/StaffShipmentsReturnsPages.jsx").then((m) => ({ default: m.StaffShipmentsReturnsPage }))
);
const StaffTasksPage = lazy(() =>
  import("../features/staff/tasks/StaffTasksNotificationsPages.jsx").then((m) => ({ default: m.StaffTasksPage }))
);
const StaffNotificationsPage = lazy(() =>
  import("../features/staff/tasks/StaffTasksNotificationsPages.jsx").then((m) => ({ default: m.StaffNotificationsPage }))
);
const StaffActivityPage = lazy(() =>
  import("../features/staff/reports/StaffProfileActivityReportsPages.jsx").then((m) => ({ default: m.StaffActivityPage }))
);
const StaffReportsPage = lazy(() =>
  import("../features/staff/reports/StaffProfileActivityReportsPages.jsx").then((m) => ({ default: m.StaffReportsPage }))
);
const StaffProfileSecurityPage = lazy(() =>
  import("../features/staff/reports/StaffProfileActivityReportsPages.jsx").then((m) => ({ default: m.StaffProfileSecurityPage }))
);

function RouteFallback() {
  return <p className="p-6 text-sm text-[var(--muted-text)]">Loading...</p>;
}

export function App() {
  return (
    <AuthProvider>
      <LocaleProvider>
        <CustomerProvider>
          <Suspense fallback={<RouteFallback />}>
            <Routes>
              {/* Public & Customer Storefront Routes */}
              <Route path="/" element={<StorefrontLayout />}>
                <Route index element={<HomePage />} />
                <Route path="shop" element={<CatalogueBrowsePage routeMode="shop" />} />
                <Route path="search" element={<CatalogueBrowsePage routeMode="search" />} />
                <Route path="category/:slug" element={<CatalogueBrowsePage routeMode="category" />} />
                <Route path="collections/:slug" element={<CatalogueBrowsePage routeMode="collection" />} />
                <Route path="department/:slug" element={<CatalogueBrowsePage routeMode="department" />} />
                <Route path="departments/:slug" element={<CatalogueBrowsePage routeMode="department" />} />
                <Route path="brand/:slug" element={<CatalogueBrowsePage routeMode="brand" />} />
                <Route path="brands/:slug" element={<CatalogueBrowsePage routeMode="brand" />} />
                <Route path="activities/:slug" element={<CatalogueBrowsePage routeMode="activity" />} />
                <Route path="b2b" element={<Navigate to="/shop" replace />} />
                <Route path="b2b/*" element={<Navigate to="/shop" replace />} />
                <Route path="product/:slug" element={<ProductDetailPage />} />
                <Route path="compare" element={<ComparePage />} />
                <Route path="cart" element={<CartPage />} />
                <Route path="wishlist" element={<WishlistPage />} />
                <Route path="checkout" element={<CheckoutPage mode="retail" />} />
                <Route path="order-confirmation" element={<OrderConfirmationPage />} />
                <Route path="track-order" element={<TrackOrderPage />} />
                <Route path="offers" element={<OffersPage />} />
                <Route path="sneaker-guide" element={<SneakerReferencePage />} />
                <Route path="help" element={<HelpPage />} />
                <Route path="policies/:key" element={<PolicyPage />} />

                <Route path="login" element={<CustomerLoginPage />} />
                <Route path="register" element={<CustomerRegisterPage />} />
                <Route path="forgot-password" element={<ForgotPasswordPage />} />
                <Route path="reset-password" element={<ResetPasswordPage />} />

                <Route
                  path="account"
                  element={
                    <CustomerRoute>
                      <AccountLayout />
                    </CustomerRoute>
                  }
                >
                  <Route index element={<Navigate to="/account/orders" replace />} />
                  <Route path="profile" element={<ProfilePage />} />
                  <Route path="addresses" element={<AddressesPage />} />
                  <Route path="orders" element={<CustomerOrdersListPage />} />
                  <Route path="orders/:id" element={<CustomerOrderDetailPage />} />
                  <Route path="notifications" element={<AccountNotificationsPage />} />
                </Route>

                <Route path="*" element={<NotFoundPage />} />
              </Route>

              {/* Protected Owner/Staff Admin Panel Routes (/admin/*) */}
              <Route path="/admin/login" element={<LoginPage />} />
              <Route path="/admin/mfa" element={<MfaPage />} />

              <Route
                path="/admin"
                element={
                  <ProtectedRoute requireMfa>
                    <AdminLayout />
                  </ProtectedRoute>
                }
              >
                <Route index element={<DashboardPage />} />
                <Route path="catalogue" element={<CataloguePage />} />
                <Route path="inventory" element={<InventoryPage />} />
                <Route path="pricing" element={<PricingPage />} />
                <Route path="orders" element={<OrdersPage />} />
                <Route path="customers" element={<CustomersPage />} />
                <Route path="marketplace" element={<Navigate to="/admin" replace />} />
                <Route path="settings" element={<SettingsPage />} />
                <Route path="governance" element={<GovernancePage />} />
                <Route path="staff" element={<AdminStaffDirectoryPage />} />
                <Route path="staff/create" element={<AdminStaffCreatePage />} />
                <Route path="staff/roles" element={<AdminStaffRolesPage />} />
                <Route path="staff/tasks" element={<AdminStaffTasksPage />} />
                <Route path="staff/reports" element={<AdminStaffReportsPage />} />
                <Route path="staff/:id" element={<AdminStaffDetailPage initialTab="profile" />} />
                <Route path="staff/:id/permissions" element={<AdminStaffDetailPage initialTab="permissions" />} />
                <Route path="staff/:id/activity" element={<AdminStaffDetailPage initialTab="activity" />} />
              </Route>

              {/* Staff Panel Auth & Operations Routes (/staff/*) */}
              <Route path="/staff/login" element={<StaffLoginPage />} />
              <Route path="/staff/activate" element={<StaffActivatePage />} />
              <Route path="/staff/mfa" element={<StaffMfaPage />} />
              <Route path="/staff/forgot-password" element={<StaffForgotPasswordPage />} />
              <Route path="/staff/reset-password" element={<StaffResetPasswordPage />} />
              <Route path="/staff/access-denied" element={<StaffAccessDeniedPage />} />

              <Route
                path="/staff"
                element={
                  <StaffRoute requireMfa>
                    <StaffLayout />
                  </StaffRoute>
                }
              >
                <Route index element={<Navigate to="/staff/dashboard" replace />} />
                <Route path="dashboard" element={<StaffRoute perm="dashboard:read"><StaffDashboardPage /></StaffRoute>} />
                <Route path="orders" element={<StaffRoute perm="orders:read"><StaffOrdersListPage /></StaffRoute>} />
                <Route path="orders/:id" element={<StaffRoute perm="orders:read"><StaffOrderDetailPage /></StaffRoute>} />
                <Route path="products" element={<StaffRoute perm="catalogue:read"><StaffProductsPage /></StaffRoute>} />
                <Route path="products/:id" element={<StaffRoute perm="catalogue:read"><StaffProductsPage /></StaffRoute>} />
                <Route path="inventory" element={<StaffRoute perm="inventory:read"><StaffInventoryPage initialTab="stock" /></StaffRoute>} />
                <Route path="inventory/movements" element={<StaffRoute perm="inventory:read"><StaffInventoryPage initialTab="movements" /></StaffRoute>} />
                <Route path="inventory/receiving" element={<StaffRoute perm="inventory:read"><StaffInventoryPage initialTab="receiving" /></StaffRoute>} />
                <Route path="customers" element={<StaffRoute perm="customers:read"><StaffCustomersListPage /></StaffRoute>} />
                <Route path="customers/:id" element={<StaffRoute perm="customers:read"><StaffCustomerDetailPage /></StaffRoute>} />
                <Route path="support" element={<StaffRoute perm="support:read"><StaffSupportListPage /></StaffRoute>} />
                <Route path="support/:id" element={<StaffRoute perm="support:read"><StaffSupportDetailPage /></StaffRoute>} />
                <Route path="shipments" element={<StaffRoute anyPerms={["shipments:read", "returns:read"]}><StaffShipmentsReturnsPage /></StaffRoute>} />
                <Route path="shipments/:id" element={<StaffRoute anyPerms={["shipments:read", "returns:read"]}><StaffShipmentsReturnsPage /></StaffRoute>} />
                <Route path="tasks" element={<StaffRoute perm="tasks:read"><StaffTasksPage /></StaffRoute>} />
                <Route path="tasks/:id" element={<StaffRoute perm="tasks:read"><StaffTasksPage /></StaffRoute>} />
                <Route path="notifications" element={<StaffNotificationsPage />} />
                <Route path="activity" element={<StaffActivityPage />} />
                <Route path="reports" element={<StaffRoute anyPerms={["reports:self_read", "reports:team_read"]}><StaffReportsPage /></StaffRoute>} />
                <Route path="profile" element={<StaffProfileSecurityPage />} />
                <Route path="security" element={<StaffProfileSecurityPage />} />
              </Route>
            </Routes>
          </Suspense>
        </CustomerProvider>
      </LocaleProvider>
    </AuthProvider>
  );
}

export default App;
