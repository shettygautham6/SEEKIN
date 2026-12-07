import { useEffect, useState } from "react";
import { Link, Navigate, useLocation, useNavigate } from "react-router-dom";
import { useForm } from "react-hook-form";
import { zodResolver } from "@hookform/resolvers/zod";
import { Eye, EyeOff, KeyRound, Lock, ShieldAlert, ShieldCheck } from "lucide-react";
import { SeekinLogo } from "../../../components/ui/SeekinLogo.jsx";
import { Button, Card, ErrorState, Input } from "../../../components/ui/Primitives.jsx";
import { loginSchema, mfaCodeSchema } from "../../../lib/validators.js";
import { isSupabaseConfigured, supabase } from "../../../lib/supabase.js";
import { buildAppUrl } from "../../../lib/appUrl.js";
import { useAuth } from "../../../app/AuthContext.jsx";
import { activateStaffInvitation } from "../../../services/staffApi.js";

export function StaffLoginPage() {
  const navigate = useNavigate();
  const auth = useAuth();
  const [showPassword, setShowPassword] = useState(false);
  const [serverError, setServerError] = useState("");

  const {
    register,
    handleSubmit,
    formState: { errors, isSubmitting },
  } = useForm({
    resolver: zodResolver(loginSchema),
  });

  if (auth.session && auth.isStaffActive && auth.isMfaVerified) {
    return <Navigate to="/staff/dashboard" replace />;
  }

  async function onSubmit(values) {
    setServerError("");
    if (!isSupabaseConfigured || !supabase) {
      setServerError("Supabase is not configured in .env.local.");
      return;
    }

    const { error } = await supabase.auth.signInWithPassword({
      email: values.email,
      password: values.password,
    });

    if (error) {
      setServerError(error.message);
      return;
    }

    await auth.refreshAccess();
    navigate("/staff/mfa", { replace: true });
  }

  return (
    <main className="min-h-screen bg-[var(--canvas)] flex items-center justify-center p-4">
      <Card className="w-full max-w-md p-6 md:p-8">
        <div className="mb-6 flex flex-col gap-2">
          <SeekinLogo className="h-8 w-auto" showTagline />
          <div className="mt-2 inline-flex items-center gap-1.5 text-xs font-semibold uppercase tracking-[0.06em] text-[var(--strong-accent)]">
            <Lock className="h-3.5 w-3.5" aria-hidden="true" />
            Authorised Staff Operations Portal
          </div>
          <h1 className="font-display text-3xl font-bold uppercase text-[var(--ink)]">
            SNEAKIN Staff Sign-In
          </h1>
          <p className="text-xs text-[var(--muted-text)]">
            Employee accounts are provisioned by the Store Owner. TOTP MFA (<code>aal2</code>) is mandatory.
          </p>
        </div>

        {serverError ? <div className="mb-4"><ErrorState message={serverError} /></div> : null}

        <form onSubmit={handleSubmit(onSubmit)} className="space-y-4">
          <Input
            id="staff-login-email"
            label="Work Email Address"
            type="email"
            autoComplete="email"
            required
            error={errors.email?.message}
            {...register("email")}
          />

          <div className="relative">
            <Input
              id="staff-login-password"
              label="Password"
              type={showPassword ? "text" : "password"}
              autoComplete="current-password"
              required
              error={errors.password?.message}
              {...register("password")}
            />
            <button
              type="button"
              onClick={() => setShowPassword((v) => !v)}
              aria-label={showPassword ? "Hide password" : "Show password"}
              className="absolute right-2 top-[30px] inline-flex min-h-[36px] min-w-[36px] items-center justify-center rounded-md text-[var(--muted-text)] hover:text-[var(--ink)]"
            >
              {showPassword ? <EyeOff className="h-4 w-4" /> : <Eye className="h-4 w-4" />}
            </button>
          </div>

          <Button type="submit" className="w-full" disabled={isSubmitting}>
            {isSubmitting ? "Signing in..." : "Sign in to Staff Panel"}
          </Button>
        </form>

        <div className="mt-4 flex flex-wrap items-center justify-between gap-2 text-xs">
          <Link to="/staff/forgot-password" className="font-medium text-[var(--focus-ring)] hover:underline">
            Forgot password?
          </Link>
          <Link to="/staff/activate" className="font-medium text-[var(--strong-accent)] hover:underline">
            Activate staff invitation →
          </Link>
        </div>

        <p className="mt-4 border-t border-[var(--subtle-border)] pt-3 text-[11px] text-[var(--muted-text)]">
          Need customer shopping? <Link to="/" className="underline">Return to Storefront</Link>. Store Owner? <Link to="/admin/login" className="underline">Admin Sign-In</Link>.
        </p>
      </Card>
    </main>
  );
}

