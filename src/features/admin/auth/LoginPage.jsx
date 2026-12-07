import { useState } from "react";
import { Navigate, useNavigate } from "react-router-dom";
import { useForm } from "react-hook-form";
import { zodResolver } from "@hookform/resolvers/zod";
import { Lock } from "lucide-react";
import { SeekinLogo } from "../../../components/ui/SeekinLogo.jsx";
import { Button, Card, ErrorState, Input } from "../../../components/ui/Primitives.jsx";
import { loginSchema } from "../../../lib/validators.js";
import { isSupabaseConfigured, supabase } from "../../../lib/supabase.js";
import { buildAppUrl } from "../../../lib/appUrl.js";
import { useAuth } from "../../../app/AuthContext.jsx";

export function LoginPage() {
  const navigate = useNavigate();
  const auth = useAuth();
  const [serverError, setServerError] = useState("");
  const [resetMsg, setResetMsg] = useState("");

  const {
    register,
    handleSubmit,
    getValues,
    formState: { errors, isSubmitting },
  } = useForm({
    resolver: zodResolver(loginSchema),
  });

  if (auth.session && auth.isAdminStaff && auth.isMfaVerified) {
    return <Navigate to="/admin" replace />;
  }

  async function onSubmit(values) {
    setServerError("");
    setResetMsg("");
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
    navigate("/admin/mfa", { replace: true });
  }

  async function handlePasswordReset() {
    setServerError("");
    setResetMsg("");
    const email = getValues("email")?.trim();
    if (!email) {
      setServerError("Enter your admin email address first to request password recovery.");
      return;
    }
    if (!supabase) return;
    const { error } = await supabase.auth.resetPasswordForEmail(email, {
      redirectTo: buildAppUrl("/admin/login"),
    });
    if (error) {
      setServerError(error.message);
    } else {
      setResetMsg("If this email is registered in Supabase Auth, a recovery link has been dispatched.");
    }
  }

  return (
    <main className="min-h-screen bg-[var(--canvas)] flex items-center justify-center p-4">
      <Card className="w-full max-w-md p-6 md:p-8">
        <div className="mb-6 flex flex-col gap-2">
          <SeekinLogo className="h-8 w-auto" showTagline />
          <div className="mt-2 inline-flex items-center gap-1.5 text-xs font-semibold uppercase tracking-[0.06em] text-[var(--strong-accent)]">
            <Lock className="h-3.5 w-3.5" aria-hidden="true" />
            Private Owner & Staff Sign-In
          </div>
          <h1 className="font-display text-3xl font-bold uppercase text-[var(--ink)]">
            SNEAKIN Administration
          </h1>
          <p className="text-xs text-[var(--muted-text)]">
            Protected by Supabase Auth, TOTP MFA (aal2), and Row Level Security.
          </p>
        </div>

        {serverError ? <div className="mb-4"><ErrorState message={serverError} /></div> : null}
        {resetMsg ? (
          <p className="mb-4 rounded-lg border border-emerald-500/30 bg-emerald-500/10 p-3 text-xs font-medium text-[var(--success)]">
            {resetMsg}
          </p>
        ) : null}

        <form onSubmit={handleSubmit(onSubmit)} className="flex flex-col gap-4" noValidate>
          <Input
            id="admin-email"
            type="email"
            label="Admin Email"
            autoComplete="email"
            placeholder="owner@domain.com"
            error={errors.email?.message}
            {...register("email")}
          />

          <Input
            id="admin-password"
            type="password"
            label="Password"
            autoComplete="current-password"
            placeholder="Minimum 8 characters"
            error={errors.password?.message}
            {...register("password")}
          />

          <Button type="submit" size="lg" disabled={isSubmitting} className="w-full">
            {isSubmitting ? "Signing in..." : "Sign in to Admin"}
          </Button>
        </form>

        <div className="mt-4 flex items-center justify-between text-xs">
          <button
            type="button"
            onClick={handlePasswordReset}
            className="font-semibold text-[var(--muted-text)] hover:text-[var(--ink)] underline cursor-pointer"
          >
            Forgot password?
          </button>
          <span className="text-[var(--muted-text)]">No public self-signup</span>
        </div>
      </Card>
    </main>
  );
}
