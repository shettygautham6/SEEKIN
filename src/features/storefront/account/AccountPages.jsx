import { useCallback, useState } from "react";
import { NavLink, Outlet } from "react-router-dom";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Bell, Check, LogOut, MapPin, Package, Pencil, Plus, Trash2, User } from "lucide-react";
import { Badge, Button, Card, EmptyState, ErrorState, Input } from "../../../components/ui/Primitives.jsx";
import { DeliveryMapModal } from "../../../components/storefront/DeliveryMapModal.jsx";
import { getStockAlerts } from "../../../lib/storefrontDiscovery.js";
import {
  deleteCustomerAddress,
  fetchMyAddresses,
  fetchMyCustomerProfile,
  saveCustomerAddress,
  updateMyCustomerProfile,
} from "../../../services/storefrontApi.js";
import { useAuth } from "../../../app/AuthContext.jsx";
import { SUPPORTED_LOCALES, useLocale } from "../../../lib/i18n.js";
import { applyTheme, getStoredTheme } from "../../../lib/theme.js";
import { applyPincodeLookupToAddress, filterRealSavedAddresses } from "../../../lib/storefrontHelpers.js";
import { usePincodeAutofill } from "../../../hooks/usePincodeAutofill.js";

export function AccountLayout() {
  const auth = useAuth();
  const nav = [
    { to: "/account/orders", label: "My Orders", icon: Package },
    { to: "/account/profile", label: "Profile & Preferences", icon: User },
    { to: "/account/addresses", label: "Saved Addresses", icon: MapPin },
    { to: "/account/notifications", label: "Notifications & Alerts", icon: Bell },
  ];

  return (
    <div className="mx-auto max-w-[1440px] px-4 md:px-8 lg:px-12 py-8 grid grid-cols-1 lg:grid-cols-12 gap-8 items-start">
      <aside className="lg:col-span-3 rounded-2xl border border-[var(--subtle-border)] bg-[var(--surface)] p-4 space-y-2">
        <div className="px-3 py-2 border-b border-[var(--subtle-border)]">
          <p className="text-sm font-bold truncate">{auth.profile?.full_name || auth.session?.user?.email}</p>
          <p className="text-xs text-[var(--muted-text)] truncate">{auth.session?.user?.email}</p>
        </div>

        <nav aria-label="Account navigation" className="space-y-1 pt-1">
          {nav.map((item) => {
            const Icon = item.icon;
            return (
              <NavLink
                key={item.to}
                to={item.to}
                className={({ isActive }) =>
                  `flex min-h-[44px] items-center gap-2.5 rounded-lg px-3 text-sm font-medium ${
                    isActive ? "bg-[var(--ink)] text-[var(--ink-inverse)]" : "hover:bg-[var(--soft-surface)]"
                  }`
                }
              >
                <Icon className="h-4 w-4" aria-hidden="true" />
                <span>{item.label}</span>
              </NavLink>
            );
          })}
        </nav>

        <div className="pt-2 border-t border-[var(--subtle-border)]">
          <Button variant="secondary" size="sm" onClick={auth.signOut} className="w-full">
            <LogOut className="h-4 w-4" aria-hidden="true" /> Sign Out
          </Button>
        </div>
      </aside>

      <div className="lg:col-span-9 min-w-0">
        <Outlet />
      </div>
    </div>
  );
}

