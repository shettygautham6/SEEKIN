import { createContext, useCallback, useContext, useEffect, useMemo, useState } from "react";
import { isSupabaseConfigured, supabase } from "../lib/supabase.js";
import { fetchMyAdminAccess } from "../services/adminApi.js";

const AuthContext = createContext(null);

const ADMIN_ROLES = new Set([
  "owner",
  "staff_manager",
  "staff_inventory",
  "staff_orders",
  "staff_support",
]);

export function AuthProvider({ children }) {
  const [state, setState] = useState({
    loading: true,
    session: null,
    access: null,
    aal: "aal1",
    nextLevel: "aal1",
    hasTotpFactor: false,
    error: null,
  });

  const refreshAccess = useCallback(async () => {
    if (!isSupabaseConfigured || !supabase) {
      setState({
        loading: false,
        session: null,
        access: null,
        aal: "aal1",
        nextLevel: "aal1",
        hasTotpFactor: false,
        error: "Supabase is not configured in .env.local.",
      });
      return;
    }

    try {
      const { data: sessionData, error: sessionErr } = await supabase.auth.getSession();
      if (sessionErr) throw sessionErr;
      const session = sessionData?.session || null;

      if (!session) {
        setState({
          loading: false,
          session: null,
          access: null,
          aal: "aal1",
          nextLevel: "aal1",
          hasTotpFactor: false,
          error: null,
        });
        return;
      }

      const [{ data: aalData }, { data: factorsData }, access] = await Promise.all([
        supabase.auth.mfa.getAuthenticatorAssuranceLevel(),
        supabase.auth.mfa.listFactors(),
        fetchMyAdminAccess(),
      ]);

      const verifiedTotp = (factorsData?.totp || []).some((f) => f.status === "verified");

      setState({
        loading: false,
        session,
        access,
        aal: aalData?.currentLevel || access?.aal || "aal1",
        nextLevel: aalData?.nextLevel || "aal1",
        hasTotpFactor: verifiedTotp,
        error: null,
      });
    } catch (err) {
      setState((prev) => ({
        ...prev,
        loading: false,
        error: err.message || "Failed to load admin session",
      }));
    }
  }, []);

  useEffect(() => {
    refreshAccess();
    if (!supabase) return;
    const { data: listener } = supabase.auth.onAuthStateChange(() => {
      refreshAccess();
    });
    return () => {
      listener?.subscription?.unsubscribe();
    };
  }, [refreshAccess]);

  const signOut = useCallback(async () => {
    if (!supabase) return;
    await supabase.auth.signOut();
    await refreshAccess();
  }, [refreshAccess]);

  const roles = useMemo(() => state.access?.roles || [], [state.access]);
  const permissions = useMemo(() => state.access?.permissions || [], [state.access]);
  const profile = state.access?.profile || null;
  const isOwner = roles.includes("owner");
  const isAdminStaff = roles.some((r) => ADMIN_ROLES.has(r));
  const isActive = Boolean(profile?.is_active);
  const isMfaVerified = state.aal === "aal2";

  const can = useCallback(
    (permCode) => {
      if (!isActive || !isAdminStaff) return false;
      if (isOwner) return true;
      return permissions.includes(permCode);
    },
    [isActive, isAdminStaff, isOwner, permissions]
  );

  return (
    <AuthContext.Provider
      value={{
        ...state,
        roles,
        permissions,
        profile,
        isOwner,
        isAdminStaff,
        isActive,
        isMfaVerified,
        can,
        refreshAccess,
        signOut,
      }}
    >
      {children}
    </AuthContext.Provider>
  );
}

// eslint-disable-next-line react-refresh/only-export-components
export function useAuth() {
  const ctx = useContext(AuthContext);
  if (!ctx) throw new Error("useAuth must be used inside AuthProvider");
  return ctx;
}
