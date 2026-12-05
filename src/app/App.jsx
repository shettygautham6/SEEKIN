import { lazy, Suspense } from "react";
import { Navigate, Route, Routes } from "react-router-dom";
import { AuthProvider } from "./AuthContext.jsx";
import { CustomerProvider } from "./CustomerContext.jsx";
import { LocaleProvider } from "../lib/i18n.js";
import { ProtectedRoute } from "./ProtectedRoute.jsx";
import { CustomerRoute } from "./CustomerRoute.jsx";
import { AdminLayout } from "./AdminLayout.jsx";
import { StorefrontLayout } from "./StorefrontLayout.jsx";
import { LoginPage } from "../features/admin/auth/LoginPage.jsx";
import { MfaPage } from "../features/admin/auth/MfaPage.jsx";

// Storefront pages (lazy-loaded)
const HomePage = lazy(() => import("../features/storefront/home/HomePage.jsx").then((m) => ({ default: m.HomePage })));
const CatalogueBrowsePage = lazy(() =>
  import("../features/storefront/catalogue/CatalogueBrowsePage.jsx").then((m) => ({ default: m.CatalogueBrowsePage }))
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
const MarketplacePage = lazy(() =>
  import("../features/admin/marketplace/MarketplacePage.jsx").then((m) => ({ default: m.MarketplacePage }))
);
const SettingsPage = lazy(() =>
  import("../features/admin/settings/SettingsPage.jsx").then((m) => ({ default: m.SettingsPage }))
);
const GovernancePage = lazy(() =>
  import("../features/admin/governance/GovernancePage.jsx").then((m) => ({ default: m.GovernancePage }))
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
                <Route path="b2b" element={<CatalogueBrowsePage routeMode="b2b" />} />
                <Route path="b2b/checkout" element={<CheckoutPage mode="wholesale" />} />
                <Route path="product/:slug" element={<ProductDetailPage />} />
                <Route path="cart" element={<CartPage />} />
                <Route path="wishlist" element={<WishlistPage />} />
                <Route path="checkout" element={<CheckoutPage mode="retail" />} />
                <Route path="order-confirmation" element={<OrderConfirmationPage />} />
                <Route path="track-order" element={<TrackOrderPage />} />
                <Route path="offers" element={<OffersPage />} />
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
                <Route path="marketplace" element={<MarketplacePage />} />
                <Route path="settings" element={<SettingsPage />} />
                <Route path="governance" element={<GovernancePage />} />
              </Route>
            </Routes>
          </Suspense>
        </CustomerProvider>
      </LocaleProvider>
    </AuthProvider>
  );
}

export default App;