export function ProfilePage() {
  const auth = useAuth();
  const qc = useQueryClient();
  const { locale, setLocale } = useLocale();
  const userId = auth.session?.user?.id;

  const profileQuery = useQuery({
    queryKey: ["customer-profile", userId],
    queryFn: () => fetchMyCustomerProfile(userId),
    enabled: Boolean(userId),
  });

  const [fullNameDraft, setFullNameDraft] = useState(null);
  const [phoneDraft, setPhoneDraft] = useState(null);
  const [marketingDraft, setMarketingDraft] = useState(null);
  const [themePref, setThemePref] = useState(() => getStoredTheme());
  const [savedMsg, setSavedMsg] = useState("");
  const [errMsg, setErrMsg] = useState("");

  const fullName = fullNameDraft ?? (profileQuery.data?.profile?.full_name || "");
  const phone = phoneDraft ?? (profileQuery.data?.customer?.phone || profileQuery.data?.profile?.phone || "");
  const marketing = marketingDraft ?? Boolean(profileQuery.data?.customer?.marketing_consent);

  const saveMutation = useMutation({
    mutationFn: () =>
      updateMyCustomerProfile({
        userId,
        customerId: profileQuery.data.customer.id,
        fullName: fullName.trim(),
        phone: phone.trim(),
        marketingConsent: marketing,
        preferredTheme: themePref,
        preferredLocale: locale,
      }),
    onSuccess: () => {
      applyTheme(themePref);
      setErrMsg("");
      setSavedMsg("Profile preferences updated.");
      qc.invalidateQueries({ queryKey: ["customer-profile", userId] });
      auth.refreshAccess();
    },
    onError: (err) => setErrMsg(err.message),
  });

  if (profileQuery.isLoading) return <p className="text-sm text-[var(--muted-text)]">Loading profile...</p>;
  if (profileQuery.isError) return <ErrorState message={profileQuery.error.message} onRetry={profileQuery.refetch} />;

  return (
    <Card title="Profile & Preferences" subtitle="Manage your personal settings.">
      {errMsg ? <div className="mb-4"><ErrorState message={errMsg} /></div> : null}
      {savedMsg ? <p className="mb-4 text-xs font-semibold text-[var(--success)]">{savedMsg}</p> : null}

      <form
        onSubmit={(e) => {
          e.preventDefault();
          setSavedMsg("");
          saveMutation.mutate();
        }}
        className="space-y-4 max-w-lg"
      >
        <Input label="Full Name" required value={fullName} onChange={(e) => setFullNameDraft(e.target.value)} />
        <Input label="Phone" value={phone} onChange={(e) => setPhoneDraft(e.target.value)} />

        <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
          <div>
            <label htmlFor="pref-locale" className="block text-xs font-semibold uppercase text-[var(--muted-text)] mb-1">
              Preferred Language
            </label>
            <select
              id="pref-locale"
              value={locale}
              onChange={(e) => setLocale(e.target.value)}
              className="min-h-[44px] w-full rounded-lg border border-[var(--control-border)] bg-[var(--surface)] px-3 text-sm"
            >
              {SUPPORTED_LOCALES.map((loc) => (
                <option key={loc.code} value={loc.code}>{loc.label}</option>
              ))}
            </select>
          </div>
          <div>
            <label htmlFor="pref-theme" className="block text-xs font-semibold uppercase text-[var(--muted-text)] mb-1">
              Theme
            </label>
            <select
              id="pref-theme"
              value={themePref}
              onChange={(e) => setThemePref(e.target.value)}
              className="min-h-[44px] w-full rounded-lg border border-[var(--control-border)] bg-[var(--surface)] px-3 text-sm"
            >
              <option value="light">Light</option>
              <option value="dark">Dark</option>
            </select>
          </div>
        </div>

        <label className="flex items-center gap-2 text-sm cursor-pointer">
          <input type="checkbox" checked={marketing} onChange={(e) => setMarketingDraft(e.target.checked)} className="h-4 w-4" />
          <span>Receive marketing & seasonal offer alerts</span>
        </label>

        <Button type="submit" disabled={saveMutation.isPending}>
          {saveMutation.isPending ? "Saving..." : "Save Profile"}
        </Button>
      </form>
    </Card>
  );
}

