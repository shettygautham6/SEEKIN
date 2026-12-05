import { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { ExternalLink } from "lucide-react";
import { Badge, Button, Card, EmptyState, ErrorState, PageHeader } from "../../../components/ui/Primitives.jsx";
import { getPrivateSignedUrl, requireClient, runQuery } from "../../../services/adminApi.js";
import { formatInrFromPaise } from "../../../lib/money.js";
import { useAuth } from "../../../app/AuthContext.jsx";

export function MarketplacePage() {
  const auth = useAuth();
  const qc = useQueryClient();
  const [opError, setOpError] = useState("");

  const mktQuery = useQuery({
    queryKey: ["admin-marketplace"],
    queryFn: async () => {
      const sb = requireClient();
      const [sellers, apps, listings, disputes, ledger, settings] = await Promise.all([
        runQuery(sb.from("sellers").select("*").order("created_at", { ascending: false })),
        runQuery(sb.from("seller_applications").select("*").order("created_at", { ascending: false })),
        runQuery(sb.from("products").select("*, sellers(business_name)").eq("ownership_mode", "seller_listed").order("created_at", { ascending: false })),
        runQuery(sb.from("seller_disputes").select("*, sellers(business_name)").order("created_at", { ascending: false })),
        runQuery(sb.from("commission_entries").select("*, sellers(business_name)").order("created_at", { ascending: false })),
        runQuery(sb.from("settings").select("*").eq("key", "commercial_rules").single()),
      ]);
      return { sellers, apps, listings, disputes, ledger, commercialRules: settings };
    },
  });

  const reviewAppMutation = useMutation({
    mutationFn: async ({ app, status }) => {
      const sb = requireClient();
      await runQuery(
        sb.from("seller_applications").update({ status, reviewed_by: auth.profile?.id, reviewed_at: new Date().toISOString() }).eq("id", app.id)
      );
      if (status === "approved" && app.seller_id) {
        await runQuery(sb.from("sellers").update({ status: "approved" }).eq("id", app.seller_id));
      }
    },
    onSuccess: () => qc.invalidateQueries({ queryKey: ["admin-marketplace"] }),
    onError: (err) => setOpError(err.message),
  });

  const moderateListingMutation = useMutation({
    mutationFn: async ({ product, decision }) => {
      const sb = requireClient();
      await runQuery(sb.from("products").update({ listing_status: decision === "approved" ? "approved" : "rejected" }).eq("id", product.id));
      await runQuery(
        sb.from("listing_approvals").insert({
          product_id: product.id,
          seller_id: product.seller_id,
          decision,
          reviewed_by: auth.profile?.id,
        })
      );
    },
    onSuccess: () => qc.invalidateQueries({ queryKey: ["admin-marketplace"] }),
    onError: (err) => setOpError(err.message),
  });

  if (mktQuery.isLoading) return <p className="text-sm text-[var(--muted-text)]">Loading marketplace administration...</p>;
  if (mktQuery.isError) return <ErrorState message={mktQuery.error.message} onRetry={mktQuery.refetch} />;

  const { sellers, apps, listings, disputes, ledger, commercialRules } = mktQuery.data;

  async function openKycDoc(path) {
    try {
      const url = await getPrivateSignedUrl(path);
      window.open(url, "_blank", "noopener,noreferrer");
    } catch (err) {
      setOpError(err.message);
    }
  }

  return (
    <div className="space-y-6">
      <PageHeader
        breadcrumb="Module G • Marketplace Administration"
        title="Sellers, Approvals & Simulated Ledger"
        description="Owner moderation of seller onboarding, listings, disputes, and simulated commission entries. Separate seller portal & payouts remain deferred."
      />

      {!commercialRules?.is_configured ? (
        <p className="rounded-xl border border-amber-500/30 bg-amber-500/10 p-3 text-xs font-medium text-[var(--warning)]">
          Commission rules in <code>commercial_rules</code> are unconfigured. Commission ledger settlements remain pending configuration.
        </p>
      ) : null}

      {opError ? <ErrorState message={opError} /> : null}

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <Card title={`Seller Applications (${apps.length})`}>
          {apps.length === 0 ? (
            <EmptyState title="No seller applications yet" />
          ) : (
            <div className="space-y-3">
              {apps.map((a) => (
                <div key={a.id} className="rounded-xl border border-[var(--subtle-border)] p-3 flex flex-wrap justify-between items-center gap-3">
                  <div>
                    <p className="font-semibold text-sm">{a.business_name}</p>
                    <p className="text-xs text-[var(--muted-text)]">{a.contact_email} • {a.contact_phone}</p>
                  </div>
                  <div className="flex items-center gap-2">
                    {a.kyc_doc_path ? (
                      <Button size="sm" variant="ghost" onClick={() => openKycDoc(a.kyc_doc_path)}>
                        <ExternalLink className="h-3.5 w-3.5" /> KYC
                      </Button>
                    ) : null}
                    <Badge tone={a.status === "approved" ? "success" : "warning"}>{a.status}</Badge>
                    {a.status === "pending" ? (
                      <Button size="sm" disabled={!auth.can("sellers:write")} onClick={() => reviewAppMutation.mutate({ app: a, status: "approved" })}>
                        Approve
                      </Button>
                    ) : null}
                  </div>
                </div>
              ))}
            </div>
          )}
        </Card>

        <Card title={`Seller Listing Approvals (${listings.length})`}>
          {listings.length === 0 ? (
            <EmptyState title="No seller-submitted listings yet" />
          ) : (
            <div className="space-y-3">
              {listings.map((p) => (
                <div key={p.id} className="rounded-xl border border-[var(--subtle-border)] p-3 flex justify-between items-center gap-3">
                  <div>
                    <p className="font-semibold text-sm">{p.title}</p>
                    <p className="text-xs text-[var(--muted-text)]">Seller: {p.sellers?.business_name} • {p.listing_status}</p>
                  </div>
                  <div className="flex gap-2">
                    <Button size="sm" variant="secondary" disabled={!auth.can("sellers:write")} onClick={() => moderateListingMutation.mutate({ product: p, decision: "approved" })}>Approve</Button>
                    <Button size="sm" variant="ghost" disabled={!auth.can("sellers:write")} onClick={() => moderateListingMutation.mutate({ product: p, decision: "rejected" })}>Reject</Button>
                  </div>
                </div>
              ))}
            </div>
          )}
        </Card>
      </div>

      <Card title={`Active Sellers (${sellers.length}) & Disputes (${disputes.length})`}>
        {sellers.length === 0 ? (
          <EmptyState title="No independent sellers onboarded" />
        ) : (
          <ul className="divide-y divide-[var(--subtle-border)] text-sm">
            {sellers.map((s) => (
              <li key={s.id} className="py-2 flex justify-between">
                <span><strong>{s.business_name}</strong> ({s.support_email})</span>
                <Badge>{s.status} • {s.commission_bps ? `${s.commission_bps / 100}%` : "Commission pending"}</Badge>
              </li>
            ))}
          </ul>
        )}
      </Card>

      <Card title={`Simulated Commission Ledger (${ledger.length})`}>
        {ledger.length === 0 ? (
          <EmptyState title="No commission ledger entries" />
        ) : (
          <ul className="divide-y divide-[var(--subtle-border)] text-sm">
            {ledger.map((l) => (
              <li key={l.id} className="py-2 flex justify-between">
                <span>{l.sellers?.business_name} — {l.entry_type} {l.is_simulated ? <Badge tone="accent">SIMULATED</Badge> : null}</span>
                <span className="font-semibold tabular-nums">{formatInrFromPaise(l.amount_paise)}</span>
              </li>
            ))}
          </ul>
        )}
      </Card>
    </div>
  );
}
