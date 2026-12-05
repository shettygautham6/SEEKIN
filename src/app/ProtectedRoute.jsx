import { Navigate, useLocation } from "react-router-dom";
import { useAuth } from "./AuthContext.jsx";
import { Button, Card, ErrorState } from "../components/ui/Primitives.jsx";

export function ProtectedRoute({ children, requireMfa = true }) {
  const auth = useAuth();
  const location = useLocation();

  if (auth.loading) {
    return (
      <div className="min-h-screen flex items-center justify-center bg-[var(--soft-surface)] p-6">
        <p className="text-sm font-medium text-[var(--muted-text)]">Verifying admin session...</p>
      </div>
    );
  }

  if (!auth.session) {
    return <Navigate to="/admin/login" state={{ from: location.pathname }} replace />;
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

  if (!auth.profile || !auth.isActive || !auth.isAdminStaff) {
    return (
      <div className="min-h-screen flex items-center justify-center bg-[var(--soft-surface)] p-6">
        <Card
          title="Access Denied"
          subtitle="This account is either suspended, not provisioned in public.profiles, or lacks an active admin/staff role."
          className="max-w-lg w-full"
        >
          <p className="text-sm text-[var(--muted-text)]">
            If you are setting up SEEKIN for the first time, follow <code>DATABASE_SETUP_GUIDE.md</code> Step 3
            to insert your <code>public.profiles</code> row and assign the <code>owner</code> role.
          </p>
          <div className="mt-4 flex gap-2">
            <Button variant="secondary" onClick={auth.refreshAccess}>Recheck Access</Button>
            <Button variant="danger" onClick={auth.signOut}>Sign out</Button>
          </div>
        </Card>
      </div>
    );
  }

  if (requireMfa && !auth.isMfaVerified) {
    return <Navigate to="/admin/mfa" state={{ from: location.pathname }} replace />;
  }

  return children;
}