export function StaffMfaPage() {
  const auth = useAuth();
  const navigate = useNavigate();
  const location = useLocation();
  const [factors, setFactors] = useState([]);
  const [enrollData, setEnrollData] = useState(null);
  const [code, setCode] = useState("");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);

  const nextPath = location.state?.from || "/staff/dashboard";

  useEffect(() => {
    if (!auth.session) {
      navigate("/staff/login", { replace: true });
      return;
    }
    if (auth.isMfaVerified) {
      if (auth.staffProfile?.status === "pending_activation" || auth.staffProfile?.status === "invited") {
        navigate("/staff/activate", { replace: true });
      } else {
        navigate(nextPath, { replace: true });
      }
      return;
    }

    async function loadFactors() {
      if (!supabase) return;
      const { data, error: fErr } = await supabase.auth.mfa.listFactors();
      if (fErr) {
        setError(fErr.message);
        return;
      }
      setFactors((data?.totp || []).filter((f) => f.status === "verified"));
    }
    loadFactors();
  }, [auth.session, auth.isMfaVerified, auth.staffProfile, navigate, nextPath]);

  async function startEnroll() {
    setError("");
    setBusy(true);
    try {
      const { data, error: eErr } = await supabase.auth.mfa.enroll({
        factorType: "totp",
        friendlyName: "SNEAKIN Staff Authenticator",
      });
      if (eErr) throw eErr;
      setEnrollData(data);
    } catch (err) {
      setError(err.message);
    } finally {
      setBusy(false);
    }
  }

  async function verifyCode(e) {
    e.preventDefault();
    setError("");
    const parsed = mfaCodeSchema.safeParse({ code });
    if (!parsed.success) {
      setError(parsed.error.issues[0].message);
      return;
    }
    setBusy(true);
    try {
      const factorId = enrollData?.id || factors[0]?.id;
      if (!factorId) throw new Error("No TOTP factor found. Click Enroll Authenticator first.");
      const { error: vErr } = await supabase.auth.mfa.challengeAndVerify({
        factorId,
        code: parsed.data.code,
      });
      if (vErr) throw vErr;
      await auth.refreshAccess();
      navigate(nextPath, { replace: true });
    } catch (err) {
      setError(err.message);
    } finally {
      setBusy(false);
    }
  }

  return (
    <main className="min-h-screen bg-[var(--canvas)] flex items-center justify-center p-4">
      <Card
        title="Staff TOTP MFA Verification (aal2)"
        subtitle="Required for operational workflows, inventory updates, and customer support actions."
        className="w-full max-w-md p-6"
      >
        {error ? <div className="mb-4"><ErrorState message={error} /></div> : null}

        {factors.length === 0 && !enrollData ? (
          <div className="space-y-4">
            <div className="rounded-xl border border-[var(--subtle-border)] bg-[var(--soft-surface)] p-4 text-xs text-[var(--muted-text)]">
              <p className="font-semibold text-[var(--ink)] mb-1">Enroll Staff TOTP Authenticator</p>
              <p>Scan the QR code in Google Authenticator / Authy and confirm your 6-digit code.</p>
            </div>
            <Button onClick={startEnroll} disabled={busy} className="w-full">
              {busy ? "Generating QR..." : "Enroll Authenticator App"}
            </Button>
          </div>
        ) : (
          <form onSubmit={verifyCode} className="space-y-4">
            {enrollData?.totp?.qr_code ? (
              <div className="flex flex-col items-center gap-2 rounded-xl border border-[var(--subtle-border)] bg-white p-4">
                <img src={enrollData.totp.qr_code} alt="TOTP MFA QR Code" className="h-44 w-44" />
                <p className="text-[11px] font-mono text-neutral-700 break-all text-center">
                  Secret: {enrollData.totp.secret}
                </p>
              </div>
            ) : (
              <div className="flex items-center gap-2 rounded-lg bg-[var(--soft-surface)] p-3 text-xs">
                <ShieldCheck className="h-4 w-4 text-[var(--success)]" aria-hidden="true" />
                <span>Verified TOTP factor ready. Enter your 6-digit authenticator code.</span>
              </div>
            )}

            <Input
              id="staff-mfa-code"
              label="6-Digit Authenticator Code"
              inputMode="numeric"
              maxLength={6}
              placeholder="123456"
              value={code}
              onChange={(e) => setCode(e.target.value.replace(/\D/g, ""))}
              required
            />

            <Button type="submit" disabled={busy} className="w-full">
              {busy ? "Verifying..." : "Verify & Enter Staff Portal"}
            </Button>
          </form>
        )}

        <div className="mt-4 flex justify-between text-xs text-[var(--muted-text)]">
          <button type="button" onClick={auth.signOut} className="hover:underline">
            Sign out
          </button>
          <Link to="/staff/login" className="hover:underline">
            Back to staff login
          </Link>
        </div>
      </Card>
    </main>
  );
}

