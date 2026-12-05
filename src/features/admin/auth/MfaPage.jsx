import { useEffect, useState } from "react";
import { useNavigate } from "react-router-dom";
import { ShieldCheck } from "lucide-react";
import { Button, Card, ErrorState, Input } from "../../../components/ui/Primitives.jsx";
import { supabase } from "../../../lib/supabase.js";
import { useAuth } from "../../../app/AuthContext.jsx";
import { mfaCodeSchema } from "../../../lib/validators.js";

export function MfaPage() {
  const auth = useAuth();
  const navigate = useNavigate();
  const [factors, setFactors] = useState([]);
  const [enrollData, setEnrollData] = useState(null);
  const [code, setCode] = useState("");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    if (!auth.session) {
      navigate("/admin/login", { replace: true });
      return;
    }
    if (auth.isMfaVerified) {
      navigate("/admin", { replace: true });
      return;
    }

    async function loadFactors() {
      if (!supabase) return;
      const { data, error: fErr } = await supabase.auth.mfa.listFactors();
      if (fErr) {
        setError(fErr.message);
        return;
      }
      const verified = (data?.totp || []).filter((f) => f.status === "verified");
      setFactors(verified);
    }
    loadFactors();
  }, [auth.session, auth.isMfaVerified, navigate]);

  async function startEnroll() {
    setError("");
    setBusy(true);
    try {
      const { data, error: eErr } = await supabase.auth.mfa.enroll({
        factorType: "totp",
        friendlyName: "SEEKIN Admin Authenticator",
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
      if (!factorId) {
        throw new Error("No TOTP factor found. Enroll an authenticator first.");
      }

      const { error: vErr } = await supabase.auth.mfa.challengeAndVerify({
        factorId,
        code: parsed.data.code,
      });
      if (vErr) throw vErr;

      await auth.refreshAccess();
      navigate("/admin", { replace: true });
    } catch (err) {
      setError(err.message);
    } finally {
      setBusy(false);
    }
  }

  return (
    <main className="min-h-screen bg-[var(--canvas)] flex items-center justify-center p-4">
      <Card
        title="TOTP MFA Verification (aal2)"
        subtitle="Required for privileged admin queries, stock mutations, pricing, orders, and governance."
        className="w-full max-w-md p-6"
      >
        <div className="mb-4 flex items-center gap-2 text-xs font-semibold uppercase tracking-[0.06em] text-[var(--strong-accent)]">
          <ShieldCheck className="h-4 w-4" aria-hidden="true" />
          <span>Signed in as {auth.session?.user?.email}</span>
        </div>

        {error ? <div className="mb-4"><ErrorState message={error} /></div> : null}

        {factors.length === 0 && !enrollData ? (
          <div className="space-y-4">
            <p className="text-sm text-[var(--muted-text)]">
              No verified TOTP authenticator is enrolled on this account yet. Enroll your authenticator app to unlock Admin Panel access.
            </p>
            <Button onClick={startEnroll} disabled={busy} className="w-full">
              {busy ? "Generating QR..." : "Enroll TOTP Authenticator"}
            </Button>
          </div>
        ) : (
          <form onSubmit={verifyCode} className="space-y-4">
            {enrollData?.totp ? (
              <div className="rounded-xl border border-[var(--subtle-border)] bg-[var(--soft-surface)] p-4 text-center space-y-2">
                <p className="text-xs font-semibold text-[var(--ink)]">
                  Scan QR code in Google Authenticator / Authy / 1Password
                </p>
                <img
                  src={enrollData.totp.qr_code}
                  alt="TOTP MFA QR Code"
                  className="mx-auto h-44 w-44 rounded-lg bg-white p-2"
                />
                <p className="text-[11px] font-mono break-all text-[var(--muted-text)]">
                  Manual secret: {enrollData.totp.secret}
                </p>
              </div>
            ) : null}

            <Input
              id="mfa-code"
              label="6-Digit Authenticator Code"
              inputMode="numeric"
              autoComplete="one-time-code"
              maxLength={6}
              placeholder="123456"
              value={code}
              onChange={(e) => setCode(e.target.value)}
            />

            <Button type="submit" disabled={busy} className="w-full">
              {busy ? "Verifying..." : "Verify & Continue"}
            </Button>
          </form>
        )}

        <div className="mt-4 flex justify-between items-center text-xs text-[var(--muted-text)]">
          <button type="button" onClick={auth.signOut} className="underline hover:text-[var(--ink)] cursor-pointer">
            Sign out
          </button>
          <span>Recovery: Reset MFA in Supabase Auth Dashboard</span>
        </div>
      </Card>
    </main>
  );
}