export function AddressesPage() {
  const auth = useAuth();
  const qc = useQueryClient();
  const userId = auth.session?.user?.id;

  const profileQuery = useQuery({
    queryKey: ["customer-profile", userId],
    queryFn: () => fetchMyCustomerProfile(userId),
    enabled: Boolean(userId),
  });
  const addrQuery = useQuery({
    queryKey: ["customer-addresses", userId],
    queryFn: fetchMyAddresses,
    enabled: Boolean(userId),
  });

  const [formOpen, setFormOpen] = useState(false);
  const [editingId, setEditingId] = useState(null);
  const [mapOpen, setMapOpen] = useState(false);
  const [mapCoords, setMapCoords] = useState(null);
  const [form, setForm] = useState({
    label: "Home",
    recipient_name: "",
    phone: "",
    line1: "",
    line2: "",
    city: "",
    state: "",
    pincode: "",
    is_default: true,
  });
  const [err, setErr] = useState("");

  function resetForm() {
    setEditingId(null);
    setMapCoords(null);
    resetLookup();
    setForm({ label: "Home", recipient_name: "", phone: "", line1: "", line2: "", city: "", state: "", pincode: "", is_default: false });
  }

  const handleAddrPinChange = useCallback((pin) => {
    setForm((prev) => ({ ...prev, pincode: pin }));
  }, []);

  const handleAddrPinResolved = useCallback((res) => {
    setForm((prev) => applyPincodeLookupToAddress(prev, res));
  }, []);

  const { pinStatus, handlePincodeInput, resetLookup } = usePincodeAutofill({
    onPinChange: handleAddrPinChange,
    onResolved: handleAddrPinResolved,
  });

  const saveMutation = useMutation({
    mutationFn: () =>
      saveCustomerAddress({
        id: editingId || undefined,
        customerId: profileQuery.data.customer.id,
        values: form,
      }),
    onSuccess: () => {
      setErr("");
      setFormOpen(false);
      resetForm();
      qc.invalidateQueries({ queryKey: ["customer-addresses", userId] });
    },
    onError: (e) => setErr(e.message),
  });

  const setDefaultMutation = useMutation({
    mutationFn: (addr) =>
      saveCustomerAddress({
        id: addr.id,
        customerId: profileQuery.data.customer.id,
        values: { is_default: true },
      }),
    onSuccess: () => {
      setErr("");
      qc.invalidateQueries({ queryKey: ["customer-addresses", userId] });
    },
    onError: (e) => setErr(e.message),
  });

  const delMutation = useMutation({
    mutationFn: (id) => deleteCustomerAddress(id),
    onSuccess: () => qc.invalidateQueries({ queryKey: ["customer-addresses", userId] }),
    onError: (e) => setErr(e.message),
  });

  if (addrQuery.isLoading) return <p className="text-sm text-[var(--muted-text)]">Loading saved addresses...</p>;
  if (addrQuery.isError) return <ErrorState message={addrQuery.error.message} onRetry={addrQuery.refetch} />;

  const addresses = filterRealSavedAddresses(addrQuery.data || []);

  return (
    <Card
      title="Saved Delivery Addresses"
      subtitle="Protected by customer ownership RLS."
      actions={
        <Button
          size="sm"
          onClick={() => {
            if (formOpen && editingId) resetForm();
            setFormOpen((v) => !v);
          }}
        >
          <Plus className="h-4 w-4" aria-hidden="true" /> {formOpen && editingId ? "New Address" : "Add Address"}
        </Button>
      }
    >
      {err ? <div className="mb-4"><ErrorState message={err} /></div> : null}

      {formOpen ? (
        <form
          onSubmit={(e) => {
            e.preventDefault();
            if (!/^[0-9]{6}$/.test(form.pincode)) return setErr("Enter a valid 6-digit PIN code.");
            saveMutation.mutate();
          }}
          className="mb-6 rounded-xl border border-[var(--subtle-border)] bg-[var(--soft-surface)] p-4 grid grid-cols-1 sm:grid-cols-2 gap-3"
        >
          <Input label="Label" required value={form.label} onChange={(e) => setForm({ ...form, label: e.target.value })} />
          <Input label="Recipient Name" required value={form.recipient_name} onChange={(e) => setForm({ ...form, recipient_name: e.target.value })} />
          <Input label="Phone" required value={form.phone} onChange={(e) => setForm({ ...form, phone: e.target.value })} />
          <Input
            label="6-Digit PIN Code (Auto-fills City & State)"
            inputMode="numeric"
            required
            maxLength={6}
            value={form.pincode}
            onChange={(e) => handlePincodeInput(e.target.value)}
          />
          <Input label="Address Line 1 (House / Flat / Street)" required value={form.line1} onChange={(e) => setForm({ ...form, line1: e.target.value })} />
          <Input label="Address Line 2 / Landmark (Optional)" value={form.line2} onChange={(e) => setForm({ ...form, line2: e.target.value })} />
          <Input label="City" required value={form.city} onChange={(e) => setForm({ ...form, city: e.target.value })} />
          <Input label="State" required value={form.state} onChange={(e) => setForm({ ...form, state: e.target.value })} />
          {mapCoords ? (
            <p className="sm:col-span-2 text-xs text-[var(--muted-text)] font-mono">
              Pinned Coordinates: {Number(mapCoords.lat).toFixed(5)}, {Number(mapCoords.lon).toFixed(5)}
            </p>
          ) : null}
          {pinStatus.loading ? (
            <p className="sm:col-span-2 text-xs text-[var(--muted-text)]">Checking PIN {form.pincode}...</p>
          ) : pinStatus.result?.serviceable ? (
            <p className="sm:col-span-2 text-xs text-[var(--success)] font-medium">
              Auto-filled {pinStatus.result.city}, {pinStatus.result.state} from PIN {pinStatus.result.pincode}
            </p>
          ) : pinStatus.result && !pinStatus.result.serviceable ? (
            <p className="sm:col-span-2 text-xs text-[var(--warning)]">
              PIN {pinStatus.result.pincode || form.pincode} is not currently marked serviceable; enter City & State manually.
            </p>
          ) : null}
          <label className="sm:col-span-2 flex items-center gap-2 text-sm cursor-pointer">
            <input type="checkbox" checked={form.is_default} onChange={(e) => setForm({ ...form, is_default: e.target.checked })} className="h-4 w-4" />
            <span>Make default delivery address</span>
          </label>
          <div className="sm:col-span-2 flex flex-wrap gap-2 justify-between items-center">
            <Button type="button" variant="secondary" size="sm" onClick={() => setMapOpen(true)}>
              <MapPin className="h-3.5 w-3.5" aria-hidden="true" /> Update via Map
            </Button>
            <div className="flex gap-2">
              <Button type="button" variant="secondary" size="sm" onClick={() => { setFormOpen(false); resetForm(); }}>Cancel</Button>
              <Button type="submit" size="sm" disabled={saveMutation.isPending}>
                {saveMutation.isPending ? "Saving..." : editingId ? "Update Address" : "Save Address"}
              </Button>
            </div>
          </div>
        </form>
      ) : null}

      {addresses.length === 0 ? (
        <EmptyState title="No saved addresses yet" description="Add an address here or enter one during checkout." />
      ) : (
        <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
          {addresses.map((a) => (
            <div key={a.id} className="rounded-xl border border-[var(--subtle-border)] p-4 flex flex-col justify-between gap-3 text-sm">
              <div className="flex justify-between items-start gap-3">
                <div className="space-y-1">
                  <div className="flex items-center gap-2">
                    <span className="font-bold">{a.label}</span>
                    {a.is_default ? <Badge tone="accent">Default</Badge> : null}
                  </div>
                  <p className="font-medium">{a.recipient_name} • {a.phone}</p>
                  <p className="text-xs text-[var(--muted-text)]">{a.line1}{a.line2 ? `, ${a.line2}` : ""}</p>
                  <p className="text-xs text-[var(--muted-text)]">{a.city}, {a.state} — {a.pincode}</p>
                </div>
                <button
                  type="button"
                  aria-label="Delete address"
                  onClick={() => delMutation.mutate(a.id)}
                  className="inline-flex h-10 w-10 shrink-0 items-center justify-center rounded-lg text-[var(--error)] hover:bg-[var(--soft-surface)] cursor-pointer"
                >
                  <Trash2 className="h-4 w-4" />
                </button>
              </div>
              <div className="flex flex-wrap gap-2 border-t border-[var(--subtle-border)] pt-2">
                <Button
                  type="button"
                  size="sm"
                  variant="secondary"
                  onClick={() => {
                    setEditingId(a.id);
                    setForm({
                      label: a.label || "Home",
                      recipient_name: a.recipient_name || "",
                      phone: a.phone || "",
                      line1: a.line1 || "",
                      line2: a.line2 || "",
                      city: a.city || "",
                      state: a.state || "",
                      pincode: a.pincode || "",
                      is_default: Boolean(a.is_default),
                    });
                    setFormOpen(true);
                  }}
                >
                  <Pencil className="h-3.5 w-3.5" aria-hidden="true" /> Edit
                </Button>
                {!a.is_default ? (
                  <Button
                    type="button"
                    size="sm"
                    variant="ghost"
                    disabled={setDefaultMutation.isPending}
                    onClick={() => setDefaultMutation.mutate(a)}
                  >
                    <Check className="h-3.5 w-3.5" aria-hidden="true" /> Set Default
                  </Button>
                ) : null}
              </div>
            </div>
          ))}
        </div>
      )}

      <DeliveryMapModal
        key={mapOpen ? `acct-map-${form.pincode}-${form.city}` : "acct-map-closed"}
        open={mapOpen}
        onClose={() => setMapOpen(false)}
        initialQuery={[form.line1, form.city, form.state, form.pincode].filter(Boolean).join(", ")}
        onApplyAddress={(mapped) => {
          if (Number.isFinite(mapped.lat) && Number.isFinite(mapped.lon)) {
            setMapCoords({ lat: mapped.lat, lon: mapped.lon });
          }
          setForm((prev) => ({
            ...prev,
            line1: mapped.line1 || prev.line1,
            line2: mapped.line2 || prev.line2,
            city: mapped.city || prev.city,
            state: mapped.state || prev.state,
            pincode: mapped.pincode || prev.pincode,
          }));
          if (mapped.pincode && mapped.pincode.length === 6) {
            handlePincodeInput(mapped.pincode);
          }
        }}
      />
    </Card>
  );
}


export function AccountNotificationsPage() {
  const [alerts] = useState(() => getStockAlerts());

  return (
    <div className="space-y-6">
      <Card title="Notifications & Back-in-Stock Alerts" subtitle="In-app demonstration notifications and saved size restock alerts (no external email/SMS sent).">
        {alerts.length === 0 ? (
          <EmptyState
            title="No alerts saved yet"
            description="When a sneaker size is out of stock on the Product Detail page, click Notify Me to save an in-app restock reminder."
          />
        ) : (
          <ul className="divide-y divide-[var(--subtle-border)] text-xs">
            {alerts.map((al) => (
              <li key={al.variantId} className="py-3 flex flex-wrap items-center justify-between gap-2">
                <div>
                  <p className="font-semibold text-[var(--ink)]">{al.productTitle}</p>
                  <p className="text-[var(--muted-text)]">Variant: {al.variantLabel} • Saved {new Date(al.savedAt).toLocaleDateString()}</p>
                </div>
                <Badge tone="neutral">Demo Restock Alert</Badge>
              </li>
            ))}
          </ul>
        )}
      </Card>
    </div>
  );
}