export function StaffActivatePage() {
  const auth = useAuth();
  const navigate = useNavigate();
  const [staffCode, setStaffCode] = useState("");
  const [token, setToken] = useState("");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);

  if (auth.session && auth.isStaffActive && auth.isMfaVerified) {
    return <Navigate to="/staff/dashboard" replace />;
  }

  async function handleActivate(e) {
    e.preventDefault();
    setError("");
    if (!auth.session) {
      setError("Sign in first with your invited staff email before activating access.");
      return;
    }
    if (!auth.isMfaVerified) {
      navigate("/staff/mfa", { state: { from: "/staff/activate" }, replace: true });
      return;
    }
    setBusy(true);
    try {
      await activateStaffInvitation({ staff_code: staffCode.trim(), token: token.trim() });
      await auth.refreshAccess();
      navigate("/staff/dashboard", { replace: true });
    } catch (err) {
      setError(err.message);
    } finally {
      setBusy(false);
    }
  }

  return (
    <main className="min-h-screen bg-[var(--canvas)] flex items-center justify-center p-4">
      <Card
        title="Activate Staff Account"
        subtitle="Enter the Staff Code and one-time Activation Token issued by the Store Owner."
        className="w-full max-w-md p-6"
      >
        <div className="mb-4 rounded-xl border border-[var(--subtle-border)] bg-[var(--soft-surface)] p-3 text-xs text-[var(--muted-text)] space-y-1">
          <p className="font-semibold text-[var(--ink)] flex items-center gap-1.5">
            <KeyRound className="h-3.5 w-3.5 text-[var(--strong-accent)]" aria-hidden="true" />
            Onboarding Activation Checklist
          </p>
          <p>1. Signed in: <strong>{auth.session ? auth.session.user?.email : "Not signed in"}</strong></p>
          <p>2. TOTP MFA (<code>aal2</code>): <strong>{auth.isMfaVerified ? "Verified" : "Pending (/staff/mfa)"}</strong></p>
        </div>

        {error ? <div className="mb-4"><ErrorState message={error} /></div> : null}

        <form onSubmit={handleActivate} className="space-y-4">
          <Input
            id="act-staff-code"
            label="Staff Code"
            placeholder="e.g. STF-A1B2C3"
            required
            value={staffCode}
            onChange={(e) => setStaffCode(e.target.value.toUpperCase())}
          />
          <Input
            id="act-token"
            label="One-Time Activation Token"
            placeholder="Paste token issued by Owner"
            required
            value={token}
            onChange={(e) => setToken(e.target.value)}
          />
          <Button type="submit" disabled={busy} className="w-full">
            {busy ? "Activating..." : auth.isMfaVerified ? "Verify & Activate Staff Access" : "Verify TOTP MFA First"}
          </Button>
        </form>

        <div className="mt-4 flex justify-between text-xs">
          <Link to="/staff/login" className="text-[var(--focus-ring)] hover:underline">Staff Sign-In</Link>
          {auth.session ? (
            <button type="button" onClick={auth.signOut} className="text-[var(--muted-text)] hover:underline">
              Sign out
            </button>
          ) : null}
        </div>
      </Card>
    </main>
  );
}

