import { useState } from "react";
import { Link, Navigate, useLocation, useNavigate } from "react-router-dom";
import { Button, Card, ErrorState, Input } from "../../../components/ui/Primitives.jsx";
import { isSupabaseConfigured, supabase } from "../../../lib/supabase.js";
import { buildAppUrl } from "../../../lib/appUrl.js";
import { useAuth } from "../../../app/AuthContext.jsx";

function safeReturnTo(raw) {
  if (typeof raw === "string" && raw.startsWith("/") && !raw.startsWith("//") && !raw.startsWith("/admin")) {
    return raw;
  }
  return "/account/orders";
}

export function CustomerLoginPage() {
  const auth = useAuth();
  const navigate = useNavigate();
  const location = useLocation();
  const returnTo = safeReturnTo(location.state?.from);

  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);

  if (auth.session) {
    return <Navigate to={returnTo} replace />;
  }

  async function onSubmit(e) {
    e.preventDefault();
    setError("");
    if (!isSupabaseConfigured || !supabase) {
      setError("Supabase is not configured in .env.local.");
      return;
    }
    setBusy(true);
    try {
      const { error: err } = await supabase.auth.signInWithPassword({ email: email.trim(), password });
      if (err) throw err;
      await auth.refreshAccess();
      navigate(returnTo, { replace: true });
    } catch (err) {
      setError(err.message);
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="mx-auto max-w-md px-4 py-12">
      <Card
        title="Customer Sign In"
        subtitle="Access saved addresses, bag sync, order history, DEMO invoices, and 7-day returns."
      >
        {error ? <div className="mb-4"><ErrorState message={error} /></div> : null}

        <form onSubmit={onSubmit} className="space-y-4">
          <Input
            id="cust-email"
            type="email"
            label="Email"
            required
            autoComplete="email"
            value={email}
            onChange={(e) => setEmail(e.target.value)}
          />
          <Input
            id="cust-password"
            type="password"
            label="Password"
            required
            autoComplete="current-password"
            value={password}
            onChange={(e) => setPassword(e.target.value)}
          />
          <Button type="submit" size="lg" className="w-full" disabled={busy}>
            {busy ? "Signing in..." : "Sign In"}
          </Button>
        </form>

        <div className="mt-5 flex flex-wrap justify-between gap-2 text-xs text-[var(--muted-text)]">
          <Link to="/forgot-password" className="underline hover:text-[var(--ink)]">
            Forgot password?
          </Link>
          <Link to="/register" className="font-semibold underline text-[var(--ink)]">
            Create Customer Account
          </Link>
        </div>

        <p className="mt-4 rounded-lg border border-[var(--subtle-border)] bg-[var(--soft-surface)] p-3 text-xs text-[var(--muted-text)]">
          Guest checkout is available without registering. Google & mobile OTP login remain disabled until external OAuth/SMS providers are configured.
        </p>
      </Card>
    </div>
  );
}

