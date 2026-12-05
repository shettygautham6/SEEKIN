import { Link, useParams } from "react-router-dom";
import { useQuery } from "@tanstack/react-query";
import { Badge, Card, EmptyState, ErrorState } from "../../../components/ui/Primitives.jsx";
import { formatInrFromPaise } from "../../../lib/money.js";
import { fetchHomePayload, fetchPublicOffers } from "../../../services/storefrontApi.js";

export function OffersPage() {
  const offersQuery = useQuery({
    queryKey: ["storefront-offers"],
    queryFn: fetchPublicOffers,
  });

  if (offersQuery.isLoading) return <div className="mx-auto max-w-4xl px-4 py-12"><p className="text-sm text-[var(--muted-text)]">Loading active offers...</p></div>;
  if (offersQuery.isError) return <div className="mx-auto max-w-2xl px-4 py-12"><ErrorState message={offersQuery.error.message} onRetry={offersQuery.refetch} /></div>;

  const offers = offersQuery.data || [];

  return (
    <div className="mx-auto max-w-[1440px] px-4 md:px-8 lg:px-12 py-10 space-y-6">
      <div>
        <h1 className="font-display text-4xl md:text-5xl font-bold uppercase">Offers & Seasonal Drops</h1>
        <p className="text-sm text-[var(--muted-text)] mt-1">
          Public seasonal and flash promotions. Private coupon codes are validated securely at checkout without exposing code lists.
        </p>
      </div>

      {offers.length === 0 ? (
        <EmptyState title="No public flash or seasonal offers active right now" />
      ) : (
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-5">
          {offers.map((o) => (
            <Card key={o.id}>
              <Badge tone="accent">{o.promo_type}</Badge>
              <h2 className="mt-2 text-lg font-bold">{o.name}</h2>
              <p className="mt-1 text-sm font-semibold text-[var(--strong-accent)]">
                {o.discount_type === "percentage"
                  ? `${(o.discount_value / 100).toFixed(0)}% OFF`
                  : `${formatInrFromPaise(o.discount_value)} OFF`}
              </p>
              <p className="mt-2 text-xs text-[var(--muted-text)]">
                Min order: {formatInrFromPaise(o.min_order_paise)}
                {o.ends_at ? ` • Ends ${new Date(o.ends_at).toLocaleDateString()}` : ""}
              </p>
              <Link to="/shop" className="mt-4 inline-block text-xs font-semibold underline">
                Browse Eligible Products
              </Link>
            </Card>
          ))}
        </div>
      )}
    </div>
  );
}

export function PolicyPage({ sectionKey }) {
  const { key } = useParams();
  const targetKey = sectionKey || key;
  const homeQuery = useQuery({ queryKey: ["storefront-home"], queryFn: fetchHomePayload });

  if (homeQuery.isLoading) return <div className="mx-auto max-w-3xl px-4 py-12"><p className="text-sm text-[var(--muted-text)]">Loading policy...</p></div>;
  if (homeQuery.isError) return <div className="mx-auto max-w-2xl px-4 py-12"><ErrorState message={homeQuery.error.message} /></div>;

  const sections = homeQuery.data?.content_sections || [];
  const doc = sections.find((s) => s.section_key === targetKey);

  return (
    <div className="mx-auto max-w-3xl px-4 py-12 space-y-6">
      {!doc ? (
        <EmptyState title="Content section not published" description="Enable and publish this section inside Admin Settings." />
      ) : (
        <Card>
          <Badge tone="neutral">Admin-Managed Policy</Badge>
          <h1 className="font-display text-4xl font-bold uppercase mt-2">{doc.title}</h1>
          <div className="mt-4 text-sm leading-relaxed text-[var(--muted-text)] whitespace-pre-line">
            {doc.body}
          </div>
        </Card>
      )}
    </div>
  );
}

export function HelpPage() {
  const homeQuery = useQuery({ queryKey: ["storefront-home"], queryFn: fetchHomePayload });
  const sections = homeQuery.data?.content_sections || [];

  return (
    <div className="mx-auto max-w-4xl px-4 py-12 space-y-6">
      <div>
        <h1 className="font-display text-4xl md:text-5xl font-bold uppercase">Help Centre & Policies</h1>
        <p className="text-sm text-[var(--muted-text)] mt-1">
          Truthful policies, FAQ, and academic demonstration disclosures managed in Admin Content Settings.
        </p>
      </div>

      <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
        {sections.map((s) => (
          <Card key={s.section_key} title={s.title}>
            <p className="text-sm text-[var(--muted-text)]">{s.body}</p>
          </Card>
        ))}
      </div>
    </div>
  );
}
