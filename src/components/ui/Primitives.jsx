import { useEffect, useId, useRef } from "react";
import { AlertTriangle, RefreshCw, X } from "lucide-react";
import { cn } from "../../lib/cn.js";

export function Button({
  children,
  variant = "primary",
  size = "md",
  className = "",
  type = "button",
  disabled = false,
  ...props
}) {
  const base =
    "inline-flex items-center justify-center gap-2 rounded-lg font-semibold transition-colors cursor-pointer disabled:opacity-50 disabled:cursor-not-allowed";
  const sizes = {
    sm: "min-h-[38px] px-3 text-xs",
    md: "min-h-[44px] px-4 text-sm",
    lg: "min-h-[48px] px-6 text-sm",
  };
  const variants = {
    primary: "bg-[var(--ink)] text-[var(--ink-inverse)] hover:opacity-90",
    secondary: "border border-[var(--control-border)] bg-[var(--surface)] text-[var(--ink)] hover:bg-[var(--soft-surface)]",
    danger: "bg-[var(--error)] text-white hover:opacity-90",
    ghost: "text-[var(--ink)] hover:bg-[var(--soft-surface)]",
  };

  return (
    <button
      type={type}
      disabled={disabled}
      className={cn(base, sizes[size], variants[variant], className)}
      {...props}
    >
      {children}
    </button>
  );
}

export function Input({ label, error, hint, id, className = "", ...props }) {
  const autoId = useId();
  const inputId = id || autoId;
  return (
    <div className="flex flex-col gap-1.5">
      {label ? (
        <label htmlFor={inputId} className="text-xs font-semibold uppercase tracking-[0.05em] text-[var(--ink)]">
          {label}
        </label>
      ) : null}
      <input
        id={inputId}
        className={cn(
          "min-h-[44px] w-full rounded-lg border bg-[var(--surface)] px-3 text-sm text-[var(--ink)] placeholder:text-[var(--muted-text)]",
          error ? "border-[var(--error)]" : "border-[var(--control-border)]",
          className
        )}
        aria-invalid={error ? "true" : undefined}
        {...props}
      />
      {hint && !error ? <p className="text-xs text-[var(--muted-text)]">{hint}</p> : null}
      {error ? (
        <p role="alert" className="text-xs font-medium text-[var(--error)]">
          {error}
        </p>
      ) : null}
    </div>
  );
}

export function Select({ label, error, id, children, className = "", ...props }) {
  const autoId = useId();
  const selectId = id || autoId;
  return (
    <div className="flex flex-col gap-1.5">
      {label ? (
        <label htmlFor={selectId} className="text-xs font-semibold uppercase tracking-[0.05em] text-[var(--ink)]">
          {label}
        </label>
      ) : null}
      <select
        id={selectId}
        className={cn(
          "min-h-[44px] w-full rounded-lg border bg-[var(--surface)] px-3 text-sm text-[var(--ink)]",
          error ? "border-[var(--error)]" : "border-[var(--control-border)]",
          className
        )}
        {...props}
      >
        {children}
      </select>
      {error ? (
        <p role="alert" className="text-xs font-medium text-[var(--error)]">
          {error}
        </p>
      ) : null}
    </div>
  );
}

export function Badge({ children, tone = "neutral" }) {
  const tones = {
    neutral: "bg-[var(--soft-surface)] text-[var(--ink)] border-[var(--subtle-border)]",
    success: "bg-emerald-500/10 text-[var(--success)] border-emerald-500/30",
    warning: "bg-amber-500/10 text-[var(--warning)] border-amber-500/30",
    error: "bg-red-500/10 text-[var(--error)] border-red-500/30",
    accent: "bg-pink-500/10 text-[var(--strong-accent)] border-pink-500/30",
  };
  return (
    <span className={cn("inline-flex items-center rounded-md border px-2 py-0.5 text-xs font-semibold", tones[tone])}>
      {children}
    </span>
  );
}

export function Card({ title, subtitle, actions, children, className = "" }) {
  return (
    <section className={cn("rounded-2xl border border-[var(--subtle-border)] bg-[var(--surface)] p-5 shadow-[var(--shadow-card)]", className)}>
      {(title || actions) ? (
        <div className="mb-4 flex flex-wrap items-start justify-between gap-3">
          <div>
            {title ? <h2 className="text-base font-semibold text-[var(--ink)]">{title}</h2> : null}
            {subtitle ? <p className="mt-0.5 text-xs text-[var(--muted-text)]">{subtitle}</p> : null}
          </div>
          {actions ? <div className="flex flex-wrap items-center gap-2">{actions}</div> : null}
        </div>
      ) : null}
      {children}
    </section>
  );
}

