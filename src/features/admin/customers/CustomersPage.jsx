import { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Badge, Button, Card, EmptyState, ErrorState, PageHeader } from "../../../components/ui/Primitives.jsx";
import { requireClient, runQuery } from "../../../services/adminApi.js";
import { useAuth } from "../../../app/AuthContext.jsx";

export function CustomersPage() {
  const auth = useAuth();
  const qc = useQueryClient();
  const [opError, setOpError] = useState("");

  const custQuery = useQuery({
    queryKey: ["admin-customers"],
    queryFn: async () => {
      const sb = requireClient();
      const [customers, businessAccounts, reviews] = await Promise.all([
        runQuery(sb.from("customers").select("*").order("created_at", { ascending: false })),
        runQuery(sb.from("business_accounts").select("*, customers(full_name, email)").order("created_at", { ascending: false })),
        runQuery(sb.from("reviews").select("*, products(title), customers(full_name)").order("created_at", { ascending: false })),
      ]);
      return { customers, businessAccounts, reviews };
    },
  });

  const moderateReviewMutation = useMutation({
    mutationFn: async ({ id, status }) => {
      const sb = requireClient();
      return runQuery(sb.from("reviews").update({ moderation_status: status, moderated_by: auth.profile?.id }).eq("id", id));
    },
    onSuccess: () => qc.invalidateQueries({ queryKey: ["admin-customers"] }),
    onError: (err) => setOpError(err.message),
  });

  const verifyB2bMutation = useMutation({
    mutationFn: async ({ id, status }) => {
      const sb = requireClient();
      return runQuery(
        sb.from("business_accounts").update({ verification_status: status, reviewed_by: auth.profile?.id, reviewed_at: new Date().toISOString() }).eq("id", id)
      );
    },
    onSuccess: () => qc.invalidateQueries({ queryKey: ["admin-customers"] }),
    onError: (err) => setOpError(err.message),
  });

  if (custQuery.isLoading) return <p className="text-sm text-[var(--muted-text)]">Loading customers & reviews...</p>;
  if (custQuery.isError) return <ErrorState message={custQuery.error.message} onRetry={custQuery.refetch} />;

  const { customers, businessAccounts, reviews } = custQuery.data;

  return (
    <div className="space-y-6">
      <PageHeader
        breadcrumb="Module F • Customers & Moderation"
        title="Customers, B2B Accounts & Reviews"
        description="Privacy-respecting directory (no passwords or customer impersonation), B2B verification, and review moderation."
      />

      {opError ? <ErrorState message={opError} /> : null}

      <Card title={`Customer Directory (${customers.length})`}>
        {customers.length === 0 ? (
          <EmptyState title="No customers yet" />
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-left text-sm">
              <thead>
                <tr className="border-b border-[var(--subtle-border)] text-xs uppercase text-[var(--muted-text)]">
                  <th className="py-3 pr-4">Name</th>
                  <th className="py-3 pr-4">Email / Phone</th>
                  <th className="py-3 pr-4">Type</th>
                  <th className="py-3 pr-4">Marketing Consent</th>
                  <th className="py-3">Status</th>
                </tr>
              </thead>
              <tbody>
                {customers.map((c) => (
                  <tr key={c.id} className="border-b border-[var(--subtle-border)]">
                    <td className="py-3 pr-4 font-medium">{c.full_name}</td>
                    <td className="py-3 pr-4 text-xs">{c.email} • {c.phone || "—"}</td>
                    <td className="py-3 pr-4"><Badge>{c.customer_type}</Badge></td>
                    <td className="py-3 pr-4 text-xs">{c.marketing_consent ? "Opted in" : "No"}</td>
                    <td className="py-3"><Badge tone={c.status === "active" ? "success" : "error"}>{c.status}</Badge></td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </Card>

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <Card title="B2B Business Account Verification">
          {businessAccounts.length === 0 ? (
            <EmptyState title="No B2B applications yet" />
          ) : (
            <div className="space-y-3">
              {businessAccounts.map((ba) => (
                <div key={ba.id} className="rounded-xl border border-[var(--subtle-border)] p-3 flex justify-between items-center gap-3">
                  <div>
                    <p className="font-semibold text-sm">{ba.company_name}</p>
                    <p className="text-xs text-[var(--muted-text)]">{ba.customers?.email} • GSTIN: {ba.gstin || "Not provided"}</p>
                  </div>
                  <div className="flex gap-2">
                    <Badge tone={ba.verification_status === "approved" ? "success" : "warning"}>{ba.verification_status}</Badge>
                    {ba.verification_status === "pending" ? (
                      <Button size="sm" disabled={!auth.can("customers:write")} onClick={() => verifyB2bMutation.mutate({ id: ba.id, status: "approved" })}>
                        Approve
                      </Button>
                    ) : null}
                  </div>
                </div>
              ))}
            </div>
          )}
        </Card>

        <Card title="Review Moderation">
          {reviews.length === 0 ? (
            <EmptyState title="No product reviews submitted yet" />
          ) : (
            <div className="space-y-3">
              {reviews.map((rev) => (
                <div key={rev.id} className="rounded-xl border border-[var(--subtle-border)] p-3 space-y-2">
                  <div className="flex justify-between text-xs">
                    <span className="font-semibold">{rev.products?.title} • {rev.rating}★</span>
                    <div className="flex gap-1.5">
                      {rev.is_demo_review ? <Badge tone="accent">DEMO</Badge> : null}
                      <Badge>{rev.moderation_status}</Badge>
                    </div>
                  </div>
                  <p className="text-xs text-[var(--muted-text)]">{rev.body}</p>
                  <div className="flex gap-2">
                    <Button size="sm" variant="secondary" disabled={!auth.can("reviews:moderate")} onClick={() => moderateReviewMutation.mutate({ id: rev.id, status: "approved" })}>Approve</Button>
                    <Button size="sm" variant="ghost" disabled={!auth.can("reviews:moderate")} onClick={() => moderateReviewMutation.mutate({ id: rev.id, status: "rejected" })}>Reject</Button>
                  </div>
                </div>
              ))}
            </div>
          )}
        </Card>
      </div>
    </div>
  );
}
