import { useState } from "react";
import { Check, Copy, QrCode, ShieldAlert, Upload } from "lucide-react";
import { Badge, Button, ErrorState, Input } from "../../../components/ui/Primitives.jsx";
import { formatInrFromPaise } from "../../../lib/money.js";
import { normalizeUtr } from "../../../lib/storefrontHelpers.js";
import { submitManualUpiProof, uploadManualUpiProofFile } from "../../../services/storefrontApi.js";
import { useAuth } from "../../../app/AuthContext.jsx";

export function ManualUpiPanel({
  orderId,
  orderNumber,
  totalPaise,
  reservationExpiresAt,
  submissions = [],
  guestAccessToken = null,
  onSubmitted,
}) {
  const auth = useAuth();
  const userId = auth.session?.user?.id || null;

  // §6A Gate: Live QR/razorpay.me assets are excluded from public builds in demo mode.
  const isLiveActivated = import.meta.env?.VITE_LIVE_MANUAL_UPI === "true";

  const [utr, setUtr] = useState("");
  const [proofFile, setProofFile] = useState(null);
  const [copied, setCopied] = useState(false);
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState("");
  const [doneMsg, setDoneMsg] = useState("");

  const latestSub = submissions[0] || null;
  const hasPending = latestSub?.status === "pending_verification";

  async function copyRef() {
    if (typeof navigator !== "undefined" && navigator.clipboard) {
      await navigator.clipboard.writeText(orderNumber);
      setCopied(true);
      setTimeout(() => setCopied(false), 1800);
    }
  }

  async function handleSubmit(e) {
    e.preventDefault();
    setErr("");
    setDoneMsg("");
    const cleaned = normalizeUtr(utr);
    if (cleaned.length < 8 || cleaned.length > 40) {
      setErr("Enter an 8–40 character alphanumeric UTR / transaction reference.");
      return;
    }

    setBusy(true);
    try {
      let evidencePath = null;
      if (proofFile) {
        evidencePath = await uploadManualUpiProofFile(userId, orderId, proofFile);
      }

      const res = await submitManualUpiProof({
        order_id: orderId,
        guest_access_token: guestAccessToken,
        submitted_utr: cleaned,
        evidence_storage_path: evidencePath,
        mode: isLiveActivated ? "manual_upi_live" : "demo_simulated",
      });

      setUtr("");
      setProofFile(null);
      setDoneMsg(
        `Attempt #${res.attempt_number} recorded as Pending Admin Verification. Your order will confirm after Admin verifies payment.`
      );
      onSubmitted?.(res);
    } catch (error) {
      setErr(error.message);
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="rounded-2xl border border-[var(--subtle-border)] bg-[var(--soft-surface)] p-5 space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <div>
          <Badge tone="warning">
            {isLiveActivated ? "Manual UPI Verification" : "DEMO SIMULATED UPI — NON-PAYABLE"}
          </Badge>
          <h3 className="font-display text-2xl font-bold uppercase mt-2">
            Submit Manual UPI Reference
          </h3>
        </div>
        <div className="text-right tabular-nums">
          <p className="text-xs text-[var(--muted-text)]">Exact Amount Due</p>
          <p className="text-2xl font-bold">{formatInrFromPaise(totalPaise)}</p>
        </div>
      </div>

      {/* Non-payable placeholder card in demo mode (zero real merchant QR or link embedded) */}
      <div className="grid grid-cols-1 sm:grid-cols-12 gap-4 items-center rounded-xl border border-[var(--subtle-border)] bg-[var(--surface)] p-4">
        <div className="sm:col-span-4 flex flex-col items-center justify-center rounded-xl border-2 border-dashed border-[var(--control-border)] bg-[var(--soft-surface)] p-4 text-center">
          <QrCode className="h-16 w-16 text-[var(--muted-text)]" aria-hidden="true" />
          <p className="mt-2 text-[11px] font-bold uppercase tracking-[0.06em] text-[var(--strong-accent)]">
            Non-Payable Placeholder
          </p>
          <p className="text-[11px] text-[var(--muted-text)]">
            {isLiveActivated ? "Verify exact payee & amount before paying" : "Academic Demo Mode — Do NOT transfer real money"}
          </p>
        </div>

        <div className="sm:col-span-8 space-y-2 text-xs">
          <div className="flex flex-wrap items-center gap-2">
            <span className="text-[var(--muted-text)]">Order Reference:</span>
            <code className="rounded bg-[var(--soft-surface)] px-2 py-0.5 font-mono font-bold text-[var(--ink)]">
              {orderNumber}
            </code>
            <button
              type="button"
              onClick={copyRef}
              className="inline-flex items-center gap-1 rounded border border-[var(--control-border)] px-2 py-1 text-[11px] font-semibold cursor-pointer"
            >
              {copied ? <Check className="h-3 w-3 text-[var(--success)]" /> : <Copy className="h-3 w-3" />}
              {copied ? "Copied" : "Copy"}
            </button>
          </div>

          {reservationExpiresAt ? (
            <p className="text-[var(--muted-text)]">
              Stock reserved until: <strong>{new Date(reservationExpiresAt).toLocaleString()}</strong>
            </p>
          ) : null}

          <p className="flex items-start gap-1.5 text-[var(--muted-text)] leading-relaxed">
            <ShieldAlert className="h-4 w-4 shrink-0 text-[var(--warning)] mt-0.5" aria-hidden="true" />
            <span>
              Submitting a UTR/transaction reference creates a <strong>pending verification</strong> entry only—it never marks your order paid automatically. Never enter a UPI PIN, OTP, or card details here.
            </span>
          </p>
        </div>
      </div>

      {latestSub ? (
        <div className="rounded-xl border border-[var(--subtle-border)] bg-[var(--surface)] p-3 text-xs space-y-1">
          <p className="font-semibold">
            Latest Submission (Attempt #{latestSub.attempt_number}):{" "}
            <Badge tone={latestSub.status === "verified" ? "success" : latestSub.status === "rejected" ? "danger" : "warning"}>
              {latestSub.status}
            </Badge>
          </p>
          <p className="font-mono text-[var(--muted-text)]">UTR: {latestSub.submitted_utr}</p>
          {latestSub.review_reason ? (
            <p className="text-[var(--error)] font-medium">Review note: {latestSub.review_reason}</p>
          ) : null}
        </div>
      ) : null}

      {err ? <ErrorState message={err} /> : null}
      {doneMsg ? <p role="status" className="rounded-lg border border-emerald-500/30 bg-emerald-500/10 p-3 text-xs font-semibold text-[var(--success)]">{doneMsg}</p> : null}

      {!hasPending ? (
        <form onSubmit={handleSubmit} className="space-y-3">
          <div className="flex flex-col sm:flex-row gap-2 items-end">
            <div className="flex-1 w-full">
              <Input
                id="upi-utr"
                label="UTR / Transaction Reference (8–40 alphanumeric)"
                placeholder="e.g. DEMO4123456789"
                required
                value={utr}
                onChange={(e) => setUtr(e.target.value)}
              />
            </div>
            {!isLiveActivated ? (
              <Button
                type="button"
                variant="secondary"
                size="sm"
                onClick={() => setUtr(`DEMO${Date.now().toString().slice(-8)}`)}
              >
                Fill Synthetic UTR
              </Button>
            ) : null}
          </div>

          {userId ? (
            <div>
              <Input
                id="upi-proof"
                type="file"
                label="Optional Payment Proof (Private Storage: JPEG/PNG/WebP/PDF, max 5 MB)"
                accept="image/jpeg,image/png,image/webp,application/pdf"
                onChange={(e) => setProofFile(e.target.files?.[0] || null)}
              />
            </div>
          ) : (
            <p className="text-xs text-[var(--muted-text)] flex items-center gap-1.5">
              <Upload className="h-3.5 w-3.5" aria-hidden="true" />
              Guest checkout supports reference-only submission (sign in to attach private screenshot proof).
            </p>
          )}

          <Button type="submit" size="lg" disabled={busy} className="w-full">
            {busy ? "Submitting Reference..." : "Submit Reference for Admin Verification"}
          </Button>
        </form>
      ) : (
        <p className="text-xs font-medium text-[var(--warning)]">
          Your submission is queued for independent Admin verification. You cannot resubmit while pending verification.
        </p>
      )}
    </div>
  );
}