export function PageHeader({ breadcrumb, title, description, actions }) {
  return (
    <div className="mb-6 flex flex-col gap-3 border-b border-[var(--subtle-border)] pb-5 sm:flex-row sm:items-end sm:justify-between">
      <div>
        {breadcrumb ? (
          <p className="text-xs font-semibold uppercase tracking-[0.06em] text-[var(--muted-text)]">{breadcrumb}</p>
        ) : null}
        <h1 className="mt-1 font-display text-3xl font-bold uppercase tracking-[-0.01em] text-[var(--ink)] sm:text-4xl">
          {title}
        </h1>
        {description ? <p className="mt-1 text-sm text-[var(--muted-text)]">{description}</p> : null}
      </div>
      {actions ? <div className="flex flex-wrap items-center gap-2">{actions}</div> : null}
    </div>
  );
}

export function ErrorState({ message, onRetry }) {
  return (
    <div role="alert" className="rounded-xl border border-red-500/30 bg-red-500/5 p-5 flex flex-col sm:flex-row sm:items-center justify-between gap-4">
      <div className="flex items-start gap-3">
        <AlertTriangle className="h-5 w-5 text-[var(--error)] shrink-0 mt-0.5" aria-hidden="true" />
        <div>
          <p className="text-sm font-semibold text-[var(--error)]">Operation failed</p>
          <p className="mt-0.5 text-sm text-[var(--ink)]">{message}</p>
        </div>
      </div>
      {onRetry ? (
        <Button variant="secondary" size="sm" onClick={onRetry}>
          <RefreshCw className="h-3.5 w-3.5" aria-hidden="true" /> Retry
        </Button>
      ) : null}
    </div>
  );
}

export function EmptyState({ title, description, action }) {
  return (
    <div className="rounded-xl border border-dashed border-[var(--control-border)] bg-[var(--soft-surface)] p-8 text-center">
      <p className="text-sm font-semibold text-[var(--ink)]">{title}</p>
      {description ? <p className="mt-1 text-xs text-[var(--muted-text)]">{description}</p> : null}
      {action ? <div className="mt-4 flex justify-center">{action}</div> : null}
    </div>
  );
}

export function Modal({ open, onClose, title, children, footer, maxWidth = "max-w-2xl" }) {
  const closeRef = useRef(null);
  const openerRef = useRef(null);

  useEffect(() => {
    if (!open) return;
    openerRef.current = document.activeElement;
    const onKey = (e) => {
      if (e.key === "Escape") onClose();
    };
    window.addEventListener("keydown", onKey);
    closeRef.current?.focus();
    return () => {
      window.removeEventListener("keydown", onKey);
      openerRef.current?.focus?.();
    };
  }, [open, onClose]);

  if (!open) return null;

  return (
    <div
      className="fixed inset-0 z-50 flex items-center justify-center bg-[var(--backdrop-overlay)] p-4 overflow-y-auto"
      role="dialog"
      aria-modal="true"
      aria-label={title}
    >
      <div className={cn("w-full rounded-2xl border border-[var(--subtle-border)] bg-[var(--surface)] shadow-[var(--shadow-elevated)] max-h-[90vh] flex flex-col", maxWidth)}>
        <div className="flex items-center justify-between border-b border-[var(--subtle-border)] px-5 py-4">
          <h2 className="text-base font-semibold text-[var(--ink)]">{title}</h2>
          <button
            ref={closeRef}
            type="button"
            onClick={onClose}
            aria-label="Close dialog"
            className="inline-flex h-10 w-10 items-center justify-center rounded-lg hover:bg-[var(--soft-surface)] cursor-pointer"
          >
            <X className="h-5 w-5" aria-hidden="true" />
          </button>
        </div>
        <div className="min-h-0 overflow-y-auto p-5">{children}</div>
        {footer && <div className="shrink-0 border-t border-[var(--subtle-border)] px-5 py-3">{footer}</div>}
      </div>
    </div>
  );
}

export function ConfirmDialog({ open, title, message, confirmLabel = "Confirm", tone = "danger", onConfirm, onCancel, busy = false }) {
  return (
    <Modal open={open} onClose={onCancel} title={title} maxWidth="max-w-md">
      <p className="text-sm text-[var(--ink)]">{message}</p>
      <div className="mt-5 flex justify-end gap-2">
        <Button variant="secondary" onClick={onCancel} disabled={busy}>Cancel</Button>
        <Button variant={tone === "danger" ? "danger" : "primary"} onClick={onConfirm} disabled={busy}>
          {busy ? "Working..." : confirmLabel}
        </Button>
      </div>
    </Modal>
  );
}
