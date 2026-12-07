import { Navigate, useLocation } from "react-router-dom";
import { useAuth } from "./AuthContext.jsx";
import { Button, Card, ErrorState } from "../components/ui/Primitives.jsx";

export function StaffRoute({ children, requireMfa = true, perm = null, anyPerms = null }) {
  const auth = useAuth();
  const location = useLocation();

  if (auth.loading) {
    return (
      <div className="min-h-screen flex items-center justify-center bg-[var(--soft-surface)] p-6">
        <p className="text-sm font-medium text-[var(--muted-text)]">Verifying staff session...</p>
      </div>
    );
  }

  if (!auth.session) {
    return <Navigate to="/staff/login" state={{ from: location.pathname }} replace />;
  }

  if (auth.error) {
    return (
      <div className="min-h-screen flex items-center justify-center bg-[var(--soft-surface)] p-6">
        <div className="w-full max-w-xl space-y-4">
          <ErrorState message={auth.error} onRetry={auth.refreshAccess} />
          <div className="flex justify-end">
            <Button variant="secondary" onClick={auth.signOut}>Sign out</Button>
          </div>
        </div>
      </div>
    );
  }

  if (requireMfa && !auth.isMfaVerified) {
    return <Navigate to="/staff/mfa" state={{ from: location.pathname }} replace />;
  }

  // Invited / unactivated account with valid Auth session can be routed to /staff/activate
  if (
    auth.staffProfile?.status === "invited" ||
    auth.staffProfile?.status === "pending_activation" ||
    (!auth.isStaffEligible && !auth.isOwner)
  ) {
    if (location.pathname !== "/staff/activate") {
      return <Navigate to="/staff/activate" replace />;
    }
  }

  if (!auth.isStaffActive) {
    return (
      <div className="min-h-screen flex items-center justify-center bg-[var(--soft-surface)] p-6">
        <Card
          title="Staff Access Denied"
          subtitle="Your account is suspended, deactivated, or lacks an active staff role."
          className="max-w-lg w-full"
        >
          <p className="text-sm text-[var(--muted-text)]">
            Only active, owner-provisioned staff accounts with verified TOTP MFA (<code>aal2</code>) may enter the SEEKIN Staff Operations Portal.
          </p>
          <div className="mt-4 flex flex-wrap gap-2">
            <Button variant="secondary" onClick={auth.refreshAccess}>Recheck Access</Button>
            <Button variant="danger" onClick={auth.signOut}>Sign out</Button>
          </div>
        </Card>
      </div>
    );
  }

  const permAllowed =
    (!perm && !anyPerms) ||
    (perm && auth.can(perm)) ||
    (Array.isArray(anyPerms) && anyPerms.some((p) => auth.can(p)));

  if (!permAllowed) {
    return (
      <Navigate
        to="/staff/access-denied"
        state={{ missingPerm: perm || (anyPerms || []).join(", "), from: location.pathname }}
        replace
      />
    );
  }

  return children;
}