export function CustomerRegisterPage() {
  const navigate = useNavigate();
  const [fullName, setFullName] = useState("");
  const [email, setEmail] = useState("");
  const [phone, setPhone] = useState("");
  const [password, setPassword] = useState("");
  const [marketingConsent, setMarketingConsent] = useState(false);
  const [error, setError] = useState("");
  const [success, setSuccess] = useState("");
  const [busy, setBusy] = useState(false);

  async function onSubmit(e) {
    e.preventDefault();
    setError("");
    setSuccess("");
    if (!supabase) return setError("Supabase is not configured.");
    if (password.length < 8) return setError("Password must be at least 8 characters.");

    setBusy(true);
    try {
      const { data, error: err } = await supabase.auth.signUp({
        email: email.trim(),
        password,
        options: {
          emailRedirectTo: buildAppUrl("/login"),
          data: {
            full_name: fullName.trim(),
            phone: phone.trim(),
            marketing_consent: marketingConsent,
          },
        },
      });
      if (err) throw err;
      if (data?.session) {
        navigate("/account/orders", { replace: true });
      } else {
        setSuccess("Account created. Check your inbox to verify your email before signing in.");
      }
    } catch (err) {
      setError(err.message);
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="mx-auto max-w-md px-4 py-12">
      <Card title="Create SNEAKIN Account" subtitle="Standard customer account registration (never assigns staff or admin roles).">
        {error ? <div className="mb-4"><ErrorState message={error} /></div> : null}
        {success ? (
          <p className="mb-4 rounded-lg border border-emerald-500/30 bg-emerald-500/10 p-3 text-xs font-medium text-[var(--success)]">
            {success}
          </p>
        ) : null}

        <form onSubmit={onSubmit} className="space-y-4">
          <Input id="reg-name" label="Full Name" required value={fullName} onChange={(e) => setFullName(e.target.value)} />
          <Input id="reg-email" type="email" label="Email" required value={email} onChange={(e) => setEmail(e.target.value)} />
          <Input id="reg-phone" type="tel" label="Phone (10 digits)" value={phone} onChange={(e) => setPhone(e.target.value)} />
          <Input
            id="reg-pass"
            type="password"
            label="Password (min 8 chars)"
            required
            value={password}
            onChange={(e) => setPassword(e.target.value)}
          />

          <label className="flex items-start gap-2 text-xs text-[var(--muted-text)] cursor-pointer">
            <input
              type="checkbox"
              checked={marketingConsent}
              onChange={(e) => setMarketingConsent(e.target.checked)}
              className="mt-0.5 h-4 w-4"
            />
            <span>Optional: Send me updates on new footwear drops & offers (order notifications remain separate).</span>
          </label>

          <Button type="submit" size="lg" className="w-full" disabled={busy}>
            {busy ? "Creating account..." : "Create Account"}
          </Button>
        </form>

        <p className="mt-4 text-xs text-center text-[var(--muted-text)]">
          Already registered? <Link to="/login" className="font-semibold underline text-[var(--ink)]">Sign in</Link>
        </p>
      </Card>
    </div>
  );
}

export function ForgotPasswordPage() {
  const [email, setEmail] = useState("");
  const [msg, setMsg] = useState("");
  const [err, setErr] = useState("");

  async function onSubmit(e) {
    e.preventDefault();
    setErr("");
    setMsg("");
    if (!supabase) return;
    const { error } = await supabase.auth.resetPasswordForEmail(email.trim(), {
      redirectTo: buildAppUrl("/reset-password"),
    });
    if (error) setErr(error.message);
    else setMsg("If an account exists for that email, a reset link has been sent.");
  }

  return (
    <div className="mx-auto max-w-md px-4 py-12">
      <Card title="Reset Password" subtitle="Receive a password recovery link via Supabase Auth.">
        {err ? <div className="mb-3"><ErrorState message={err} /></div> : null}
        {msg ? <p className="mb-3 text-xs font-medium text-[var(--success)]">{msg}</p> : null}
        <form onSubmit={onSubmit} className="space-y-4">
          <Input id="fp-email" type="email" label="Account Email" required value={email} onChange={(e) => setEmail(e.target.value)} />
          <Button type="submit" className="w-full">Send Recovery Link</Button>
        </form>
      </Card>
    </div>
  );
}

export function ResetPasswordPage() {
  const navigate = useNavigate();
  const [password, setPassword] = useState("");
  const [err, setErr] = useState("");
  const [done, setDone] = useState(false);

  async function onSubmit(e) {
    e.preventDefault();
    setErr("");
    if (!supabase) return;
    if (password.length < 8) return setErr("Password must be at least 8 characters.");
    const { error } = await supabase.auth.updateUser({ password });
    if (error) setErr(error.message);
    else {
      setDone(true);
      setTimeout(() => navigate("/login"), 1200);
    }
  }

  return (
    <div className="mx-auto max-w-md px-4 py-12">
      <Card title="Choose New Password">
        {err ? <div className="mb-3"><ErrorState message={err} /></div> : null}
        {done ? (
          <p className="text-sm font-medium text-[var(--success)]">Password updated. Redirecting to sign in...</p>
        ) : (
          <form onSubmit={onSubmit} className="space-y-4">
            <Input id="rp-pass" type="password" label="New Password (min 8 chars)" required value={password} onChange={(e) => setPassword(e.target.value)} />
            <Button type="submit" className="w-full">Update Password</Button>
          </form>
        )}
      </Card>
    </div>
  );
}