export function StaffForgotPasswordPage() {
  const [email, setEmail] = useState("");
  const [msg, setMsg] = useState("");
  const [err, setErr] = useState("");
  const [busy, setBusy] = useState(false);

  async function onSubmit(e) {
    e.preventDefault();
    setErr("");
    setMsg("");
    if (!supabase) return setErr("Supabase is not configured.");
    setBusy(true);
    try {
      const { error } = await supabase.auth.resetPasswordForEmail(email.trim(), {
        redirectTo: buildAppUrl("/staff/reset-password"),
      });
      if (error) throw error;
      setMsg("If your staff email is registered in Supabase Auth, a password reset link was dispatched.");
    } catch (e2) {
      setErr(e2.message);
    } finally {
      setBusy(false);
    }
  }

  return (
    <main className="min-h-screen bg-[var(--canvas)] flex items-center justify-center p-4">
      <Card title="Staff Password Recovery" subtitle="Reset your SNEAKIN Staff password securely." className="w-full max-w-md p-6">
        {err ? <div className="mb-3"><ErrorState message={err} /></div> : null}
        {msg ? <p className="mb-3 rounded-lg bg-emerald-500/10 p-3 text-xs text-[var(--success)]">{msg}</p> : null}
        <form onSubmit={onSubmit} className="space-y-4">
          <Input id="sfp-email" label="Work Email" type="email" required value={email} onChange={(e) => setEmail(e.target.value)} />
          <Button type="submit" disabled={busy} className="w-full">{busy ? "Sending..." : "Send Recovery Link"}</Button>
        </form>
        <p className="mt-4 text-xs"><Link to="/staff/login" className="text-[var(--focus-ring)] hover:underline">← Back to Staff Login</Link></p>
      </Card>
    </main>
  );
}

export function StaffResetPasswordPage() {
  const navigate = useNavigate();
  const [password, setPassword] = useState("");
  const [confirm, setConfirm] = useState("");
  const [err, setErr] = useState("");
  const [msg, setMsg] = useState("");
  const [busy, setBusy] = useState(false);

  async function onSubmit(e) {
    e.preventDefault();
    setErr("");
    if (password.length < 8) return setErr("Password must be at least 8 characters.");
    if (password !== confirm) return setErr("Passwords do not match.");
    if (!supabase) return setErr("Supabase is not configured.");
    setBusy(true);
    try {
      const { error } = await supabase.auth.updateUser({ password });
      if (error) throw error;
      setMsg("Password updated. Redirecting to staff sign-in...");
      setTimeout(() => navigate("/staff/login", { replace: true }), 1200);
    } catch (e2) {
      setErr(e2.message);
    } finally {
      setBusy(false);
    }
  }

  return (
    <main className="min-h-screen bg-[var(--canvas)] flex items-center justify-center p-4">
      <Card title="Set New Staff Password" subtitle="Choose a strong password (min 8 characters)." className="w-full max-w-md p-6">
        {err ? <div className="mb-3"><ErrorState message={err} /></div> : null}
        {msg ? <p className="mb-3 rounded-lg bg-emerald-500/10 p-3 text-xs text-[var(--success)]">{msg}</p> : null}
        <form onSubmit={onSubmit} className="space-y-4">
          <Input id="srp-pass" label="New Password" type="password" required value={password} onChange={(e) => setPassword(e.target.value)} />
          <Input id="srp-conf" label="Confirm Password" type="password" required value={confirm} onChange={(e) => setConfirm(e.target.value)} />
          <Button type="submit" disabled={busy} className="w-full">{busy ? "Saving..." : "Update Password"}</Button>
        </form>
      </Card>
    </main>
  );
}

export function StaffAccessDeniedPage() {
  const auth = useAuth();
  const location = useLocation();
  const missingPerm = location.state?.missingPerm;

  return (
    <main className="min-h-screen bg-[var(--canvas)] flex items-center justify-center p-4">
      <Card className="w-full max-w-lg p-6 md:p-8 space-y-4">
        <div className="flex items-center gap-2 text-[var(--danger)]">
          <ShieldAlert className="h-6 w-6" aria-hidden="true" />
          <h1 className="font-display text-2xl font-bold uppercase">Access Denied</h1>
        </div>
        <p className="text-sm text-[var(--muted-text)]">
          You do not hold the required operational permission to open this workspace view.
          {missingPerm ? (
            <> Missing capability: <code className="text-[var(--ink)]">{missingPerm}</code>.</>
          ) : null}
        </p>
        <div className="flex flex-wrap gap-2">
          <Link
            to="/staff/dashboard"
            className="inline-flex min-h-[44px] items-center rounded-lg bg-[var(--ink)] px-4 text-xs font-semibold text-[var(--ink-inverse)]"
          >
            Back to Staff Dashboard
          </Link>
          <Button variant="secondary" onClick={auth.signOut}>Sign Out</Button>
        </div>
      </Card>
    </main>
  );
}
